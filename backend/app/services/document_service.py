import os
import uuid
import datetime
from typing import List, Dict, Any
from sentence_transformers import SentenceTransformer
from docling.document_converter import DocumentConverter
from langchain_text_splitters import RecursiveCharacterTextSplitter
from sqlalchemy.orm import Session
from app.config.config import settings
from app.database.models import DbDocument
from app.services.qdrant_service import qdrant_service

class DocumentService:
    def __init__(self):
        # Initialize sentence-transformers model (CPU mode by default)
        print("Loading embedding model all-MiniLM-L6-v2...")
        self.embedding_model = SentenceTransformer(settings.embedding_model)
        
        # Initialize Docling converter
        print("Loading Docling converter...")
        self.converter = DocumentConverter()
        
        # Text splitter
        self.text_splitter = RecursiveCharacterTextSplitter(
            chunk_size=800,
            chunk_overlap=150,
            length_function=len,
            is_separator_regex=False,
        )

    def generate_embeddings(self, texts: List[str]) -> List[List[float]]:
        """Generates embeddings for a list of texts using SentenceTransformer."""
        embeddings = self.embedding_model.encode(texts)
        return [emb.tolist() for emb in embeddings]

    def _extract_chunk_metadata(self, chunk_text: str, doc) -> Dict[str, Any]:
        """
        Traces a chunk of text back to the parsed document elements 
        to extract the correct page number and section heading.
        """
        page = 1
        section = "General"
        
        # Find a signature substring from the chunk
        snippet = chunk_text.strip()
        lines = [line.strip() for line in snippet.split("\n") if len(line.strip()) > 10]
        signature = lines[0] if lines else snippet[:50]
        
        current_section = "General"
        
        # Iterate document items in natural reading order
        for item, _ in doc.iterate_items():
            item_type = type(item).__name__
            
            # Check if this item is a section header
            is_header = (
                item_type == "SectionHeaderItem" or 
                (hasattr(item, "label") and item.label.name == "SectionHeader")
            )
            if is_header:
                current_section = getattr(item, "text", current_section).strip("# ")
            
            item_text = getattr(item, "text", "")
            if not item_text and hasattr(item, "export_to_markdown"):
                try:
                    item_text = item.export_to_markdown()
                except:
                    pass
            
            # If the signature is found in this item's text, extract page & section
            if item_text and signature in item_text:
                if item.prov and len(item.prov) > 0:
                    page = item.prov[0].page_no
                section = current_section
                break
                
        return {
            "page": page,
            "section": section
        }

    def process_and_index_file(self, db: Session, file_path: str, file_name: str) -> DbDocument:
        """
        Processes a document via Docling, chunks it, embeds it, 
        saves metadata in DB, and vector embeddings in Qdrant.
        """
        # 1. Parse document with Docling
        print(f"Parsing document {file_name} with Docling...")
        result = self.converter.convert(file_path)
        doc = result.document
        
        # Get full markdown string
        markdown_text = doc.export_to_markdown()
        
        # 2. Chunk markdown text
        print(f"Splitting text into chunks...")
        chunks = self.text_splitter.split_text(markdown_text)
        
        if not chunks:
            chunks = [markdown_text] if markdown_text else ["Empty document"]

        # 3. Create document record in database
        db_doc = DbDocument(
            file_name=file_name,
            file_type=file_name.split(".")[-1].lower() if "." in file_name else "unknown",
            size=os.path.getsize(file_path)
        )
        db.add(db_doc)
        db.commit()
        db.refresh(db_doc)
        
        # 4. Generate embeddings and construct payloads
        print(f"Generating embeddings for {len(chunks)} chunks...")
        embeddings = self.generate_embeddings(chunks)
        
        qdrant_chunks = []
        created_at_str = datetime.datetime.utcnow().isoformat()
        
        for idx, (chunk_text, vector) in enumerate(zip(chunks, embeddings)):
            # Trace page and section metadata
            meta = self._extract_chunk_metadata(chunk_text, doc)
            
            chunk_id = str(uuid.uuid4())
            payload = {
                "document_name": file_name,
                "page": meta["page"],
                "section": meta["section"],
                "chunk": chunk_text,
                "source": file_name,
                "created_at": created_at_str,
                "language": "en"  # Default fallback, RAG handles multilingual mapping
            }
            
            qdrant_chunks.append({
                "id": chunk_id,
                "vector": vector,
                "payload": payload
            })
            
        # 5. Save to Qdrant
        print("Upserting chunks to Qdrant...")
        qdrant_service.upsert_chunks(qdrant_chunks)
        print("Indexing completed successfully!")
        
        return db_doc

    def delete_document(self, db: Session, doc_id: int) -> bool:
        """Deletes a document from the Postgres DB and its vectors from Qdrant."""
        db_doc = db.query(DbDocument).filter(DbDocument.id == doc_id).first()
        if not db_doc:
            return False
            
        # Delete from Qdrant
        qdrant_service.delete_document_chunks(db_doc.file_name)
        
        # Delete from Postgres
        db.delete(db_doc)
        db.commit()
        return True

# Initialize singleton
document_service = DocumentService()

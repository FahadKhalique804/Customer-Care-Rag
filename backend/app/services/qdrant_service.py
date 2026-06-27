import datetime
from typing import List, Dict, Any, Optional
from qdrant_client import QdrantClient, models
from app.config.config import settings

class QdrantService:
    def __init__(self):
        self.collection_name = "customer_support_docs"
        self.vector_size = 384  # Size for all-MiniLM-L6-v2
        
        # Connect to Qdrant
        self.client = QdrantClient(host=settings.qdrant_host, port=settings.qdrant_port)
        self.ensure_collection_exists()

    def ensure_collection_exists(self):
        """Creates the collection if it doesn't already exist."""
        try:
            collections = self.client.get_collections().collections
            collection_names = [col.name for col in collections]
            
            if self.collection_name not in collection_names:
                print(f"Creating Qdrant collection: {self.collection_name}...")
                self.client.create_collection(
                    collection_name=self.collection_name,
                    vectors_config=models.VectorParams(
                        size=self.vector_size,
                        distance=models.Distance.COSINE
                    )
                )
                print(f"Collection {self.collection_name} created successfully.")
        except Exception as e:
            print(f"Error connecting to Qdrant or creating collection: {e}. If you are running locally outside Docker, make sure Qdrant is running.")

    def upsert_chunks(self, chunks: List[Dict[str, Any]]):
        """
        Upserts chunk vectors and payload metadata into Qdrant.
        chunks is a list of dicts:
        {
           "id": str,
           "vector": List[float],
           "payload": {
               "document_name": str,
               "page": int,
               "section": str,
               "chunk": str,
               "source": str,
               "created_at": str,
               "language": str
           }
        }
        """
        points = []
        for c in chunks:
            points.append(
                models.PointStruct(
                    id=c["id"],
                    vector=c["vector"],
                    payload=c["payload"]
                )
            )
        
        # Batch upsert points
        self.client.upsert(
            collection_name=self.collection_name,
            points=points
        )

    def delete_document_chunks(self, document_name: str):
        """Deletes all chunks associated with a document_name from Qdrant."""
        self.client.delete(
            collection_name=self.collection_name,
            points_selector=models.FilterSelector(
                filter=models.Filter(
                    must=[
                        models.FieldCondition(
                            key="document_name",
                            match=models.MatchValue(value=document_name)
                        )
                    ]
                )
            )
        )

    def search_similar(self, query_vector: List[float], top_k: int = 5, filter_lang: Optional[str] = None) -> List[Dict[str, Any]]:
        """
        Searches for the top_k most similar chunks.
        Supports filtering by language if requested.
        """
        search_filter = None
        if filter_lang:
            search_filter = models.Filter(
                must=[
                    models.FieldCondition(
                        key="language",
                        match=models.MatchValue(value=filter_lang)
                    )
                ]
            )

        try:
            results = self.client.search(
                collection_name=self.collection_name,
                query_vector=query_vector,
                limit=top_k,
                query_filter=search_filter
            )
            
            hits = []
            for hit in results:
                hits.append({
                    "id": hit.id,
                    "score": hit.score,
                    "payload": hit.payload
                })
            return hits
        except Exception as e:
            print(f"Error during similarity search: {e}")
            return []

# Initialize singleton
qdrant_service = QdrantService()

import os
import shutil
import uuid
from typing import List, Optional
from fastapi import APIRouter, Depends, UploadFile, File, HTTPException, BackgroundTasks
from fastapi.responses import StreamingResponse
from sqlalchemy.orm import Session
from sse_starlette.sse import EventSourceResponse
from pydantic import BaseModel, Field

from app.database.connection import get_db
from app.database.models import DbDocument, DbSession, DbMessage, DbEscalatedTicket
from app.services.document_service import document_service
from app.services.rag_service import rag_service

router = APIRouter()

# Temp upload directory
UPLOAD_DIR = "/tmp/uploads" if os.name != "nt" else "C:\\Users\\PC\\AppData\\Local\\Temp\\uploads"
os.makedirs(UPLOAD_DIR, exist_ok=True)

# Pydantic Schemas
class ChatRequest(BaseModel):
    session_id: str = Field(..., description="Unique session identifier for chat history")
    query: str = Field(..., description="Customer's support query")

class FeedbackRequest(BaseModel):
    message_id: str = Field(..., description="Message ID to add feedback to")
    rating: str = Field(..., description="Feedback rating: 'up' or 'down'")

class TicketSummarizeRequest(BaseModel):
    session_id: str = Field(..., description="Session ID to summarize")

class IndexRequest(BaseModel):
    file_name: str = Field(..., description="File name of the uploaded document to index")


@router.post("/upload")
async def upload_document(file: UploadFile = File(...)):
    """Uploads a document to the server's temporary storage."""
    file_id = str(uuid.uuid4())
    ext = file.filename.split(".")[-1] if "." in file.filename else ""
    temp_file_name = f"{file_id}.{ext}" if ext else file_id
    temp_file_path = os.path.join(UPLOAD_DIR, temp_file_name)
    
    try:
        with open(temp_file_path, "wb") as buffer:
            shutil.copyfileobj(file.file, buffer)
        return {
            "status": "success",
            "message": "File uploaded successfully. Use /index to start processing.",
            "file_name": file.filename,
            "temp_file_path": temp_file_path
        }
    except Exception as e:
        if os.path.exists(temp_file_path):
            os.remove(temp_file_path)
        raise HTTPException(status_code=500, detail=f"Failed to upload file: {str(e)}")


@router.post("/index")
async def index_document(request: IndexRequest, background_tasks: BackgroundTasks, db: Session = Depends(get_db)):
    """
    Triggers Docling parsing, chunking, embedding generation,
    and indexes the document.
    """
    # Find the file in temp directory
    temp_file_path = None
    for f in os.listdir(UPLOAD_DIR):
        # We can look for the exact name if it was saved, or map it.
        # To make it easy, we assume they pass the path returned by upload or filename.
        # If it's a full path, use it. Otherwise, look for it in UPLOAD_DIR.
        if f == request.file_name or os.path.basename(f) == request.file_name:
            temp_file_path = os.path.join(UPLOAD_DIR, f)
            break
            
    # Fallback: check if the string itself is a valid file path
    if not temp_file_path and os.path.exists(request.file_name):
        temp_file_path = request.file_name
        
    if not temp_file_path or not os.path.exists(temp_file_path):
        raise HTTPException(status_code=404, detail=f"File {request.file_name} not found in uploads folder.")

    try:
        # Run processing synchronously or in background. For verification/UX, we process synchronously
        db_doc = document_service.process_and_index_file(
            db=db,
            file_path=temp_file_path,
            file_name=os.path.basename(temp_file_path) if temp_file_path != request.file_name else request.file_name
        )
        
        # Clean up temp file
        try:
            os.remove(temp_file_path)
        except Exception:
            pass
            
        return {
            "status": "success",
            "message": f"Document {db_doc.file_name} indexed successfully.",
            "document_id": db_doc.id
        }
    except Exception as e:
        raise HTTPException(status_code=500, detail=f"Indexing failed: {str(e)}")


@router.post("/chat")
async def chat(request: ChatRequest, db: Session = Depends(get_db)):
    """
    Establishes a Server-Sent Events (SSE) stream to deliver chat responses
    in real time, along with source citations and confidence metrics.
    """
    user_msg_id = str(uuid.uuid4())
    assistant_msg_id = str(uuid.uuid4())
    
    generator = rag_service.chat_stream(
        db=db,
        session_id=request.session_id,
        query=request.query,
        user_message_id=user_msg_id,
        assistant_message_id=assistant_msg_id
    )
    
    return EventSourceResponse(generator)


@router.get("/history")
async def get_history(session_id: Optional[str] = None, db: Session = Depends(get_db)):
    """
    Lists conversation history. 
    If session_id is provided, returns messages for that session.
    Otherwise, returns a list of all active sessions.
    """
    if session_id:
        messages = (
            db.query(DbMessage)
            .filter(DbMessage.session_id == session_id)
            .order_by(DbMessage.timestamp.asc())
            .all()
        )
        return [
            {
                "id": msg.id,
                "role": msg.role,
                "content": msg.content,
                "confidence": msg.confidence,
                "language": msg.language,
                "rating": msg.rating,
                "timestamp": msg.timestamp.isoformat()
            }
            for msg in messages
        ]
    else:
        sessions = db.query(DbSession).order_by(DbSession.created_at.desc()).all()
        return [
            {
                "session_id": sess.id,
                "title": sess.title,
                "created_at": sess.created_at.isoformat()
            }
            for sess in sessions
        ]


@router.post("/summarize")
async def summarize_ticket(request: TicketSummarizeRequest, db: Session = Depends(get_db)):
    """Generates a summary of the conversation in the specified session."""
    # Find escalated ticket in DB if it already exists
    ticket = db.query(DbEscalatedTicket).filter(DbEscalatedTicket.session_id == request.session_id).first()
    if ticket:
        import json
        try:
            return json.loads(ticket.summary)
        except Exception:
            return {"Issue": ticket.user_query, "Troubleshooting": "Review chat", "Resolution": ticket.summary}
            
    # Otherwise, let's build it dynamically by getting session messages
    messages = (
        db.query(DbMessage)
        .filter(DbMessage.session_id == request.session_id)
        .order_by(DbMessage.timestamp.asc())
        .all()
    )
    if not messages:
        raise HTTPException(status_code=404, detail="No conversation found for this session ID.")
        
    user_queries = [m.content for m in messages if m.role == "user"]
    ai_responses = [m.content for m in messages if m.role == "assistant"]
    
    last_query = user_queries[-1] if user_queries else "N/A"
    last_response = ai_responses[-1] if ai_responses else "N/A"
    
    summary = rag_service.generate_ticket_summary(last_query, last_response)
    return summary


@router.get("/documents")
async def list_documents(db: Session = Depends(get_db)):
    """Returns a list of all indexed documents."""
    docs = db.query(DbDocument).order_by(DbDocument.created_at.desc()).all()
    return [
        {
            "id": doc.id,
            "file_name": doc.file_name,
            "file_type": doc.file_type,
            "size": doc.size,
            "created_at": doc.created_at.isoformat()
        }
        for doc in docs
    ]


@router.delete("/document/{id}")
async def delete_document(id: int, db: Session = Depends(get_db)):
    """Deletes a document from Qdrant and the database registry."""
    success = document_service.delete_document(db, id)
    if not success:
        raise HTTPException(status_code=404, detail="Document not found.")
    return {"status": "success", "message": f"Document {id} deleted successfully."}


@router.post("/feedback")
async def post_feedback(request: FeedbackRequest, db: Session = Depends(get_db)):
    """Submits thumbs up/down rating for a message."""
    message = db.query(DbMessage).filter(DbMessage.id == request.message_id).first()
    if not message:
        raise HTTPException(status_code=404, detail="Message not found.")
        
    if request.rating not in ["up", "down"]:
        raise HTTPException(status_code=400, detail="Rating must be 'up' or 'down'.")
        
    message.rating = request.rating
    db.commit()
    return {"status": "success", "message": f"Rating '{request.rating}' saved."}

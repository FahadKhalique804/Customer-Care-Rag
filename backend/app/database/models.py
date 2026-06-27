from sqlalchemy import Column, String, Integer, Float, Text, DateTime, ForeignKey, Date
from sqlalchemy.orm import relationship
import datetime
from app.database.connection import Base

class DbDocument(Base):
    __tablename__ = "documents"

    id = Column(Integer, primary_key=True, index=True, autoincrement=True)
    file_name = Column(String, index=True, nullable=False)
    file_type = Column(String, nullable=False)
    size = Column(Integer, nullable=False)
    created_at = Column(DateTime, default=datetime.datetime.utcnow)

class DbSession(Base):
    __tablename__ = "sessions"

    id = Column(String, primary_key=True, index=True)
    title = Column(String, default="New Conversation")
    created_at = Column(DateTime, default=datetime.datetime.utcnow)
    
    messages = relationship("DbMessage", back_populates="session", cascade="all, delete-orphan")
    tickets = relationship("DbEscalatedTicket", back_populates="session", cascade="all, delete-orphan")

class DbMessage(Base):
    __tablename__ = "messages"

    id = Column(String, primary_key=True, index=True)
    session_id = Column(String, ForeignKey("sessions.id", ondelete="CASCADE"), nullable=False)
    role = Column(String, nullable=False)  # 'user' or 'assistant'
    content = Column(Text, nullable=False)
    language = Column(String, default="en")
    confidence = Column(Float, nullable=True)  # confidence score out of 1.0 (or 0-100)
    rating = Column(String, nullable=True)     # 'up', 'down', or None
    timestamp = Column(DateTime, default=datetime.datetime.utcnow)

    session = relationship("DbSession", back_populates="messages")

class DbEscalatedTicket(Base):
    __tablename__ = "escalated_tickets"

    id = Column(Integer, primary_key=True, index=True, autoincrement=True)
    session_id = Column(String, ForeignKey("sessions.id", ondelete="CASCADE"), nullable=False)
    user_query = Column(Text, nullable=False)
    ai_response = Column(Text, nullable=False)
    summary = Column(Text, nullable=True)  # Structured summary (Issue, Troubleshooting, Resolution)
    status = Column(String, default="escalated")  # 'open', 'escalated', 'resolved'
    created_at = Column(DateTime, default=datetime.datetime.utcnow)

    session = relationship("DbSession", back_populates="tickets")

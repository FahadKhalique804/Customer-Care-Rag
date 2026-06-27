from fastapi import FastAPI
from fastapi.middleware.cors import CORSMiddleware
from app.database.connection import engine, Base
from app.api.endpoints import router as api_router

# Initialize database schemas
try:
    print("Creating database tables if not exist...")
    Base.metadata.create_all(bind=engine)
    print("Database tables initialized.")
except Exception as e:
    print(f"Warning: Could not initialize database tables: {e}")

# Initialize FastAPI App
app = FastAPI(
    title="Customer Support RAG API",
    description="Production-ready AI-powered Customer Support RAG System using Docling, Qdrant, and Groq.",
    version="1.0.0"
)

# Enable CORS for Flutter Integration
app.add_middleware(
    CORSMiddleware,
    allow_origins=["*"],  # Adjust in production environments
    allow_credentials=True,
    allow_methods=["*"],
    allow_headers=["*"],
)

# Register Endpoints Router
app.include_router(api_router, prefix="/api")

@app.get("/")
def read_root():
    return {
        "status": "healthy",
        "service": "Customer Support RAG API",
        "version": "1.0.0"
    }

if __name__ == "__main__":
    import uvicorn
    uvicorn.run("main:app", host="0.0.0.0", port=8000, reload=True)

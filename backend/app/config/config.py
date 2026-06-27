from pydantic_settings import BaseSettings, SettingsConfigDict
import os
from pathlib import Path

# Navigate up to find the root folder where .env is located
BASE_DIR = Path(__file__).resolve().parent.parent.parent

class Settings(BaseSettings):
    groq_api_key: str = ""
    groq_model: str = "llama-3.3-70b-versatile"
    qdrant_host: str = "localhost"
    qdrant_port: int = 6333
    database_url: str = "postgresql://postgres:postgres@localhost:5432/customer_support_rag"
    embedding_model: str = "all-MiniLM-L6-v2"
    
    model_config = SettingsConfigDict(
        env_file=os.path.join(BASE_DIR, ".env"),
        env_file_encoding="utf-8",
        extra="ignore"
    )

settings = Settings()

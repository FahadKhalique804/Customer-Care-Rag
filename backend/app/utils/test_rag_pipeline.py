import sys
import os
from pathlib import Path

# Add project root to python path
sys.path.append(str(Path(__file__).resolve().parent.parent.parent))

from app.config.config import settings
from app.database.connection import engine
from qdrant_client import QdrantClient
from groq import Groq

def test_connections():
    print("=== CUSTOMER SUPPORT RAG CONFIGURATION CHECK ===")
    print(f"Groq Model Configured: {settings.groq_model}")
    print(f"Embedding Model Configured: {settings.embedding_model}")
    print(f"Qdrant Host: {settings.qdrant_host}:{settings.qdrant_port}")
    print(f"Postgres URL: {settings.database_url.split('@')[-1] if '@' in settings.database_url else settings.database_url}")
    
    print("\n1. Testing Postgres Connection...")
    try:
        connection = engine.connect()
        print("✅ Postgres Database connected successfully!")
        connection.close()
    except Exception as e:
        print(f"❌ Postgres Database connection failed: {e}")
        
    print("\n2. Testing Qdrant Connection...")
    try:
        client = QdrantClient(host=settings.qdrant_host, port=settings.qdrant_port)
        collections = client.get_collections()
        print("✅ Qdrant connected successfully!")
        print(f"Available collections: {[col.name for col in collections.collections]}")
    except Exception as e:
        print(f"❌ Qdrant connection failed: {e}")
        print("👉 Make sure Qdrant is running via Docker: 'docker run -p 6333:6333 qdrant/qdrant'")

    print("\n3. Testing Groq API Key...")
    if not settings.groq_api_key:
        print("❌ Groq API Key is not set in .env")
    else:
        try:
            client = Groq(api_key=settings.groq_api_key)
            print("✅ Groq Client initialized successfully!")
            # Attempt a tiny test completion
            res = client.chat.completions.create(
                model=settings.groq_model,
                messages=[{"role": "user", "content": "Hello. Reply with 'OK'."}],
                max_tokens=5
            )
            print(f"✅ Groq API responsive! LLM says: {res.choices[0].message.content.strip()}")
        except Exception as e:
            print(f"❌ Groq API completion failed: {e}")

if __name__ == "__main__":
    test_connections()

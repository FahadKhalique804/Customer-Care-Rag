# Customer Support RAG System

A production-ready, AI-powered Customer Support Retrieval-Augmented Generation (RAG) system that processes unstructured company documentation (PDFs, FAQs, manuals) using IBM Docling, stores layout-aware chunks inside a Docker-hosted Qdrant vector database, and generates context-grounded streaming responses with inline citations using Groq LLMs. The user interacts through a Material Design 3 responsive Flutter application.

---

## Technical Stack

### Frontend
- **Framework**: Flutter (Multiplatform Support - Web, Windows, Android, iOS)
- **State Management**: Provider
- **Design System**: Material Design 3 (Slate/Indigo Premium palette)
- **Formatting**: markdown rendering with citations extraction

### Backend
- **Framework**: Python FastAPI (Async design)
- **Orchestration**: Docker Compose
- **Document Processing**: IBM Docling
- **Embeddings**: SentenceTransformers (`sentence-transformers/all-MiniLM-L6-v2` - 384 dimensions)
- **Vector Database**: Qdrant (Cosine Similarity metric)
- **RDBMS**: PostgreSQL (Stores session logs, chat history, feedback ratings, and escalated tickets)
- **LLM Engine**: Groq Client (Supported models: `llama-3.3-70b-versatile`, `llama-3.1-8b-instant`, `deepseek-r1-distill-llama-70b`)

---

## Folder Structure

```
customer_support_rag/
│
├── backend/
│   ├── app/
│   │   ├── api/
│   │   │   └── endpoints.py         # REST Routes (upload, index, chat stream, history, etc.)
│   │   ├── config/
│   │   │   └── config.py            # Pydantic Settings manager
│   │   ├── database/
│   │   │   ├── connection.py        # SQLAlchemy Postgres engine setup
│   │   │   └── models.py            # SQLAlchemy Database schemas
│   │   ├── services/
│   │   │   ├── document_service.py  # Docling parser, chunker & SentenceTransformer
│   │   │   ├── qdrant_service.py    # Qdrant collection upserts & search
│   │   │   └── rag_service.py       # RAG logic, Groq SSE client, and escalation manager
│   │   ├── utils/
│   │   │   └── test_rag_pipeline.py # Backend configuration verification script
│   │   └── main.py                  # FastAPI startup orchestrator
│   │
│   ├── Dockerfile
│   └── requirements.txt
│
├── frontend/
│   ├── lib/
│   │   ├── models/
│   │   │   └── models.dart          # Session, Message & Document entities
│   │   ├── providers/
│   │   │   ├── chat_provider.dart   # Chat session flow & SSE network connection
│   │   │   └── settings_provider.dart# Theme & model configuration state
│   │   ├── screens/
│   │   │   ├── chat_screen.dart     # Main Chat area with responsive sidebar layout
│   │   │   ├── document_management_screen.dart # Document indexing & registry center
│   │   │   ├── settings_screen.dart # Custom overrides (base URL, temperature, models)
│   │   │   └── splash_screen.dart   # Onboarding animations
│   │   ├── services/
│   │   │   └── api.dart             # Unified base URL & endpoint constants
│   │   ├── themes/
│   │   │   └── app_theme.dart       # Material 3 slate/indigo colors
│   │   ├── widgets/
│   │   │   └── chat_bubble.dart     # Markdown message box & citation cards
│   │   └── main.dart                # App bootstrap
│   │
│   └── pubspec.yaml
│
├── docker-compose.yml
├── .env
└── .env.example
```

---

## Environment Variables Configuration

Configure the [.env](file:///C:/Users/PC/.gemini/antigravity/scratch/customer_support_rag/.env) file located in the project root:

```env
# Groq API Key (Required for chat completions)
GROQ_API_KEY=your_groq_api_key_here

# Groq Model selection (default: llama-3.3-70b-versatile)
GROQ_MODEL=llama-3.3-70b-versatile

# Vector Database Configurations (default: localhost inside docker)
QDRANT_HOST=localhost
QDRANT_PORT=6333

# Database configuration (default: postgresql)
DATABASE_URL=postgresql://postgres:postgres@localhost:5432/customer_support_rag

# Embeddings model name (default: all-MiniLM-L6-v2)
EMBEDDING_MODEL=all-MiniLM-L6-v2
```

---

## How to Get Started

### 1. Launch Services (Docker Compose)
To start the Qdrant, PostgreSQL, and FastAPI services automatically, run:
```bash
docker-compose up --build -d
```
Verify they are running:
- **API Documentation (Swagger)**: http://localhost:8000/docs
- **Qdrant Dashboard**: http://localhost:6333/dashboard

### 2. Verify Backend Connections (Optional)
Ensure the databases and Groq credentials are correct:
```bash
python backend/app/utils/test_rag_pipeline.py
```

### 3. Start the Frontend (Flutter)
Ensure you have the Flutter SDK installed. Inside the `frontend/` folder, run:
```bash
flutter pub get
flutter run
```
You can compile for Chrome (Web), Windows (Desktop), or run in iOS/Android Simulators.

---

## Key Features Under the Hood

1. **Layout-Aware PDF Parsing**: Utilizes IBM Docling to convert documents into rich Markdown, preserving tables as plaintext structures and capturing accurate page counts.
2. **Chunk Context Traceability**: Rather than splitting files blindly, the RAG indexer traces character chunks back to their parsed headers and page numbers to save precise metadata (such as `page` and `section`) inside Qdrant payloads.
3. **Smart Streaming SSE Protocol**: Streams completions token-by-token. At the end of the stream, it appends a structured metadata block, which the frontend extracts to display clickable source citations and a confidence score.
4. **Auto-Escalation & Ticket Summarization**: Detects sensitive topics or queries indicating frustration, low confidence scores (< 70%), or repeated failures. Upon escalation, it prompts Groq to auto-summarize the conversation history into a structured ticket report.
5. **Multilingual Auto-Align**: Instructs the LLM to auto-detect client queries in Arabic, Urdu, French, Spanish, or English, and reply in the same language.

import json
import re
import datetime
from typing import AsyncGenerator, Dict, Any, List, Optional
from groq import Groq
from sqlalchemy.orm import Session
from app.config.config import settings
from app.database.models import DbSession, DbMessage, DbEscalatedTicket
from app.services.qdrant_service import qdrant_service
from app.services.document_service import document_service

class RagService:
    def __init__(self):
        # We initialized document_service.embedding_model in document_service, so we can reuse it
        self.groq_client = None
        if settings.groq_api_key:
            self.groq_client = Groq(api_key=settings.groq_api_key)
        else:
            print("Warning: GROQ_API_KEY is not set. Groq LLM calls will fail.")

    def get_groq_client(self):
        if not self.groq_client and settings.groq_api_key:
            self.groq_client = Groq(api_key=settings.groq_api_key)
        return self.groq_client

    def detect_escalation_triggers(self, query: str) -> bool:
        """
        Detects if the query contains explicit requests for a human,
        sensitive issues, or legal threats.
        """
        query_lower = query.lower()
        
        # 1. Customer requests human
        human_triggers = ["human", "agent", "representative", "support person", "talk to someone", "call me", "speak to a person", "live agent"]
        if any(trigger in query_lower for trigger in human_triggers):
            return True
            
        # 2. Sensitive / Security / Legal issues
        sensitive_triggers = ["sue", "legal", "lawyer", "court", "hacked", "fraud", "stolen", "breach", "complaint", "police", "scam"]
        if any(trigger in query_lower for trigger in sensitive_triggers):
            return True
            
        return False

    def check_repeated_failed_attempts(self, db: Session, session_id: str) -> bool:
        """
        Checks if the last 2 assistant responses had low confidence.
        If so, recommend escalation.
        """
        # Fetch last 4 messages in the session
        messages = (
            db.query(DbMessage)
            .filter(DbMessage.session_id == session_id)
            .order_by(DbMessage.timestamp.desc())
            .limit(4)
            .all()
        )
        
        assistant_messages = [msg for msg in messages if msg.role == "assistant"]
        
        if len(assistant_messages) >= 2:
            # If both of the last two assistant messages have confidence below 70%
            if all(msg.confidence is not None and msg.confidence < 70 for msg in assistant_messages[:2]):
                return True
        return False

    async def chat_stream(
        self, db: Session, session_id: str, query: str, user_message_id: str, assistant_message_id: str
    ) -> AsyncGenerator[str, None]:
        """
        Executes the RAG pipeline and yields SSE events streaming the LLM response,
        followed by metadata (citations, confidence, escalation recommendation).
        """
        client = self.get_groq_client()
        if not client:
            yield f"data: {json.dumps({'type': 'error', 'content': 'Groq API client is not configured. Please set GROQ_API_KEY.'})}\n\n"
            return

        # 1. Retrieve or create session
        session = db.query(DbSession).filter(DbSession.id == session_id).first()
        if not session:
            session = DbSession(id=session_id, title=query[:30] + "...")
            db.add(session)
            db.commit()

        # 2. Save user message to Postgres
        # We try to detect the language of the query. A simple check is done by the LLM, 
        # but we register it initially.
        user_msg = DbMessage(
            id=user_message_id,
            session_id=session_id,
            role="user",
            content=query,
            timestamp=datetime.datetime.utcnow()
        )
        db.add(user_msg)
        db.commit()

        # 3. Retrieve relevant chunks from Qdrant
        query_vector = document_service.generate_embeddings([query])[0]
        hits = qdrant_service.search_similar(query_vector, top_k=5)
        
        # 4. Build context string and citations mapping
        context_parts = []
        citations_source = []
        
        for idx, hit in enumerate(hits):
            payload = hit["payload"]
            src_num = idx + 1
            context_parts.append(
                f"[Source {src_num}]\n"
                f"Document: {payload.get('document_name', 'Unknown')}\n"
                f"Page: {payload.get('page', 1)}\n"
                f"Section: {payload.get('section', 'General')}\n"
                f"Content: {payload.get('chunk', '')}\n"
            )
            citations_source.append({
                "source_num": src_num,
                "document_name": payload.get("document_name", "Unknown"),
                "page": payload.get("page", 1),
                "section": payload.get("section", "General")
            })

        context_str = "\n---\n".join(context_parts) if context_parts else "No relevant documents found."

        # 5. Fetch recent chat history (last 5 messages) for memory context
        history = (
            db.query(DbMessage)
            .filter(DbMessage.session_id == session_id, DbMessage.id != user_message_id)
            .order_by(DbMessage.timestamp.desc())
            .limit(6)
            .all()
        )
        history.reverse()  # Chronological order
        
        messages_payload = []
        for msg in history:
            messages_payload.append({"role": msg.role, "content": msg.content})

        # 6. Construct prompt
        system_prompt = (
            "You are an AI Customer Support Assistant.\n"
            "Only answer using the provided Context. Do NOT use outside knowledge.\n"
            "If the answer cannot be found inside the retrieved documents, politely say that you cannot find this information in the documentation and suggest escalating to a human.\n"
            "Never fabricate information. Always cite the sources used inline, e.g., [Source 1], [Source 2], etc.\n"
            "You must detect the language of the customer's query and respond in the same language (e.g. English, Urdu, Arabic, French, Spanish).\n\n"
            "At the very end of your response, write a metadata block separated by a line with exactly three dashes: ---\n"
            "Format the metadata block exactly like this:\n"
            "CONFIDENCE: <estimated percentage confidence 0-100 based on how well the context answers the query>\n"
            "ESCALATE: <TRUE or FALSE>\n"
            "CITATIONS_USED: <list of source numbers used, e.g. [1, 3] or None>\n\n"
            f"Context:\n{context_str}"
        )
        
        # Add system prompt and current user query to the Groq payload
        groq_messages = [{"role": "system", "content": system_prompt}]
        groq_messages.extend(messages_payload)
        groq_messages.append({"role": "user", "content": query})

        # 7. Stream completion from Groq
        try:
            stream = client.chat.completions.create(
                model=settings.groq_model,
                messages=groq_messages,
                temperature=0.2,
                stream=True
            )
            
            full_response = ""
            metadata_buffer = ""
            metadata_started = False
            
            # Stream tokens
            for chunk in stream:
                token = chunk.choices[0].delta.content or ""
                full_response += token
                
                # Check for metadata separator
                if "---" in full_response and not metadata_started:
                    metadata_started = True
                    # Yield anything before the separator
                    pre_meta = full_response.split("---")[0]
                    # We only yield the difference (the new characters before ---)
                    yield f"data: {json.dumps({'type': 'content', 'delta': token.split('---')[0]})}\n\n"
                elif metadata_started:
                    # Accumulate metadata tokens, do not stream them as main content
                    metadata_buffer += token
                else:
                    # Stream standard content tokens
                    yield f"data: {json.dumps({'type': 'content', 'delta': token})}\n\n"

            # 8. Parse metadata block
            confidence = 100
            escalate = False
            citations_used = []

            # If metadata didn't get separated cleanly in stream or we have accumulated it:
            raw_meta = ""
            if "---" in full_response:
                raw_meta = full_response.split("---")[-1]
            
            # Extract metadata values using regex
            confidence_match = re.search(r"CONFIDENCE:\s*(\d+)", raw_meta, re.IGNORECASE)
            escalate_match = re.search(r"ESCALATE:\s*(TRUE|FALSE)", raw_meta, re.IGNORECASE)
            citations_match = re.search(r"CITATIONS_USED:\s*\[(.*?)\]", raw_meta, re.IGNORECASE)

            if confidence_match:
                confidence = int(confidence_match.group(1))
            else:
                # Fallback calculation if LLM failed to output confidence:
                # base confidence on Qdrant similarity scores
                if hits:
                    best_score = hits[0]["score"]
                    confidence = min(100, max(0, int((best_score - 0.2) / 0.6 * 100)))
                else:
                    confidence = 0

            if escalate_match:
                escalate = escalate_match.group(1).upper() == "TRUE"
            
            if citations_match:
                cit_str = citations_match.group(1)
                try:
                    # parse numbers from list like "1, 3"
                    cit_nums = [int(n.strip()) for n in cit_str.split(",") if n.strip().isdigit()]
                    citations_used = [c for c in citations_source if c["source_num"] in cit_nums]
                except Exception:
                    pass
            
            # If no citations were explicitly matches but we have sources,
            # and confidence is high, check inline text citations e.g. [Source 1]
            if not citations_used:
                for c in citations_source:
                    if f"[Source {c['source_num']}]" in full_response:
                        citations_used.append(c)

            # 9. Force escalation criteria check
            # Overwrite escalate=True if confidence is low, or trigger conditions are met
            if confidence < 70:
                escalate = True
                
            if self.detect_escalation_triggers(query):
                escalate = True
                
            if self.check_repeated_failed_attempts(db, session_id):
                escalate = True

            # Extract clean response (stripping the metadata separator)
            clean_response = full_response.split("---")[0].strip()
            
            # 10. Save assistant message and ticket (if escalated)
            assistant_msg = DbMessage(
                id=assistant_message_id,
                session_id=session_id,
                role="assistant",
                content=clean_response,
                confidence=confidence,
                language=user_msg.language,  # Save language match
                timestamp=datetime.datetime.utcnow()
            )
            db.add(assistant_msg)
            
            if escalate:
                ticket_summary = self.generate_ticket_summary(query, clean_response)
                ticket = DbEscalatedTicket(
                    session_id=session_id,
                    user_query=query,
                    ai_response=clean_response,
                    summary=json.dumps(ticket_summary),
                    status="escalated"
                )
                db.add(ticket)
                
            db.commit()

            # Yield metadata event to client
            yield f"data: {json.dumps({'type': 'metadata', 'confidence': confidence, 'escalate': escalate, 'citations': citations_used})}\n\n"
            yield "event: close\ndata: end\n\n"
            
        except Exception as e:
            print(f"Error during streaming/RAG: {e}")
            yield f"data: {json.dumps({'type': 'error', 'content': f'RAG error: {str(e)}'})}\n\n"

    def generate_ticket_summary(self, user_query: str, ai_response: str) -> Dict[str, Any]:
        """Generates a structured ticket summary dictionary."""
        # Clean response might contain escalation recommendation
        # Create a fast summary
        issue = user_query
        troubleshooting = "Retrieved document context. Provided AI support."
        resolution = "Escalated to human agent as requested or due to documentation gap."
        
        # We can run a small Groq summarization call synchronously or generate standard summary structure
        client = self.get_groq_client()
        if client:
            try:
                summary_prompt = (
                    "Summarize the following customer support interaction into a JSON object with keys: "
                    "'Issue' (what the customer is asking), 'Troubleshooting' (what steps were taken or suggested), "
                    "and 'Resolution' (what is recommended next).\n\n"
                    f"Customer: {user_query}\n"
                    f"AI Assistant: {ai_response}\n\n"
                    "JSON Output:"
                )
                response = client.chat.completions.create(
                    model=settings.groq_model,
                    messages=[{"role": "user", "content": summary_prompt}],
                    temperature=0.1,
                    response_format={"type": "json_object"}
                )
                res_content = response.choices[0].message.content
                return json.loads(res_content)
            except Exception as e:
                print(f"Error calling Groq for summarization: {e}")
                
        return {
            "Issue": issue,
            "Troubleshooting": troubleshooting,
            "Resolution": resolution
        }

# Initialize singleton
rag_service = RagService()

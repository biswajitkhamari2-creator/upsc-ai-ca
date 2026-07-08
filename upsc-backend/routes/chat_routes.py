from fastapi import APIRouter
from models.schemas import ChatRequest, ChatResponse
from gemini.chat import ask_gemini

router = APIRouter(prefix="/api/chat", tags=["Gemini Q&A"])

@router.post("/", response_model=ChatResponse)
async def chat_with_gemini(req: ChatRequest):
    result = await ask_gemini(req.question, req.context or "")
    return ChatResponse(**result)

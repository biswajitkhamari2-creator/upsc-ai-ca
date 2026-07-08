from pydantic import BaseModel
from typing import List, Optional

class NewsArticle(BaseModel):
    title: str
    summary: Optional[str] = None
    url: str
    source: str
    category: str
    published_at: Optional[str] = None

class NewsResponse(BaseModel):
    total: int
    articles: List[NewsArticle]

class ChatRequest(BaseModel):
    question: str
    context: Optional[str] = None

class ChatResponse(BaseModel):
    answer: str
    sources_used: Optional[List[str]] = None

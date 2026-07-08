from fastapi import APIRouter, Query
from typing import Optional
import asyncio
from scraper.hindu_scraper import scrape_hindu
from scraper.vision_ias_scraper import scrape_vision_ias
from scraper.drishti_scraper import scrape_drishti
from models.schemas import NewsResponse
from utils.cache import news_cache

router = APIRouter(prefix="/api/news", tags=["News"])

@router.get("/", response_model=NewsResponse)
async def get_all_news(
    category: Optional[str] = Query(None),
    source: Optional[str]   = Query(None),
    limit: int              = Query(50, ge=1, le=200)
):
    cached = news_cache.get("all_news")
    if cached is None:
        results = await asyncio.gather(
            scrape_hindu(),
            scrape_vision_ias(),
            scrape_drishti(),
            return_exceptions=True
        )
        all_articles = []
        for r in results:
            if isinstance(r, list):
                all_articles.extend(r)
        news_cache.set("all_news", all_articles)
        cached = all_articles

    filtered = cached
    if category:
        filtered = [a for a in filtered if a.category.lower() == category.lower()]
    if source:
        filtered = [a for a in filtered if source.lower() in a.source.lower()]

    return NewsResponse(total=len(filtered[:limit]), articles=filtered[:limit])

@router.get("/categories")
async def get_categories():
    return {"categories": [
        "Economy", "Environment & Ecology", "Science & Technology",
        "Polity & Governance", "International Relations", "Agriculture",
        "History & Culture", "Health", "Social Issues", "General Studies"
    ]}

@router.post("/refresh")
async def refresh_news():
    news_cache.clear()
    return {"message": "Cache cleared. Next request will fetch fresh news."}

from fastapi import FastAPI
from fastapi.middleware.cors import CORSMiddleware
from routes.news_routes import router as news_router
from routes.chat_routes import router as chat_router
from apscheduler.schedulers.asyncio import AsyncIOScheduler
from utils.cache import news_cache

app = FastAPI(
    title="UPSC App Backend",
    description="News aggregator + Gemini Q&A for UPSC preparation",
    version="2.0.0"
)

app.add_middleware(
    CORSMiddleware,
    allow_origins=["*"],
    allow_credentials=True,
    allow_methods=["*"],
    allow_headers=["*"],
)

app.include_router(news_router)
app.include_router(chat_router)

scheduler = AsyncIOScheduler()

@scheduler.scheduled_job("interval", minutes=60)
async def auto_refresh():
    news_cache.clear()
    print("News cache auto-refreshed")

@app.on_event("startup")
async def startup_event():
    scheduler.start()
    print("UPSC Backend started")

@app.on_event("shutdown")
async def shutdown_event():
    scheduler.shutdown()

@app.get("/")
async def root():
    return {
        "status": "UPSC Backend Running",
        "endpoints": {
            "news": "/api/news",
            "chat": "/api/chat",
            "docs": "/docs"
        }
    }

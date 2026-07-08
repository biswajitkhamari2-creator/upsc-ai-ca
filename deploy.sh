#!/bin/bash
# ============================================================
#   UPSC APP — FULL BACKEND DEPLOY SCRIPT
#   Platform: Google Cloud Run (Antigravity / Serverless)
#   Just fill YOUR_PROJECT_ID and YOUR_GEMINI_API_KEY below
# ============================================================

set -e  # Stop on any error

# ─────────────────────────────────────────
#   🔧 CONFIGURE THESE BEFORE RUNNING
# ─────────────────────────────────────────
PROJECT_ID="your-gcp-project-id"
GEMINI_API_KEY="your-gemini-key"
REGION="us-central1"
SERVICE_NAME="upsc-backend"
IMAGE_NAME="gcr.io/$PROJECT_ID/$SERVICE_NAME"

# ─────────────────────────────────────────
#   STEP 1 — CREATE PROJECT FOLDERS
# ─────────────────────────────────────────
echo "📁 Creating project structure..."
mkdir -p upsc-backend/scraper
mkdir -p upsc-backend/gemini
mkdir -p upsc-backend/routes
mkdir -p upsc-backend/models
mkdir -p upsc-backend/utils
cd upsc-backend

# ─────────────────────────────────────────
#   STEP 2 — WRITE .env
# ─────────────────────────────────────────
echo "📝 Writing .env..."
cat > .env <<EOF
GEMINI_API_KEY=$GEMINI_API_KEY
SCRAPE_INTERVAL_MINUTES=60
EOF

# ─────────────────────────────────────────
#   STEP 3 — WRITE requirements.txt
# ─────────────────────────────────────────
echo "📝 Writing requirements.txt..."
cat > requirements.txt <<'EOF'
fastapi==0.111.0
uvicorn==0.29.0
httpx==0.27.0
beautifulsoup4==4.12.3
lxml==5.2.1
google-generativeai==0.5.4
python-dotenv==1.0.1
apscheduler==3.10.4
cachetools==5.3.3
pydantic==2.7.1
EOF

# ─────────────────────────────────────────
#   STEP 4 — WRITE __init__ files
# ─────────────────────────────────────────
echo "📝 Writing __init__.py files..."
touch scraper/__init__.py
touch gemini/__init__.py
touch routes/__init__.py
touch models/__init__.py
touch utils/__init__.py

# ─────────────────────────────────────────
#   STEP 5 — WRITE models/schemas.py
# ─────────────────────────────────────────
echo "📝 Writing models/schemas.py..."
cat > models/schemas.py <<'EOF'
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
EOF

# ─────────────────────────────────────────
#   STEP 6 — WRITE scraper/filter.py
# ─────────────────────────────────────────
echo "📝 Writing scraper/filter.py..."
cat > scraper/filter.py <<'EOF'
UPSC_WHITELIST = [
    "economy", "gdp", "inflation", "rbi", "fiscal",
    "budget", "policy", "governance", "constitution",
    "parliament", "supreme court", "high court", "judiciary",
    "environment", "climate", "biodiversity", "wildlife",
    "science", "technology", "space", "isro", "nasa",
    "defence", "military", "border", "geopolitics",
    "international", "united nations", "g20", "brics",
    "agriculture", "msp", "irrigation", "food security",
    "health", "education", "scheme", "mission", "yojana",
    "disaster", "earthquake", "cyclone", "flood",
    "upsc", "ias", "civil services", "current affairs",
    "infrastructure", "railways", "highways", "port",
    "renewable energy", "solar", "nuclear", "hydrogen",
    "trade", "export", "import", "wto", "fdi",
    "history", "culture", "heritage", "art", "archaeology",
    "social", "gender", "poverty", "inequality",
    "water", "river", "dam", "groundwater",
    "tribal", "schedule", "reservation", "rights",
    "startup", "innovation", "patent", "research"
]

UPSC_BLACKLIST = [
    "murder", "rape", "crime", "arrested", "killed",
    "attack", "terror attack", "blast", "shooting",
    "drug", "drug bust", "robbery", "theft", "scam fraud",
    "celebrity", "bollywood", "cricket match", "ipl",
    "film", "movie", "actor", "actress", "gossip",
    "viral", "meme", "troll", "wedding", "divorce",
    "accident", "road accident", "hit and run"
]

def is_upsc_relevant(title: str, summary: str = "") -> bool:
    text = (title + " " + (summary or "")).lower()
    for bad in UPSC_BLACKLIST:
        if bad in text:
            return False
    for good in UPSC_WHITELIST:
        if good in text:
            return True
    return False

def categorize(title: str, summary: str = "") -> str:
    text = (title + " " + (summary or "")).lower()
    if any(w in text for w in ["economy", "gdp", "rbi", "inflation", "budget", "fiscal", "trade", "export", "fdi"]):
        return "Economy"
    if any(w in text for w in ["environment", "climate", "biodiversity", "wildlife", "pollution", "solar", "renewable"]):
        return "Environment & Ecology"
    if any(w in text for w in ["science", "technology", "space", "isro", "ai", "research", "patent", "innovation"]):
        return "Science & Technology"
    if any(w in text for w in ["constitution", "parliament", "judiciary", "governance", "policy", "supreme court"]):
        return "Polity & Governance"
    if any(w in text for w in ["international", "geopolitics", "united nations", "g20", "brics", "defence", "border"]):
        return "International Relations"
    if any(w in text for w in ["agriculture", "msp", "irrigation", "food security", "farmer"]):
        return "Agriculture"
    if any(w in text for w in ["history", "culture", "heritage", "art", "archaeology"]):
        return "History & Culture"
    if any(w in text for w in ["health", "disease", "vaccine", "hospital", "nutrition"]):
        return "Health"
    if any(w in text for w in ["social", "gender", "poverty", "tribal", "reservation", "rights"]):
        return "Social Issues"
    return "General Studies"
EOF

# ─────────────────────────────────────────
#   STEP 7 — WRITE scraper/hindu_scraper.py
# ─────────────────────────────────────────
echo "📝 Writing scraper/hindu_scraper.py..."
cat > scraper/hindu_scraper.py <<'EOF'
import httpx
from bs4 import BeautifulSoup
from scraper.filter import is_upsc_relevant, categorize
from models.schemas import NewsArticle

HEADERS = {
    "User-Agent": (
        "Mozilla/5.0 (Windows NT 10.0; Win64; x64) "
        "AppleWebKit/537.36 (KHTML, like Gecko) "
        "Chrome/124.0 Safari/537.36"
    )
}

HINDU_SECTIONS = [
    ("https://www.thehindu.com/sci-tech/", "Science & Technology"),
    ("https://www.thehindu.com/business/Economy/", "Economy"),
    ("https://www.thehindu.com/news/national/", "Polity & Governance"),
    ("https://www.thehindu.com/news/international/", "International Relations"),
    ("https://www.thehindu.com/sci-tech/energy-and-environment/", "Environment & Ecology"),
]

async def scrape_hindu() -> list[NewsArticle]:
    articles = []
    async with httpx.AsyncClient(headers=HEADERS, timeout=15) as client:
        for url, default_category in HINDU_SECTIONS:
            try:
                resp = await client.get(url)
                soup = BeautifulSoup(resp.text, "lxml")
                cards = soup.select("div.story-card, article.story-card-news, div[class*='story']")
                for card in cards[:15]:
                    a_tag = card.find("a", href=True)
                    h_tag = card.find(["h2", "h3", "h4"])
                    p_tag = card.find("p")
                    if not a_tag or not h_tag:
                        continue
                    title   = h_tag.get_text(strip=True)
                    summary = p_tag.get_text(strip=True) if p_tag else ""
                    link    = a_tag["href"]
                    if not link.startswith("http"):
                        link = "https://www.thehindu.com" + link
                    if not is_upsc_relevant(title, summary):
                        continue
                    articles.append(NewsArticle(
                        title=title,
                        summary=summary or None,
                        url=link,
                        source="The Hindu",
                        category=categorize(title, summary) or default_category,
                    ))
            except Exception as e:
                print(f"[Hindu] Error scraping {url}: {e}")
    return articles
EOF

# ─────────────────────────────────────────
#   STEP 8 — WRITE scraper/vision_ias_scraper.py
# ─────────────────────────────────────────
echo "📝 Writing scraper/vision_ias_scraper.py..."
cat > scraper/vision_ias_scraper.py <<'EOF'
import httpx
from bs4 import BeautifulSoup
from scraper.filter import is_upsc_relevant, categorize
from models.schemas import NewsArticle

HEADERS = {
    "User-Agent": (
        "Mozilla/5.0 (Windows NT 10.0; Win64; x64) "
        "AppleWebKit/537.36 Chrome/124.0 Safari/537.36"
    )
}

VISION_IAS_URL = "https://www.visionias.in/current-affairs/"

async def scrape_vision_ias() -> list[NewsArticle]:
    articles = []
    async with httpx.AsyncClient(headers=HEADERS, timeout=15) as client:
        try:
            resp = await client.get(VISION_IAS_URL)
            soup = BeautifulSoup(resp.text, "lxml")
            cards = soup.select("div.card, div.current-affairs-card, article")
            for card in cards[:20]:
                a_tag = card.find("a", href=True)
                h_tag = card.find(["h2", "h3", "h4", "h5"])
                p_tag = card.find("p")
                if not h_tag:
                    continue
                title   = h_tag.get_text(strip=True)
                summary = p_tag.get_text(strip=True) if p_tag else ""
                link    = a_tag["href"] if a_tag else VISION_IAS_URL
                if link and not link.startswith("http"):
                    link = "https://www.visionias.in" + link
                if not is_upsc_relevant(title, summary):
                    continue
                articles.append(NewsArticle(
                    title=title,
                    summary=summary or None,
                    url=link,
                    source="Vision IAS",
                    category=categorize(title, summary),
                ))
        except Exception as e:
            print(f"[VisionIAS] Error: {e}")
    return articles
EOF

# ─────────────────────────────────────────
#   STEP 9 — WRITE scraper/drishti_scraper.py
# ─────────────────────────────────────────
echo "📝 Writing scraper/drishti_scraper.py..."
cat > scraper/drishti_scraper.py <<'EOF'
import httpx
from bs4 import BeautifulSoup
from scraper.filter import is_upsc_relevant, categorize
from models.schemas import NewsArticle

HEADERS = {
    "User-Agent": (
        "Mozilla/5.0 (Windows NT 10.0; Win64; x64) "
        "AppleWebKit/537.36 Chrome/124.0 Safari/537.36"
    )
}

DRISHTI_URL = "https://www.drishtiias.com/current-affairs-news-analysis-editorials"

async def scrape_drishti() -> list[NewsArticle]:
    articles = []
    async with httpx.AsyncClient(headers=HEADERS, timeout=15) as client:
        try:
            resp = await client.get(DRISHTI_URL)
            soup = BeautifulSoup(resp.text, "lxml")
            cards = soup.select("div.article-list, div.news-card, ul.articles-list li, div.border-bottom")
            for card in cards[:20]:
                a_tag = card.find("a", href=True)
                h_tag = card.find(["h2", "h3", "h4", "h5"])
                p_tag = card.find("p")
                if not h_tag:
                    continue
                title   = h_tag.get_text(strip=True)
                summary = p_tag.get_text(strip=True) if p_tag else ""
                link    = a_tag["href"] if a_tag else DRISHTI_URL
                if link and not link.startswith("http"):
                    link = "https://www.drishtiias.com" + link
                if not is_upsc_relevant(title, summary):
                    continue
                articles.append(NewsArticle(
                    title=title,
                    summary=summary or None,
                    url=link,
                    source="Drishti IAS",
                    category=categorize(title, summary),
                ))
        except Exception as e:
            print(f"[Drishti] Error: {e}")
    return articles
EOF

# ─────────────────────────────────────────
#   STEP 10 — WRITE utils/cache.py
# ─────────────────────────────────────────
echo "📝 Writing utils/cache.py..."
cat > utils/cache.py <<'EOF'
import time
from typing import Any, Optional

class SimpleCache:
    def __init__(self, ttl_seconds: int = 3600):
        self._store: dict[str, tuple[Any, float]] = {}
        self.ttl = ttl_seconds

    def get(self, key: str) -> Optional[Any]:
        if key in self._store:
            value, ts = self._store[key]
            if time.time() - ts < self.ttl:
                return value
            del self._store[key]
        return None

    def set(self, key: str, value: Any):
        self._store[key] = (value, time.time())

    def clear(self):
        self._store.clear()

news_cache = SimpleCache(ttl_seconds=3600)
EOF

# ─────────────────────────────────────────
#   STEP 11 — WRITE gemini/chat.py
# ─────────────────────────────────────────
echo "📝 Writing gemini/chat.py..."
cat > gemini/chat.py <<'EOF'
import os
import google.generativeai as genai
from dotenv import load_dotenv

load_dotenv()
genai.configure(api_key=os.getenv("GEMINI_API_KEY"))

model = genai.GenerativeModel(
    model_name="gemini-1.5-flash",
    system_instruction=(
        "You are an expert UPSC Civil Services exam tutor. "
        "Answer only questions relevant to UPSC preparation: "
        "GS Paper 1, 2, 3, 4, Essay, CSAT, Current Affairs, and Optional subjects. "
        "If a question is irrelevant to UPSC, politely redirect the user. "
        "Keep answers concise, well-structured, and mention sources/acts/reports where applicable."
    )
)

async def ask_gemini(question: str, context: str = "") -> dict:
    prompt = question
    if context:
        prompt = (
            f"Based on the following information:\n\n{context}\n\n"
            f"Answer this UPSC-related question: {question}"
        )
    try:
        response = model.generate_content(prompt)
        return {"answer": response.text, "sources_used": ["Gemini 1.5 Flash"]}
    except Exception as e:
        return {"answer": f"Error from Gemini: {str(e)}", "sources_used": []}
EOF

# ─────────────────────────────────────────
#   STEP 12 — WRITE routes/news_routes.py
# ─────────────────────────────────────────
echo "📝 Writing routes/news_routes.py..."
cat > routes/news_routes.py <<'EOF'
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
EOF

# ─────────────────────────────────────────
#   STEP 13 — WRITE routes/chat_routes.py
# ─────────────────────────────────────────
echo "📝 Writing routes/chat_routes.py..."
cat > routes/chat_routes.py <<'EOF'
from fastapi import APIRouter
from models.schemas import ChatRequest, ChatResponse
from gemini.chat import ask_gemini

router = APIRouter(prefix="/api/chat", tags=["Gemini Q&A"])

@router.post("/", response_model=ChatResponse)
async def chat_with_gemini(req: ChatRequest):
    result = await ask_gemini(req.question, req.context or "")
    return ChatResponse(**result)
EOF

# ─────────────────────────────────────────
#   STEP 14 — WRITE main.py
# ─────────────────────────────────────────
echo "📝 Writing main.py..."
cat > main.py <<'EOF'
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
EOF

# ─────────────────────────────────────────
#   STEP 15 — WRITE Dockerfile
# ─────────────────────────────────────────
echo "📝 Writing Dockerfile..."
cat > Dockerfile <<'EOF'
FROM python:3.11-slim
WORKDIR /app
COPY requirements.txt .
RUN pip install --no-cache-dir -r requirements.txt
COPY . .
ENV PORT=8080
CMD ["uvicorn", "main:app", "--host", "0.0.0.0", "--port", "8080"]
EOF

# ─────────────────────────────────────────
#   STEP 16 — WRITE .dockerignore
# ─────────────────────────────────────────
echo "📝 Writing .dockerignore..."
cat > .dockerignore <<'EOF'
__pycache__
*.pyc
*.pyo
.env
.git
*.md
EOF

# ─────────────────────────────────────────
#   STEP 17 — SET GCP PROJECT
# ─────────────────────────────────────────
echo "☁️  Setting GCP project..."
gcloud config set project $PROJECT_ID

# ─────────────────────────────────────────
#   STEP 18 — ENABLE REQUIRED APIs
# ─────────────────────────────────────────
echo "⚙️  Enabling Cloud Run + Container Registry APIs..."
gcloud services enable run.googleapis.com
gcloud services enable containerregistry.googleapis.com
gcloud services enable cloudbuild.googleapis.com

# ─────────────────────────────────────────
#   STEP 19 — BUILD DOCKER IMAGE
# ─────────────────────────────────────────
echo "🐳 Building Docker image..."
gcloud builds submit --tag $IMAGE_NAME

# ─────────────────────────────────────────
#   STEP 20 — DEPLOY TO CLOUD RUN
# ─────────────────────────────────────────
echo "🚀 Deploying to Cloud Run..."
gcloud run deploy $SERVICE_NAME \
  --image $IMAGE_NAME \
  --platform managed \
  --region $REGION \
  --allow-unauthenticated \
  --set-env-vars GEMINI_API_KEY=$GEMINI_API_KEY \
  --memory 512Mi \
  --cpu 1 \
  --min-instances 0 \
  --max-instances 3 \
  --concurrency 80 \
  --timeout 60

# ─────────────────────────────────────────
#   DONE — PRINT LIVE URL
# ─────────────────────────────────────────
echo ""
echo "=============================================="
echo "  UPSC BACKEND DEPLOYED SUCCESSFULLY!"
echo "=============================================="
SERVICE_URL=$(gcloud run services describe $SERVICE_NAME --platform managed --region $REGION --format 'value(status.url)')
echo ""
echo "  Live URL   : $SERVICE_URL"
echo "  API Docs   : $SERVICE_URL/docs"
echo "  News API   : $SERVICE_URL/api/news"
echo "  Chat API   : $SERVICE_URL/api/chat"
echo ""
echo "  Paste your Live URL into your frontend config!"
echo "=============================================="

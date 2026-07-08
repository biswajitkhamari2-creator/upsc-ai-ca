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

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

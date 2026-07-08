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

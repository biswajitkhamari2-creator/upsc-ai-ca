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

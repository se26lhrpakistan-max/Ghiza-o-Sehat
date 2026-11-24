import json
from typing import Any, TypeVar

from fastapi import HTTPException
from google import genai
from google.genai import types
from pydantic import BaseModel, Field

from app.core.config import settings
from app.schemas.gemini import (
    ExplainMealRequest,
    ExplainMealResponse,
    SupportedLanguage,
    WeeklyExplanationRequest,
    WeeklyExplanationResponse,
    WellnessChatRequest,
    WellnessChatResponse,
)

TModel = TypeVar("TModel", bound=BaseModel)

LANGUAGE_INSTRUCTIONS: dict[SupportedLanguage, str] = {
    "en": "Respond entirely in clear, warm English suitable for everyday users in Pakistan.",
    "ur": "Respond entirely in natural, easy-to-read Pakistani Urdu script (اُردو).",
    "roman_ur": (
        "Respond entirely in natural Pakistani Roman Urdu written in the Latin alphabet "
        "(for example: 'Aap ke meal mein...'). Do not switch to Urdu script or full English."
    ),
}

DEFAULT_DISCLAIMERS: dict[SupportedLanguage, str] = {
    "en": (
        "This wellness guidance is educational only and is not a substitute for professional "
        "medical or clinical dietary advice."
    ),
    "ur": (
        "یہ معلومات صرف عمومی صحت اور غذائی آگاہی کے لیے ہیں اور طبی مشورے کا متبادل نہیں ہیں۔"
    ),
    "roman_ur": (
        "Yeh rehnumai sirf aam sehat aur ghizai maloomat ke liye hai, doctor ya dietitian ke "
        "mashware ka mutabadil nahi hai."
    ),
}

BASE_GROUNDING_RULES = """You are Ghiza-o-Sehat's Pakistani Nutrition & Wellness Assistant.
Follow these strict rules without exception:
1. NEVER invent, guess, estimate, or alter calories, kcal/100g, protein, carbs, fat, fiber, vitamins, or percentages.
2. Only repeat numbers that are explicitly present in the structured JSON payload provided to you.
3. If nutrition_status is 'unavailable' or estimated_calories is null, explicitly state that verified calorie data is not yet in the curated food table and do NOT suggest any calorie estimate.
4. Suggest practical, culturally authentic Pakistani dietary adaptations (e.g., whole-wheat chapati, less oil/ghee in salan, baked/grilled instead of deep-fried, fresh salad/raita, balanced dal/sabzi portions).
5. Never diagnose diseases, prescribe medication, or give clinical treatment advice; always keep guidance general and safe."""


class _ExplainMealModelOutput(BaseModel):
    summary: str = Field(..., min_length=1)
    healthier_alternatives: list[str] = Field(default_factory=list)
    portion_tip: str = Field(..., min_length=1)
    disclaimer: str = Field(default="")


class _WeeklyExplanationModelOutput(BaseModel):
    headline: str = Field(..., min_length=1)
    highlights: list[str] = Field(default_factory=list)
    next_week_focus: str = Field(..., min_length=1)
    disclaimer: str = Field(default="")


class _WellnessChatModelOutput(BaseModel):
    reply: str = Field(..., min_length=1)
    suggested_follow_ups: list[str] = Field(default_factory=list)
    disclaimer: str = Field(default="")


def resolve_use_vertexai(api_key: str, configured_flag: bool | None) -> bool:
    """Use Gemini Developer API (AI Studio) by default for both AQ.* and AIza* keys."""
    return bool(configured_flag)


def get_gemini_client() -> genai.Client:
    api_key = settings.GEMINI_API_KEY.strip()
    if not api_key:
        raise HTTPException(
            status_code=503,
            detail=(
                "Gemini AI service is not configured on the backend. "
                "Set GEMINI_API_KEY in backend/.env."
            ),
        )
    use_vertexai = resolve_use_vertexai(api_key, settings.GEMINI_USE_VERTEXAI)
    return genai.Client(api_key=api_key, vertexai=use_vertexai)


def _clean_items(items: list[str], limit: int = 4) -> list[str]:
    return [item.strip() for item in items if item and item.strip()][:limit]


def _resolve_disclaimer(raw_disclaimer: str, language: SupportedLanguage) -> str:
    cleaned = raw_disclaimer.strip()
    return cleaned if cleaned else DEFAULT_DISCLAIMERS[language]


_FALLBACK_STATUS_CODES = {404, 429, 500, 503, 504}


def _should_try_fallback(exc: Exception, has_next_candidate: bool) -> bool:
    if not has_next_candidate:
        return False
    code = getattr(exc, "code", None)
    if code in _FALLBACK_STATUS_CODES:
        return True
    return "timeout" in type(exc).__name__.lower()


def _generate_structured(
    *,
    client: genai.Client,
    system_instruction: str,
    user_payload: str,
    output_schema: type[TModel],
) -> tuple[TModel, str]:
    candidates = settings.gemini_model_candidates or [settings.GEMINI_MODEL]
    response = None
    used_model = candidates[0]

    for index, model_name in enumerate(candidates):
        try:
            response = client.models.generate_content(
                model=model_name,
                contents=user_payload,
                config=types.GenerateContentConfig(
                    system_instruction=system_instruction,
                    temperature=settings.GEMINI_TEMPERATURE,
                    response_mime_type="application/json",
                    response_schema=output_schema,
                ),
            )
            used_model = model_name
            break
        except HTTPException:
            raise
        except Exception as exc:
            if _should_try_fallback(exc, index < len(candidates) - 1):
                continue
            code = getattr(exc, "code", None)
            if code == 403:
                exc_text = f"{getattr(exc, 'message', '')} {exc}".lower()
                if "free tier is not available" in exc_text:
                    detail = (
                        "Google AI Studio free tier is not available for this project. "
                        "Verify your project or enable billing at https://aistudio.google.com/billing, "
                        "or use an API key from an eligible personal AI Studio project."
                    )
                else:
                    detail = (
                        "Gemini API permission denied for the configured key/project. "
                        "Check GEMINI_USE_VERTEXAI and Google Cloud / AI Studio API access."
                    )
            elif code == 429:
                detail = "Gemini API quota or rate limit reached. Please wait and try again."
            elif code == 503:
                detail = "Gemini service is temporarily busy (high demand). Please try again shortly."
            else:
                detail = f"Gemini service failed ({type(exc).__name__}). Please try again later."
            raise HTTPException(status_code=502, detail=detail) from exc

    parsed: Any = getattr(response, "parsed", None)
    if parsed is not None:
        try:
            return output_schema.model_validate(parsed), used_model
        except Exception as exc:
            raise HTTPException(
                status_code=502,
                detail="Gemini returned an unexpected structured payload.",
            ) from exc

    raw_text = (getattr(response, "text", None) or "").strip()
    if not raw_text:
        raise HTTPException(
            status_code=502,
            detail="Gemini returned an empty response.",
        )

    try:
        return output_schema.model_validate_json(raw_text), used_model
    except Exception as exc:
        raise HTTPException(
            status_code=502,
            detail="Gemini returned unreadable JSON output.",
        ) from exc


def explain_meal(
    request: ExplainMealRequest,
    client: genai.Client | None = None,
) -> ExplainMealResponse:
    active_client = client or get_gemini_client()
    grounded = (
        request.nutrition_status == "estimated"
        and request.estimated_calories is not None
    )

    system_instruction = (
        f"{BASE_GROUNDING_RULES}\n"
        f"{LANGUAGE_INSTRUCTIONS[request.language]}\n"
        "Output requirements for JSON fields:\n"
        "- summary: 2-3 clear sentences explaining this meal using only the given verified numbers (or noting unavailable calorie data if unavailable).\n"
        "- healthier_alternatives: 2-3 practical Pakistani-context healthier tweaks or side pairings.\n"
        "- portion_tip: 1 concise portion balance tip referencing only the logged portion weight or household balance.\n"
        "- disclaimer: brief general wellness disclaimer in the requested language."
    )

    payload = json.dumps(
        {
            "task": "explain_meal",
            "grounded_on_database": grounded,
            "meal": request.model_dump(mode="json", exclude={"language"}),
        },
        ensure_ascii=False,
    )

    parsed, used_model = _generate_structured(
        client=active_client,
        system_instruction=system_instruction,
        user_payload=payload,
        output_schema=_ExplainMealModelOutput,
    )

    return ExplainMealResponse(
        food=request.food,
        language=request.language,
        grounded_on_database=grounded,
        summary=parsed.summary.strip(),
        healthier_alternatives=_clean_items(parsed.healthier_alternatives, limit=4),
        portion_tip=parsed.portion_tip.strip(),
        disclaimer=_resolve_disclaimer(parsed.disclaimer, request.language),
        model=used_model,
    )


def explain_weekly_summary(
    request: WeeklyExplanationRequest,
    client: genai.Client | None = None,
) -> WeeklyExplanationResponse:
    active_client = client or get_gemini_client()

    system_instruction = (
        f"{BASE_GROUNDING_RULES}\n"
        f"{LANGUAGE_INSTRUCTIONS[request.language]}\n"
        "Output requirements for JSON fields:\n"
        "- headline: 1 encouraging summary sentence based strictly on the provided weekly statistics.\n"
        "- highlights: 2-4 factual bullet observations quoting only numbers/foods from weekly_summary (note clearly if meals have unavailable calorie entries, or encourage starting logging if total_meals is 0).\n"
        "- next_week_focus: 1 realistic, supportive habit focus for next week in Pakistani home eating.\n"
        "- disclaimer: brief general wellness disclaimer in the requested language."
    )

    payload = json.dumps(
        {
            "task": "explain_weekly_summary",
            "weekly_summary": request.weekly_summary.model_dump(mode="json"),
        },
        ensure_ascii=False,
    )

    parsed, used_model = _generate_structured(
        client=active_client,
        system_instruction=system_instruction,
        user_payload=payload,
        output_schema=_WeeklyExplanationModelOutput,
    )

    return WeeklyExplanationResponse(
        language=request.language,
        headline=parsed.headline.strip(),
        highlights=_clean_items(parsed.highlights, limit=4),
        next_week_focus=parsed.next_week_focus.strip(),
        disclaimer=_resolve_disclaimer(parsed.disclaimer, request.language),
        model=used_model,
    )


def wellness_chat(
    request: WellnessChatRequest,
    client: genai.Client | None = None,
) -> WellnessChatResponse:
    active_client = client or get_gemini_client()

    system_instruction = (
        f"{BASE_GROUNDING_RULES}\n"
        f"{LANGUAGE_INSTRUCTIONS[request.language]}\n"
        "Answer the user's nutrition and Pakistani healthy eating question helpfully and concisely.\n"
        "If recent_meals are supplied, use them only as qualitative context (and repeat exact logged numbers only if explicitly present).\n"
        "Output requirements for JSON fields:\n"
        "- reply: clear, structured answer tailored to Pakistani cuisine and everyday habits.\n"
        "- suggested_follow_ups: 2-3 short follow-up questions the user might ask next in the requested language.\n"
        "- disclaimer: brief general wellness disclaimer in the requested language."
    )

    payload = json.dumps(
        {
            "task": "wellness_chat",
            "recent_meals": [m.model_dump(mode="json") for m in request.recent_meals],
            "history": [turn.model_dump(mode="json") for turn in request.history],
            "current_user_message": request.message.strip(),
        },
        ensure_ascii=False,
    )

    parsed, used_model = _generate_structured(
        client=active_client,
        system_instruction=system_instruction,
        user_payload=payload,
        output_schema=_WellnessChatModelOutput,
    )

    return WellnessChatResponse(
        language=request.language,
        reply=parsed.reply.strip(),
        suggested_follow_ups=_clean_items(parsed.suggested_follow_ups, limit=3),
        disclaimer=_resolve_disclaimer(parsed.disclaimer, request.language),
        model=used_model,
    )

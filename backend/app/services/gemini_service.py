import io
import json
from typing import Any, TypeVar

from fastapi import HTTPException
from google import genai
from google.genai import types
from PIL import Image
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
    "en": (
        "STRICT LANGUAGE RULE: Regardless of the language of the user's question or prior chat history, "
        "respond ENTIRELY in clear, warm English suitable for everyday users in Pakistan."
    ),
    "ur": (
        "STRICT LANGUAGE RULE: Regardless of whether the user's question or prior chat history is in "
        "English or Roman Urdu, you MUST write EVERY single JSON field (reply, summary, headline, "
        "highlights, healthier_alternatives, portion_tip, suggested_follow_ups, disclaimer) ENTIRELY "
        "in natural, easy-to-read Pakistani Urdu script (اُردو). Never respond in English."
    ),
    "roman_ur": (
        "STRICT LANGUAGE RULE: Regardless of whether the user's question or prior chat history is in "
        "English or Urdu script, you MUST write EVERY single JSON field (reply, summary, headline, "
        "highlights, healthier_alternatives, portion_tip, suggested_follow_ups, disclaimer) ENTIRELY "
        "in natural Pakistani Roman Urdu using the Latin alphabet (e.g., 'Aap apne khane ko halka aur "
        "sehatmand banane ke liye...'). Do NOT write full English sentences or Urdu script."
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


class _FoodValidationModelOutput(BaseModel):
    is_food: bool = Field(
        ...,
        description="True only if the image shows real edible food, a cooked dish, snack, fruit, vegetable, dessert, or beverage.",
    )
    is_supported_dish: bool = Field(
        default=True,
        description=(
            "True only if the food clearly matches or closely resembles one of the supported Pakistani dishes "
            "listed in the instructions. Set False for non-food objects AND for foods outside the supported list."
        ),
    )
    detected_subject: str = Field(
        default="",
        description="Short 1-3 word label of what is shown in the image (e.g. 'lantern', 'pizza', 'chicken biryani').",
    )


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
            "required_output_language": request.language,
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


def check_image_is_food(
    image: Image.Image,
    client: genai.Client | None = None,
    supported_classes: list[str] | None = None,
) -> tuple[bool, bool, str | None] | None:
    """
    Uses Gemini Vision to verify BOTH:
      1. Whether the uploaded image depicts real edible food/drink (`is_food`), AND
      2. Whether it belongs to one of the supported Pakistani food classes (`is_supported_dish`).

    Returns:
      - (True, True, subject) if the image is a supported Pakistani dish
      - (True, False, subject) if the image is food, but NOT one of the supported classes (e.g. pizza, burger, apple)
      - (False, False, subject) if the image is NOT a food item (e.g. lantern, flowers, selfie, logo, object)
      - None if Gemini is unconfigured or temporarily unreachable (caller falls back to PyTorch OOD check)
    """
    if client is None and not settings.gemini_configured:
        return None

    try:
        active_client = client or get_gemini_client()
        rgb = image.convert("RGB")
        rgb.thumbnail((384, 384))
        buf = io.BytesIO()
        rgb.save(buf, format="JPEG", quality=75)
        jpeg_bytes = buf.getvalue()

        classes_list = supported_classes
        if not classes_list:
            from app.ml.model_loader import food_model
            classes_list = food_model.classes

        formatted_classes = ", ".join(
            c.replace("_", " ") for c in (classes_list or [])
        )

        system_instruction = (
            "You are a strict food and dish-scope validator for Ghiza-o-Sehat, a Pakistani nutrition app. "
            "First, set is_food=true ONLY if the primary subject of the image is real edible food or a beverage. "
            "Set is_food=false and is_supported_dish=false for lanterns, lamps, fire, flowers, plants, people, "
            "selfies, animals, vehicles, furniture, electronics, clothes, toys, cartoons, drawings, logos, "
            "documents, screenshots, landscapes, solid color tiles, or any non-food object.\n"
            "Second, our visual classifier is ONLY trained on these 36 Pakistani/South Asian dishes: "
            f"[{formatted_classes}]. "
            "Set is_supported_dish=true ONLY if the food in the image clearly matches or is a close visual variant "
            "of one of those 36 dishes (for example, pulao/biryani, chicken/mutton karahi, dal/lentils, roti/chapati, "
            "paratha, naan, kebab, tikka, curry/salan, samosa, pakora, chaat, halwa, gulab jamun, jalebi, ras malai, chai). "
            "Set is_supported_dish=false if it is a food clearly OUTSIDE those 36 dishes (such as pizza, burger, "
            "pasta, spaghetti, noodles, sushi, ramen, tacos, sandwich, hot dog, french fries, steak, fried egg, "
            "pancakes, waffles, donut, cake, pastry, ice cream, chocolate bar, raw fruits like apple/banana/mango, "
            "plain coffee/soda/water, or Western salads/soups). "
            "Always set detected_subject to a short 1-3 word English name of what is actually shown."
        )

        candidates = settings.gemini_model_candidates or [settings.GEMINI_MODEL]
        for index, model_name in enumerate(candidates):
            try:
                response = active_client.models.generate_content(
                    model=model_name,
                    contents=[
                        types.Part.from_bytes(data=jpeg_bytes, mime_type="image/jpeg"),
                        (
                            "Is this image real edible food, and does it match one of the 36 supported "
                            "Pakistani dishes? Respond strictly as JSON."
                        ),
                    ],
                    config=types.GenerateContentConfig(
                        system_instruction=system_instruction,
                        temperature=0.0,
                        response_mime_type="application/json",
                        response_schema=_FoodValidationModelOutput,
                    ),
                )
                parsed = getattr(response, "parsed", None)
                if isinstance(parsed, _FoodValidationModelOutput):
                    subject = parsed.detected_subject.strip() or None
                    supported = bool(parsed.is_food and parsed.is_supported_dish)
                    return bool(parsed.is_food), supported, subject
                raw_text = (getattr(response, "text", None) or "").strip()
                if raw_text:
                    validated = _FoodValidationModelOutput.model_validate_json(raw_text)
                    subject = validated.detected_subject.strip() or None
                    supported = bool(validated.is_food and validated.is_supported_dish)
                    return bool(validated.is_food), supported, subject
            except Exception as exc:
                if _should_try_fallback(exc, index < len(candidates) - 1):
                    continue
                return None
    except Exception:
        return None

    return None

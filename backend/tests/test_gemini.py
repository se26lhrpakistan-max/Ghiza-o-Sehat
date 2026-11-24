from datetime import date
import json
from types import SimpleNamespace

import pytest
from fastapi import HTTPException

from app.core.config import settings
from app.schemas.gemini import (
    ChatTurn,
    ExplainMealRequest,
    RecentMealContext,
    WeeklyExplanationRequest,
    WellnessChatRequest,
)
from app.schemas.summary import DailySummaryItem, FoodFrequencyItem, WeeklySummaryResponse
from app.services.gemini_service import (
    DEFAULT_DISCLAIMERS,
    explain_meal,
    explain_weekly_summary,
    get_gemini_client,
    resolve_use_vertexai,
    wellness_chat,
)


class _FakeModels:
    def __init__(self, response=None, error: Exception | None = None):
        self._response = response
        self._error = error
        self.calls: list[dict] = []

    def generate_content(self, *, model: str, contents: str, config):
        self.calls.append({"model": model, "contents": contents, "config": config})
        if self._error is not None:
            raise self._error
        return self._response


class _FakeClient:
    def __init__(self, response=None, error: Exception | None = None):
        self.models = _FakeModels(response=response, error=error)


def _sample_weekly_summary() -> WeeklySummaryResponse:
    return WeeklySummaryResponse(
        window_start=date(2026, 11, 15),
        window_end=date(2026, 11, 21),
        total_meals=3,
        estimated_meals_count=2,
        unavailable_meals_count=1,
        total_calories=388.5,
        total_grams=350.0,
        active_days_count=2,
        estimated_days_count=1,
        average_daily_calories_active=388.5,
        average_daily_calories_window=55.5,
        min_daily_calories=388.5,
        max_daily_calories=388.5,
        variety_count=2,
        most_frequent_foods=[
            FoodFrequencyItem(
                food="chapati",
                count=2,
                share_percent=66.7,
                total_grams=150.0,
                total_calories=388.5,
            ),
            FoodFrequencyItem(
                food="biryani",
                count=1,
                share_percent=33.3,
                total_grams=200.0,
                total_calories=None,
            ),
        ],
        daily_breakdown=[
            DailySummaryItem(
                date=date(2026, 11, 20),
                meal_count=2,
                estimated_meal_count=2,
                unavailable_meal_count=0,
                total_calories=388.5,
                total_grams=150.0,
            ),
            DailySummaryItem(
                date=date(2026, 11, 21),
                meal_count=1,
                estimated_meal_count=0,
                unavailable_meal_count=1,
                total_calories=0.0,
                total_grams=200.0,
            ),
        ],
    )


def test_resolve_use_vertexai_defaults_to_ai_studio_for_aq_and_aiza_keys():
    assert resolve_use_vertexai("AQ.sampleStudioAuthKey", None) is False
    assert resolve_use_vertexai("AIzaSampleStudioKey", None) is False
    assert resolve_use_vertexai("AQ.sampleStudioAuthKey", False) is False
    assert resolve_use_vertexai("AIzaSampleStudioKey", False) is False
    assert resolve_use_vertexai("AQ.sampleStudioAuthKey", True) is True
    assert resolve_use_vertexai("AIzaSampleStudioKey", True) is True


def test_get_gemini_client_missing_key_raises_503(monkeypatch):
    monkeypatch.setattr(settings, "GEMINI_API_KEY", "")
    with pytest.raises(HTTPException) as exc_info:
        get_gemini_client()
    assert exc_info.value.status_code == 503


def test_explain_meal_estimated_chapati_grounds_on_verified_numbers():
    fake_client = _FakeClient(
        response=SimpleNamespace(
            parsed={
                "summary": "A 100g chapati portion provides 259 kcal based on FAO Pakistan data.",
                "healthier_alternatives": [
                    "Pair with daal or sabzi for fiber and protein.",
                    "Avoid brushing extra ghee on top.",
                    "   ",
                ],
                "portion_tip": "One 100g serving works well alongside a cup of salan and salad.",
                "disclaimer": "",
            },
            text=None,
        )
    )

    result = explain_meal(
        ExplainMealRequest(
            food="chapati",
            portion_grams=100.0,
            estimated_calories=259.0,
            kcal_per_100g=259.0,
            nutrition_status="estimated",
            source="FAO Pakistan Food Composition Table (2001)",
            portion_context="2 small homemade chapatis",
            language="en",
        ),
        client=fake_client,
    )

    assert result.food == "chapati"
    assert result.grounded_on_database is True
    assert result.model == settings.GEMINI_MODEL
    assert result.healthier_alternatives == [
        "Pair with daal or sabzi for fiber and protein.",
        "Avoid brushing extra ghee on top.",
    ]
    assert result.disclaimer == DEFAULT_DISCLAIMERS["en"]

    recorded_payload = json.loads(fake_client.models.calls[0]["contents"])
    assert recorded_payload["meal"]["estimated_calories"] == 259.0
    assert recorded_payload["grounded_on_database"] is True


def test_explain_meal_unavailable_food_marks_ungrounded():
    raw_json = json.dumps(
        {
            "summary": "Biryani calorie estimates are not yet available in the verified food table.",
            "healthier_alternatives": [
                "Use less oil during masala preparation.",
                "Add cucumber raita and fresh kachumber salad.",
            ],
            "portion_tip": "Keep your plate half salad and half rice.",
            "disclaimer": "Educational wellness guidance only.",
        }
    )
    fake_client = _FakeClient(response=SimpleNamespace(parsed=None, text=raw_json))

    result = explain_meal(
        ExplainMealRequest(
            food="biryani",
            portion_grams=250.0,
            estimated_calories=None,
            nutrition_status="unavailable",
            language="roman_ur",
        ),
        client=fake_client,
    )

    assert result.grounded_on_database is False
    assert result.language == "roman_ur"
    system_instruction = fake_client.models.calls[0]["config"].system_instruction
    assert "Roman Urdu" in system_instruction


@pytest.mark.parametrize(
    ("language", "expected_snippet"),
    [
        ("en", "clear, warm English"),
        ("ur", "Pakistani Urdu script"),
        ("roman_ur", "Roman Urdu"),
    ],
)
def test_explain_meal_multilingual_system_instruction(language, expected_snippet):
    fake_client = _FakeClient(
        response=SimpleNamespace(
            parsed={
                "summary": "Localized summary.",
                "healthier_alternatives": ["Tip 1"],
                "portion_tip": "Portion tip.",
                "disclaimer": "Disclaimer.",
            },
            text=None,
        )
    )

    explain_meal(
        ExplainMealRequest(
            food="chapati",
            portion_grams=50.0,
            estimated_calories=129.5,
            nutrition_status="estimated",
            language=language,
        ),
        client=fake_client,
    )

    assert expected_snippet in fake_client.models.calls[0]["config"].system_instruction


def test_explain_weekly_summary_passes_deterministic_stats():
    fake_client = _FakeClient(
        response=SimpleNamespace(
            parsed={
                "headline": "You logged 3 meals across 2 active days with 388.5 estimated kcal.",
                "highlights": [
                    "Chapati was your top logged food (2 meals).",
                    "1 biryani entry does not have verified calorie data yet.",
                ],
                "next_week_focus": "Pair chapati with high-fiber vegetables or daal.",
                "disclaimer": "",
            },
            text=None,
        )
    )

    summary = _sample_weekly_summary()
    result = explain_weekly_summary(
        WeeklyExplanationRequest(weekly_summary=summary, language="ur"),
        client=fake_client,
    )

    assert result.language == "ur"
    assert result.disclaimer == DEFAULT_DISCLAIMERS["ur"]
    assert len(result.highlights) == 2

    sent_payload = json.loads(fake_client.models.calls[0]["contents"])
    assert sent_payload["weekly_summary"]["total_calories"] == 388.5
    assert sent_payload["weekly_summary"]["unavailable_meals_count"] == 1


def test_wellness_chat_includes_history_and_recent_meals():
    fake_client = _FakeClient(
        response=SimpleNamespace(
            parsed={
                "reply": "Use whole-wheat flour and pair two small chapatis with grilled chicken and salad.",
                "suggested_follow_ups": [
                    "Healthy chai snacks?",
                    "How much salad to pair with daal chawal?",
                ],
                "disclaimer": "General wellness guidance only.",
            },
            text=None,
        )
    )

    result = wellness_chat(
        WellnessChatRequest(
            message="How can I make dinner lighter?",
            history=[
                ChatTurn(role="user", content="Salam"),
                ChatTurn(role="assistant", content="Walaikum Assalam!"),
            ],
            recent_meals=[
                RecentMealContext(
                    food="chapati",
                    portion_grams=100.0,
                    calories=259.0,
                    nutrition_status="estimated",
                )
            ],
            language="en",
        ),
        client=fake_client,
    )

    assert "whole-wheat flour" in result.reply
    assert len(result.suggested_follow_ups) == 2
    sent_payload = json.loads(fake_client.models.calls[0]["contents"])
    assert sent_payload["recent_meals"][0]["food"] == "chapati"
    assert len(sent_payload["history"]) == 2


def test_gemini_api_failure_maps_to_502():
    fake_client = _FakeClient(error=RuntimeError("upstream timeout"))

    with pytest.raises(HTTPException) as exc_info:
        explain_meal(
            ExplainMealRequest(
                food="chapati",
                portion_grams=100.0,
                estimated_calories=259.0,
                nutrition_status="estimated",
            ),
            client=fake_client,
        )

    assert exc_info.value.status_code == 502
    assert "RuntimeError" in exc_info.value.detail


def test_gemini_permission_denied_maps_to_actionable_502():
    class _PermissionError(Exception):
        code = 403

    fake_client = _FakeClient(error=_PermissionError("PERMISSION_DENIED"))

    with pytest.raises(HTTPException) as exc_info:
        wellness_chat(WellnessChatRequest(message="Hello"), client=fake_client)

    assert exc_info.value.status_code == 502
    assert "permission denied" in exc_info.value.detail.lower()


def test_gemini_free_tier_unavailable_maps_to_billing_guidance_502():
    class _FreeTierError(Exception):
        code = 403
        message = (
            "The Gemini API free tier is not available for this project. "
            "To use the Gemini API, please set up billing."
        )

    fake_client = _FakeClient(error=_FreeTierError("PERMISSION_DENIED"))

    with pytest.raises(HTTPException) as exc_info:
        wellness_chat(WellnessChatRequest(message="Hello"), client=fake_client)

    assert exc_info.value.status_code == 502
    assert "free tier is not available" in exc_info.value.detail.lower()
    assert "https://aistudio.google.com/billing" in exc_info.value.detail


def test_gemini_invalid_json_maps_to_502():
    fake_client = _FakeClient(response=SimpleNamespace(parsed=None, text="{not-json"))

    with pytest.raises(HTTPException) as exc_info:
        wellness_chat(WellnessChatRequest(message="Hello"), client=fake_client)

    assert exc_info.value.status_code == 502


def test_generate_falls_back_to_next_model_on_503(monkeypatch):
    class _BusyError(Exception):
        code = 503

    monkeypatch.setattr(settings, "GEMINI_MODEL", "gemini-3.5-flash-lite")
    monkeypatch.setattr(settings, "GEMINI_FALLBACK_MODELS", "gemini-3.1-flash-lite")

    called_models: list[str] = []

    class _FallbackModels:
        def generate_content(self, *, model: str, contents: str, config):
            called_models.append(model)
            if model == "gemini-3.5-flash-lite":
                raise _BusyError("high demand")
            return SimpleNamespace(
                parsed={
                    "reply": "Pair one chapati with sabzi and salad.",
                    "suggested_follow_ups": ["Healthy tea snacks?"],
                    "disclaimer": "Educational only.",
                },
                text=None,
            )

    client = SimpleNamespace(models=_FallbackModels())
    result = wellness_chat(WellnessChatRequest(message="Dinner idea?"), client=client)

    assert called_models == ["gemini-3.5-flash-lite", "gemini-3.1-flash-lite"]
    assert result.model == "gemini-3.1-flash-lite"
    assert "chapati" in result.reply

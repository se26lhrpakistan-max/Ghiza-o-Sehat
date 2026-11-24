from typing import Literal

from pydantic import BaseModel, Field

from app.schemas.summary import WeeklySummaryResponse

SupportedLanguage = Literal["en", "ur", "roman_ur"]


class ExplainMealRequest(BaseModel):
    food: str = Field(..., min_length=1, max_length=120)
    portion_grams: float = Field(..., gt=0, le=5000)
    estimated_calories: float | None = Field(default=None, ge=0)
    kcal_per_100g: float | None = Field(default=None, ge=0)
    nutrition_status: Literal["estimated", "unavailable"] = "unavailable"
    source: str | None = Field(default=None, max_length=200)
    portion_context: str | None = Field(default=None, max_length=120)
    language: SupportedLanguage = "en"


class ExplainMealResponse(BaseModel):
    food: str
    language: SupportedLanguage
    grounded_on_database: bool
    summary: str
    healthier_alternatives: list[str]
    portion_tip: str
    disclaimer: str
    model: str


class WeeklyExplanationRequest(BaseModel):
    weekly_summary: WeeklySummaryResponse
    language: SupportedLanguage = "en"


class WeeklyExplanationResponse(BaseModel):
    language: SupportedLanguage
    headline: str
    highlights: list[str]
    next_week_focus: str
    disclaimer: str
    model: str


class ChatTurn(BaseModel):
    role: Literal["user", "assistant"]
    content: str = Field(..., min_length=1, max_length=2000)


class RecentMealContext(BaseModel):
    food: str = Field(..., min_length=1, max_length=120)
    portion_grams: float | None = Field(default=None, gt=0, le=5000)
    calories: float | None = Field(default=None, ge=0)
    nutrition_status: str | None = Field(default=None, max_length=32)


class WellnessChatRequest(BaseModel):
    message: str = Field(..., min_length=1, max_length=2000)
    history: list[ChatTurn] = Field(default_factory=list, max_length=12)
    recent_meals: list[RecentMealContext] = Field(default_factory=list, max_length=10)
    language: SupportedLanguage = "en"


class WellnessChatResponse(BaseModel):
    language: SupportedLanguage
    reply: str
    suggested_follow_ups: list[str]
    disclaimer: str
    model: str

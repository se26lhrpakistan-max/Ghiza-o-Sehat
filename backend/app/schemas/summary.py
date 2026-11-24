"""Pydantic request and response schemas for deterministic weekly meal analytics."""

from datetime import date, datetime
from typing import Literal

from pydantic import BaseModel, ConfigDict, Field, model_validator


class MealLogItem(BaseModel):
    """Single confirmed meal record supplied for deterministic summary aggregation."""

    model_config = ConfigDict(extra="ignore")

    confirmed_food: str = Field(min_length=1, description="Confirmed dish name")
    portion_grams: float = Field(
        gt=0,
        allow_inf_nan=False,
        description="Cooked edible food weight in grams",
    )
    calories: float | None = Field(
        default=None,
        ge=0,
        allow_inf_nan=False,
        description="Verified calories when nutrition data exists; None when unavailable",
    )
    nutrition_status: Literal["estimated", "unavailable"] = "estimated"
    created_at: datetime

    @model_validator(mode="after")
    def validate_nutrition_consistency(self) -> "MealLogItem":
        if self.nutrition_status == "estimated" and self.calories is None:
            raise ValueError("Estimated meal logs require a non-null calorie value.")
        if self.nutrition_status == "unavailable" and self.calories is not None:
            raise ValueError("Unavailable meal logs must not carry a calorie value.")
        return self


class WeeklySummaryRequest(BaseModel):
    """Input payload for deterministic N-day summary computation."""

    model_config = ConfigDict(extra="forbid")

    meals: list[MealLogItem] = Field(default_factory=list)
    window_end: date | None = None
    days: int = Field(default=7, ge=1, le=31)


class DailySummaryItem(BaseModel):
    """Deterministic per-day meal and calorie totals."""

    date: date
    meal_count: int
    estimated_meal_count: int
    unavailable_meal_count: int
    total_calories: float
    total_grams: float


class FoodFrequencyItem(BaseModel):
    """Frequency and portion totals for a confirmed dish in the window."""

    food: str
    count: int
    share_percent: float
    total_grams: float
    total_calories: float | None


class WeeklySummaryResponse(BaseModel):
    """Deterministic weekly summary calculated from confirmed meal logs."""

    window_start: date
    window_end: date
    total_meals: int
    estimated_meals_count: int
    unavailable_meals_count: int
    total_calories: float
    total_grams: float
    active_days_count: int
    estimated_days_count: int
    average_daily_calories_active: float
    average_daily_calories_window: float
    min_daily_calories: float | None
    max_daily_calories: float | None
    variety_count: int
    most_frequent_foods: list[FoodFrequencyItem]
    daily_breakdown: list[DailySummaryItem]

"""Pure deterministic weekly summary calculations from confirmed meal logs."""

from dataclasses import dataclass
from datetime import datetime, timedelta, timezone

from app.schemas.summary import (
    DailySummaryItem,
    FoodFrequencyItem,
    WeeklySummaryRequest,
    WeeklySummaryResponse,
)


@dataclass
class _DayAccumulator:
    meal_count: int = 0
    estimated_meal_count: int = 0
    unavailable_meal_count: int = 0
    total_calories: float = 0.0
    total_grams: float = 0.0


@dataclass
class _FoodAccumulator:
    count: int = 0
    total_grams: float = 0.0
    total_calories: float = 0.0
    has_estimated_calories: bool = False


def compute_weekly_summary(request: WeeklySummaryRequest) -> WeeklySummaryResponse:
    """Aggregate meal counts, daily calories, averages, variety, and food frequency."""
    window_end = request.window_end or datetime.now(timezone.utc).date()
    window_start = window_end - timedelta(days=request.days - 1)

    day_buckets: dict = {}
    for offset in range(request.days):
        day = window_start + timedelta(days=offset)
        day_buckets[day] = _DayAccumulator()

    food_buckets: dict[str, _FoodAccumulator] = {}
    total_meals = 0
    estimated_meals_count = 0
    unavailable_meals_count = 0
    total_calories = 0.0
    total_grams = 0.0

    for meal in request.meals:
        meal_date = meal.created_at.date()
        if meal_date < window_start or meal_date > window_end:
            continue

        total_meals += 1
        total_grams += meal.portion_grams

        day_acc = day_buckets[meal_date]
        day_acc.meal_count += 1
        day_acc.total_grams += meal.portion_grams

        food_acc = food_buckets.setdefault(meal.confirmed_food, _FoodAccumulator())
        food_acc.count += 1
        food_acc.total_grams += meal.portion_grams

        if meal.nutrition_status == "estimated" and meal.calories is not None:
            estimated_meals_count += 1
            total_calories += meal.calories
            day_acc.estimated_meal_count += 1
            day_acc.total_calories += meal.calories
            food_acc.has_estimated_calories = True
            food_acc.total_calories += meal.calories
        else:
            unavailable_meals_count += 1
            day_acc.unavailable_meal_count += 1

    daily_breakdown = [
        DailySummaryItem(
            date=day,
            meal_count=acc.meal_count,
            estimated_meal_count=acc.estimated_meal_count,
            unavailable_meal_count=acc.unavailable_meal_count,
            total_calories=round(acc.total_calories, 4),
            total_grams=round(acc.total_grams, 4),
        )
        for day, acc in sorted(day_buckets.items())
    ]

    active_days_count = sum(1 for item in daily_breakdown if item.meal_count > 0)
    estimated_days = [
        item for item in daily_breakdown if item.estimated_meal_count > 0
    ]
    estimated_days_count = len(estimated_days)

    average_daily_calories_active = (
        round(total_calories / estimated_days_count, 2)
        if estimated_days_count > 0
        else 0.0
    )
    average_daily_calories_window = round(total_calories / request.days, 2)
    min_daily_calories = (
        min(item.total_calories for item in estimated_days)
        if estimated_days
        else None
    )
    max_daily_calories = (
        max(item.total_calories for item in estimated_days)
        if estimated_days
        else None
    )

    sorted_foods = sorted(
        food_buckets.items(),
        key=lambda entry: (-entry[1].count, entry[0]),
    )
    most_frequent_foods = [
        FoodFrequencyItem(
            food=food,
            count=acc.count,
            share_percent=round(acc.count * 100.0 / total_meals, 1)
            if total_meals > 0
            else 0.0,
            total_grams=round(acc.total_grams, 4),
            total_calories=round(acc.total_calories, 4)
            if acc.has_estimated_calories
            else None,
        )
        for food, acc in sorted_foods
    ]

    return WeeklySummaryResponse(
        window_start=window_start,
        window_end=window_end,
        total_meals=total_meals,
        estimated_meals_count=estimated_meals_count,
        unavailable_meals_count=unavailable_meals_count,
        total_calories=round(total_calories, 4),
        total_grams=round(total_grams, 4),
        active_days_count=active_days_count,
        estimated_days_count=estimated_days_count,
        average_daily_calories_active=average_daily_calories_active,
        average_daily_calories_window=average_daily_calories_window,
        min_daily_calories=min_daily_calories,
        max_daily_calories=max_daily_calories,
        variety_count=len(food_buckets),
        most_frequent_foods=most_frequent_foods,
        daily_breakdown=daily_breakdown,
    )

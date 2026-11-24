"""Unit and API tests for deterministic Step 23 weekly meal analytics."""

from datetime import date, datetime, timezone

import pytest
from fastapi.testclient import TestClient
from pydantic import ValidationError

from app.main import app
from app.schemas.summary import MealLogItem, WeeklySummaryRequest
from app.services.summary_service import compute_weekly_summary


def _meal(
    food: str,
    grams: float,
    day: date,
    calories: float | None = None,
    status: str = "estimated",
) -> MealLogItem:
    return MealLogItem(
        confirmed_food=food,
        portion_grams=grams,
        calories=calories,
        nutrition_status=status,
        created_at=datetime(day.year, day.month, day.day, 13, 0, tzinfo=timezone.utc),
    )


def test_empty_weekly_summary():
    result = compute_weekly_summary(
        WeeklySummaryRequest(meals=[], window_end=date(2026, 11, 21), days=7)
    )
    assert result.window_start == date(2026, 11, 15)
    assert result.window_end == date(2026, 11, 21)
    assert result.total_meals == 0
    assert result.estimated_meals_count == 0
    assert result.unavailable_meals_count == 0
    assert result.total_calories == 0.0
    assert result.total_grams == 0.0
    assert result.active_days_count == 0
    assert result.estimated_days_count == 0
    assert result.average_daily_calories_active == 0.0
    assert result.average_daily_calories_window == 0.0
    assert result.min_daily_calories is None
    assert result.max_daily_calories is None
    assert result.variety_count == 0
    assert result.most_frequent_foods == []
    assert len(result.daily_breakdown) == 7


def test_chapati_only_summary_and_minmax():
    meals = [
        _meal("chapati", 50, date(2026, 11, 20), calories=129.5),
        _meal("chapati", 50, date(2026, 11, 21), calories=129.5),
        _meal("chapati", 50, date(2026, 11, 21), calories=129.5),
    ]
    result = compute_weekly_summary(
        WeeklySummaryRequest(meals=meals, window_end=date(2026, 11, 21))
    )
    assert result.total_meals == 3
    assert result.estimated_meals_count == 3
    assert result.total_calories == pytest.approx(388.5)
    assert result.total_grams == pytest.approx(150.0)
    assert result.active_days_count == 2
    assert result.estimated_days_count == 2
    assert result.average_daily_calories_active == pytest.approx(194.25)
    assert result.average_daily_calories_window == pytest.approx(55.5)
    assert result.min_daily_calories == pytest.approx(129.5)
    assert result.max_daily_calories == pytest.approx(259.0)
    assert result.variety_count == 1
    assert result.most_frequent_foods[0].food == "chapati"
    assert result.most_frequent_foods[0].count == 3
    assert result.most_frequent_foods[0].share_percent == pytest.approx(100.0)


def test_mixed_estimated_and_unavailable_meals_and_window_exclusion():
    meals = [
        # Outside window (Nov 14 when window is Nov 15..Nov 21)
        _meal("chapati", 100, date(2026, 11, 14), calories=259.0),
        # Inside window
        _meal("chapati", 50, date(2026, 11, 18), calories=129.5),
        _meal("biryani", 250, date(2026, 11, 19), calories=None, status="unavailable"),
        _meal("dal_tadka", 180, date(2026, 11, 20), calories=None, status="unavailable"),
        _meal("butter_chicken", 200, date(2026, 11, 20), calories=None, status="unavailable"),
        _meal("biryani", 200, date(2026, 11, 21), calories=None, status="unavailable"),
    ]
    result = compute_weekly_summary(
        WeeklySummaryRequest(meals=meals, window_end=date(2026, 11, 21))
    )
    assert result.total_meals == 5
    assert result.estimated_meals_count == 1
    assert result.unavailable_meals_count == 4
    assert result.total_calories == pytest.approx(129.5)
    assert result.total_grams == pytest.approx(880.0)
    assert result.active_days_count == 4
    assert result.estimated_days_count == 1
    assert result.min_daily_calories == pytest.approx(129.5)
    assert result.max_daily_calories == pytest.approx(129.5)
    assert result.variety_count == 4

    # Tie breaking for count == 1 should be alphabetical: butter_chicken, chapati, dal_tadka
    assert [item.food for item in result.most_frequent_foods] == [
        "biryani",
        "butter_chicken",
        "chapati",
        "dal_tadka",
    ]
    assert result.most_frequent_foods[0].total_calories is None
    assert result.most_frequent_foods[2].total_calories == pytest.approx(129.5)


def test_rejects_inconsistent_meal_status():
    with pytest.raises(ValidationError):
        MealLogItem(
            confirmed_food="chapati",
            portion_grams=50,
            calories=None,
            nutrition_status="estimated",
            created_at=datetime(2026, 11, 21, 12, 0, tzinfo=timezone.utc),
        )
    with pytest.raises(ValidationError):
        MealLogItem(
            confirmed_food="biryani",
            portion_grams=200,
            calories=300,
            nutrition_status="unavailable",
            created_at=datetime(2026, 11, 21, 12, 0, tzinfo=timezone.utc),
        )


def test_weekly_summary_endpoint():
    with TestClient(app) as client:
        response = client.post(
            "/weekly-summary",
            json={
                "window_end": "2026-11-21",
                "meals": [
                    {
                        "confirmed_food": "chapati",
                        "portion_grams": 50,
                        "calories": 129.5,
                        "nutrition_status": "estimated",
                        "created_at": "2026-11-21T12:00:00Z",
                    },
                    {
                        "confirmed_food": "biryani",
                        "portion_grams": 250,
                        "calories": None,
                        "nutrition_status": "unavailable",
                        "created_at": "2026-11-21T19:00:00Z",
                    },
                ],
            },
        )
    assert response.status_code == 200
    data = response.json()
    assert data["total_meals"] == 2
    assert data["estimated_meals_count"] == 1
    assert data["unavailable_meals_count"] == 1
    assert data["total_calories"] == pytest.approx(129.5)
    assert data["variety_count"] == 2

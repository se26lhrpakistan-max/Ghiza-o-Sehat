"""
Ghiza-o-Sehat FastAPI Inference Server.

Sprint Target:
1. GET /health    -> Confirms API and model status
2. GET /classes   -> Returns the 36 loaded food classes from food_classes_v2.json
3. POST /predict  -> Accepts image file, returns top-3 predictions with confidence scores
"""

from contextlib import asynccontextmanager
from typing import AsyncGenerator
from fastapi import FastAPI, File, UploadFile, status
from fastapi.middleware.cors import CORSMiddleware
from fastapi.responses import JSONResponse

from app.core.config import settings
from app.ml.model_loader import food_model
from app.schemas.gemini import (
    ExplainMealRequest,
    ExplainMealResponse,
    WeeklyExplanationRequest,
    WeeklyExplanationResponse,
    WellnessChatRequest,
    WellnessChatResponse,
)
from app.schemas.nutrition import CalorieEstimate, EstimateCaloriesRequest, NutritionUnavailable
from app.schemas.summary import WeeklySummaryRequest, WeeklySummaryResponse
from app.services.gemini_service import explain_meal, explain_weekly_summary, wellness_chat
from app.services.nutrition_service import estimate_calories
from app.services.summary_service import compute_weekly_summary
from app.schemas.prediction import (
    ClassesResponse,
    HealthResponse,
    PredictResponse,
)
from app.services.prediction_service import (
    open_and_verify_image,
    predict_food_image,
    validate_image_upload,
)


@asynccontextmanager
async def lifespan(app: FastAPI) -> AsyncGenerator[None, None]:
    """
    Application lifespan context manager.
    Loads the PyTorch EfficientNet-B0 model once at startup into memory.
    """
    print("=" * 60)
    print("Starting Ghiza-o-Sehat Inference Server...")
    print(f"Loading model from: {settings.model_dir}")
    try:
        food_model.load()
        print(f"Model loaded successfully! Version: {food_model.version}")
        print(f"Recognized classes ({len(food_model.classes)}): {food_model.classes}")
        print("=" * 60)
    except Exception as exc:
        print(f"CRITICAL: Failed to load model at startup: {exc}")
        raise exc

    yield

    print("Shutting down Ghiza-o-Sehat Inference Server...")


app = FastAPI(
    title=settings.APP_NAME,
    version=settings.APP_VERSION,
    description=(
        "FastAPI backend for Ghiza-o-Sehat Pakistani food recognition. "
        "Uses EfficientNet-B0 transfer learning with human-in-the-loop confirmation."
    ),
    lifespan=lifespan,
)

# Enable CORS without wildcard credentials (FastAPI backend uses no cookie auth)
app.add_middleware(
    CORSMiddleware,
    allow_origins=["*"],
    allow_credentials=False,
    allow_methods=["*"],
    allow_headers=["*"],
)

@app.get(
    "/health",
    response_model=HealthResponse,
    summary="Health and model readiness check",
    tags=["System"],
)
async def get_health() -> HealthResponse:
    """
    Confirms whether the API is alive and the model is loaded into memory.
    """
    return HealthResponse(
        status="healthy" if food_model.is_ready else "initializing",
        model_ready=food_model.is_ready,
        model_version=food_model.version,
        classes_count=len(food_model.classes),
        device=str(food_model.device),
    )


@app.get(
    "/classes",
    response_model=ClassesResponse,
    summary="List supported food classes",
    tags=["ML Model"],
)
async def get_classes() -> ClassesResponse:
    """
    Returns the exact 36 Pakistani food classes loaded dynamically from food_classes_v2.json.
    """
    return ClassesResponse(
        classes=food_model.classes,
        count=len(food_model.classes),
    )


@app.post(
    "/predict",
    response_model=PredictResponse,
    status_code=status.HTTP_200_OK,
    summary="Predict food class from uploaded meal photo",
    tags=["ML Model"],
)
async def predict_meal(
    file: UploadFile = File(..., description="Uploaded meal image (JPEG, PNG, or WebP)"),
) -> PredictResponse:
    """
    Accepts an uploaded image file and returns:
    - Top predicted Pakistani food class
    - Top-3 candidate predictions with model confidence scores
    - Active model version
    - needs_confirmation: true (always true to enforce human-in-the-loop confirmation)
    """
    # 1. Validate MIME type, non-empty, and file size
    file_bytes = await validate_image_upload(file)

    # 2. Decode and verify image integrity with Pillow
    image = open_and_verify_image(file_bytes)

    # 3. Preprocess and run inference
    result = predict_food_image(image)

    return result


@app.post(
    "/estimate-calories",
    response_model=CalorieEstimate | NutritionUnavailable,
    summary="Estimate calories for a confirmed food and user-supplied weight in grams",
    tags=["Nutrition"],
)
async def estimate_meal_calories(
    request: EstimateCaloriesRequest,
) -> CalorieEstimate | NutritionUnavailable:
    return estimate_calories(request)


@app.post(
    "/weekly-summary",
    response_model=WeeklySummaryResponse,
    summary="Compute deterministic weekly nutrition summary from confirmed meal logs",
    tags=["Analytics"],
)
async def get_weekly_summary(
    request: WeeklySummaryRequest,
) -> WeeklySummaryResponse:
    return compute_weekly_summary(request)


@app.post(
    "/explain-meal",
    response_model=ExplainMealResponse,
    summary="Generate localized wellness explanation and healthier swaps for a confirmed meal",
    tags=["Gemini AI"],
)
def explain_meal_endpoint(request: ExplainMealRequest) -> ExplainMealResponse:
    return explain_meal(request)


@app.post(
    "/weekly-explanation",
    response_model=WeeklyExplanationResponse,
    summary="Narrate computed weekly summary stats using Gemini without inventing numbers",
    tags=["Gemini AI"],
)
def explain_weekly_summary_endpoint(
    request: WeeklyExplanationRequest,
) -> WeeklyExplanationResponse:
    return explain_weekly_summary(request)


@app.post(
    "/chat",
    response_model=WellnessChatResponse,
    summary="Pakistani diet & wellness Q&A assistant powered by Gemini",
    tags=["Gemini AI"],
)
def wellness_chat_endpoint(request: WellnessChatRequest) -> WellnessChatResponse:
    return wellness_chat(request)


@app.get("/", summary="Root API Info", tags=["System"])
async def root() -> JSONResponse:
    """Convenience endpoint providing API summary and Swagger link."""
    return JSONResponse({
        "project": "Ghiza-o-Sehat",
        "description": "Pakistani Diet & Wellness Assistant Backend",
        "docs": "/docs",
        "health": "/health",
        "classes": "/classes",
        "predict": "/predict",
        "weekly_summary": "/weekly-summary",
        "explain_meal": "/explain-meal",
        "weekly_explanation": "/weekly-explanation",
        "chat": "/chat",
    })

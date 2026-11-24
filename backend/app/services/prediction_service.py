"""
Prediction service handling image validation, preprocessing, and inference.

Beginner Explanation:
1. When a user uploads a file, we check:
   - Is it an allowed image format (JPEG, PNG, WebP)?
   - Is it too large (over 10MB) or empty (0 bytes)?
   - Can Pillow read the image without corruption?
2. If valid, we pass the image to our PyTorch model.
3. We calculate softmax scores (probabilities that sum to 100%).
4. We pick the top 3 highest scoring foods and return them.
"""

import io
from fastapi import HTTPException, UploadFile, status
from PIL import Image, UnidentifiedImageError
import torch

from app.core.config import settings
from app.ml.model_loader import food_model
from app.ml.transforms import preprocess_image
from app.schemas.prediction import ClassPrediction, PredictResponse

ALLOWED_IMAGE_FORMATS: set[str] = {"JPEG", "PNG", "WEBP"}
MAX_IMAGE_PIXELS: int = 25_000_000
_UPLOAD_CHUNK_SIZE: int = 64 * 1024


async def validate_image_upload(file: UploadFile) -> bytes:
    """
    Validates uploaded file MIME type and size, then returns the file bytes.
    Raises HTTPException (400 or 413) if invalid.
    """
    # 1. Normalize and validate Content-Type header (stripping optional MIME parameters)
    content_type = (file.content_type or "").split(";", 1)[0].strip().lower()
    if content_type not in settings.ALLOWED_CONTENT_TYPES:
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST,
            detail=(
                f"Unsupported file type: '{file.content_type}'. "
                f"Allowed types are: {', '.join(sorted(settings.ALLOWED_CONTENT_TYPES))}."
            ),
        )

    # 2. Stream uploaded bytes in bounded chunks in memory, aborting early on oversize uploads
    max_bytes = settings.MAX_IMAGE_SIZE_BYTES
    max_mb = max_bytes // (1024 * 1024)
    status_code = getattr(status, "HTTP_413_CONTENT_TOO_LARGE", status.HTTP_413_REQUEST_ENTITY_TOO_LARGE)
    chunk_size = min(_UPLOAD_CHUNK_SIZE, max(1, max_bytes + 1))

    buffer = bytearray()
    while True:
        chunk = await file.read(chunk_size)
        if not chunk:
            break
        buffer.extend(chunk)
        if len(buffer) > max_bytes:
            raise HTTPException(
                status_code=status_code,
                detail=f"File exceeds maximum allowed size of {max_mb} MB.",
            )

    file_bytes = bytes(buffer)

    # 3. Check for empty file
    if len(file_bytes) == 0:
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST,
            detail="The uploaded file is empty.",
        )

    return file_bytes


def open_and_verify_image(file_bytes: bytes) -> Image.Image:
    """
    Attempts to parse the image using PIL and verifies format, dimensions, and integrity.
    """
    bomb_error = getattr(Image, "DecompressionBombError", ValueError)
    try:
        image = Image.open(io.BytesIO(file_bytes))
        detected_format = (image.format or "").upper()
        if detected_format not in ALLOWED_IMAGE_FORMATS:
            raise HTTPException(
                status_code=status.HTTP_400_BAD_REQUEST,
                detail=(
                    f"Unsupported image format: '{detected_format or 'unknown'}'. "
                    "Only JPEG, PNG, and WebP images are accepted."
                ),
            )
        width, height = image.size
        if width <= 0 or height <= 0 or (width * height) > MAX_IMAGE_PIXELS:
            raise HTTPException(
                status_code=status.HTTP_400_BAD_REQUEST,
                detail=f"Image resolution exceeds maximum allowed limit of {MAX_IMAGE_PIXELS:,} pixels.",
            )
        image.verify()  # Verifies file integrity
        # Re-open after verify() because verify() closes the underlying image pointer
        image = Image.open(io.BytesIO(file_bytes))
        return image
    except HTTPException:
        raise
    except (UnidentifiedImageError, bomb_error, OSError, ValueError) as err:
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST,
            detail=f"Invalid or corrupted image file: {str(err)}",
        ) from err


def predict_food_image(image: Image.Image) -> PredictResponse:
    """
    Runs model inference on the validated PIL image and returns top 3 predictions.
    """
    if not food_model.is_ready or food_model.model is None:
        raise HTTPException(
            status_code=status.HTTP_503_SERVICE_UNAVAILABLE,
            detail="Model is not ready. Application is initializing.",
        )

    # 1. Preprocess the image into a [1, 3, 224, 224] tensor
    input_tensor = preprocess_image(image)

    # 2. Run inference in evaluation mode without tracking gradients
    with torch.no_grad():
        logits = food_model.model(input_tensor)
        # Softmax converts raw logits into confidence scores that sum to 1.0
        probabilities = torch.softmax(logits, dim=1)[0]

    # 3. Get top 3 predictions
    k = min(3, len(food_model.classes))
    top_scores, top_indices = torch.topk(probabilities, k=k)

    top3_predictions: list[ClassPrediction] = []
    for score, idx in zip(top_scores.tolist(), top_indices.tolist()):
        class_name = food_model.classes[idx]
        confidence_percent = round(score * 100.0, 2)
        top3_predictions.append(
            ClassPrediction(food_class=class_name, confidence=confidence_percent)
        )

    primary = top3_predictions[0]

    return PredictResponse(
        prediction=primary.food_class,
        confidence=primary.confidence,
        top3=top3_predictions,
        model_version=food_model.version,
        needs_confirmation=True,
    )

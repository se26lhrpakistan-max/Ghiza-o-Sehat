from pathlib import Path
from pydantic_settings import BaseSettings, SettingsConfigDict


class Settings(BaseSettings):
    """
    Application configuration settings.
    Beginner-friendly: Centralizes all paths and constants so they aren't scattered across files.
    """
    model_config = SettingsConfigDict(
        env_file=Path(__file__).resolve().parents[2] / ".env",
        env_file_encoding="utf-8",
        extra="ignore",
    )

    APP_NAME: str = "Ghiza-o-Sehat Inference API"
    GEMINI_API_KEY: str = ""
    GEMINI_MODEL: str = "gemini-3.5-flash-lite"
    GEMINI_FALLBACK_MODELS: str = "gemini-3.1-flash-lite,gemini-flash-lite-latest"
    GEMINI_USE_VERTEXAI: bool = False
    GEMINI_TEMPERATURE: float = 0.3
    APP_VERSION: str = "1.0.0"
    API_PREFIX: str = ""

    # Path to the backend root directory (e.g., .../ghiza-o-sehat/backend)
    BACKEND_DIR: Path = Path(__file__).resolve().parent.parent.parent

    # Look for model artifacts in 'model' first, fallback to 'models'
    MODEL_DIR_NAME: str = "model"

    # Image upload constraints
    MAX_IMAGE_SIZE_BYTES: int = 10 * 1024 * 1024  # 10 MB maximum
    ALLOWED_CONTENT_TYPES: set[str] = {
        "image/jpeg",
        "image/png",
        "image/webp",
        "image/jpg",
    }

    # Model input specifications
    IMAGE_SIZE: tuple[int, int] = (288, 288)
    NORM_MEAN: list[float] = [0.485, 0.456, 0.406]
    NORM_STD: list[float] = [0.229, 0.224, 0.225]

    @property
    def model_dir(self) -> Path:
        """Resolves the active model directory."""
        primary = self.BACKEND_DIR / self.MODEL_DIR_NAME
        fallback = self.BACKEND_DIR / "models"
        if primary.exists():
            return primary
        if fallback.exists():
            return fallback
        return primary

    # Active model artifact filenames (Model V3 ConvNeXt-Tiny is active; V1 & V2 remain archived in backend/model/)
    MODEL_WEIGHTS_FILENAME: str = "ghiza_convnext_tiny_v3.pth"
    MODEL_CLASSES_FILENAME: str = "food_classes_v3.json"
    MODEL_METADATA_FILENAME: str = "model_metadata_v3.json"

    @property
    def weights_path(self) -> Path:
        return self.model_dir / self.MODEL_WEIGHTS_FILENAME

    @property
    def classes_path(self) -> Path:
        return self.model_dir / self.MODEL_CLASSES_FILENAME

    @property
    def metadata_path(self) -> Path:
        return self.model_dir / self.MODEL_METADATA_FILENAME

    @property
    def gemini_configured(self) -> bool:
        return bool(self.GEMINI_API_KEY.strip())

    @property
    def gemini_model_candidates(self) -> list[str]:
        candidates: list[str] = []
        for raw in [self.GEMINI_MODEL, *self.GEMINI_FALLBACK_MODELS.split(",")]:
            name = raw.strip()
            if name and name not in candidates:
                candidates.append(name)
        return candidates


settings = Settings()

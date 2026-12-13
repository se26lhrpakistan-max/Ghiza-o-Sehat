"""
Model loader module for Ghiza-o-Sehat.

Beginner Explanation:
- Neural network weights are large and take time/CPU memory to load.
- Loading the model once at startup and keeping it in memory allows
  requests to run predictions in milliseconds without reloading the file every time.
- The model is put in 'eval()' mode to freeze dropout and batch normalization layers.
"""

import json
from pathlib import Path
from typing import Any
import torch
import torch.nn as nn
from torchvision.models import convnext_tiny, efficientnet_b0, efficientnet_v2_s

from app.core.config import settings


def _build_architecture(architecture: str, num_classes: int) -> nn.Module:
    arch = (architecture or "efficientnet_b0").strip().lower()
    if arch == "convnext_tiny":
        model = convnext_tiny(weights=None)
        in_features = model.classifier[2].in_features
        model.classifier[2] = nn.Linear(in_features, num_classes)
        return model
    if arch == "efficientnet_v2_s":
        model = efficientnet_v2_s(weights=None)
        in_features = model.classifier[1].in_features
        model.classifier[1] = nn.Linear(in_features, num_classes)
        return model
    if arch == "efficientnet_b0":
        model = efficientnet_b0(weights=None)
        in_features = model.classifier[1].in_features
        model.classifier[1] = nn.Linear(in_features, num_classes)
        return model
    raise ValueError(f"Unsupported model architecture in metadata: '{architecture}'")


class FoodModel:
    """
    Singleton wrapper holding the PyTorch model and associated class metadata.
    """

    def __init__(self) -> None:
        self.device = torch.device("cpu")
        self.classes: list[str] = []
        self.metadata: dict[str, Any] = {}
        self.version: str = "v1"
        self.architecture: str = "efficientnet_b0"
        self.input_size: tuple[int, int] = settings.IMAGE_SIZE
        self.model: nn.Module | None = None
        self.is_ready: bool = False

    def load(
        self,
        weights_path: Path | None = None,
        classes_path: Path | None = None,
        metadata_path: Path | None = None,
    ) -> None:
        """
        Loads the class list, metadata, and PyTorch model state dictionary.
        """
        weights_file = weights_path or settings.weights_path
        classes_file = classes_path or settings.classes_path
        metadata_file = metadata_path or settings.metadata_path

        # 1. Validate file existence
        if not classes_file.exists():
            raise FileNotFoundError(f"Classes file not found at: {classes_file}")
        if not weights_file.exists():
            raise FileNotFoundError(f"Model weights file not found at: {weights_file}")

        # 2. Read class order from food_classes.json (single source of truth)
        with open(classes_file, "r", encoding="utf-8") as f:
            self.classes = json.load(f)

        if not isinstance(self.classes, list) or len(self.classes) == 0:
            raise ValueError("food_classes.json must contain a non-empty list of class names.")

        # 3. Read metadata if available
        if metadata_file.exists():
            with open(metadata_file, "r", encoding="utf-8") as f:
                self.metadata = json.load(f)
                self.version = self.metadata.get("model_version", "v1")
                self.architecture = self.metadata.get("architecture", "efficientnet_b0")
                input_meta = self.metadata.get("input") or {}
                h = int(input_meta.get("height", settings.IMAGE_SIZE[0]))
                w = int(input_meta.get("width", settings.IMAGE_SIZE[1]))
                self.input_size = (h, w)
        else:
            self.metadata = {}
            self.version = "v1"
            self.architecture = "efficientnet_b0"
            self.input_size = settings.IMAGE_SIZE

        # 4. Recreate torchvision backbone matching metadata architecture
        model = _build_architecture(self.architecture, len(self.classes))

        # 5. Load saved weights state dictionary
        state_dict = torch.load(
            weights_file,
            map_location=self.device,
            weights_only=True,
        )
        model.load_state_dict(state_dict)

        # 7. Move to CPU and set to evaluation mode
        model.to(self.device)
        model.eval()

        self.model = model
        self.is_ready = True


# Global singleton instance loaded once during application startup
food_model = FoodModel()

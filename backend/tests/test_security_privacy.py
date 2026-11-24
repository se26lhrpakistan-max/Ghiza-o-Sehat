import asyncio
import io
from pathlib import Path
from types import SimpleNamespace

import pytest
from fastapi import HTTPException
from fastapi.middleware.cors import CORSMiddleware
from PIL import Image

from app.core.config import settings
from app.main import app
from app.services.prediction_service import (
    MAX_IMAGE_PIXELS,
    open_and_verify_image,
    validate_image_upload,
)


def _encode_image(fmt: str, size: tuple[int, int] = (32, 32)) -> bytes:
    img = Image.new("RGB", size, color="green")
    buf = io.BytesIO()
    img.save(buf, format=fmt)
    return buf.getvalue()


class _FakeUploadFile:
    def __init__(self, content_type: str | None, data: bytes):
        self.content_type = content_type
        self._data = data
        self._offset = 0
        self.read_calls: list[int] = []

    async def read(self, size: int = -1) -> bytes:
        self.read_calls.append(size)
        if self._offset >= len(self._data):
            return b""
        if size is None or size < 0:
            chunk = self._data[self._offset :]
            self._offset = len(self._data)
            return chunk
        chunk = self._data[self._offset : self._offset + size]
        self._offset += len(chunk)
        return chunk


def test_validate_image_upload_rejects_disallowed_mime():
    upload = _FakeUploadFile("image/gif", b"GIF89a")
    with pytest.raises(HTTPException) as exc_info:
        asyncio.run(validate_image_upload(upload))
    assert exc_info.value.status_code == 400
    assert "Unsupported file type" in exc_info.value.detail


def test_validate_image_upload_strips_mime_parameters_and_accepts_valid_jpeg():
    raw = _encode_image("JPEG")
    upload = _FakeUploadFile("image/jpeg; charset=utf-8", raw)
    result = asyncio.run(validate_image_upload(upload))
    assert result == raw


def test_validate_image_upload_rejects_empty_file():
    upload = _FakeUploadFile("image/png", b"")
    with pytest.raises(HTTPException) as exc_info:
        asyncio.run(validate_image_upload(upload))
    assert exc_info.value.status_code == 400
    assert "empty" in exc_info.value.detail.lower()


def test_validate_image_upload_stops_early_and_raises_413_on_oversized(monkeypatch):
    monkeypatch.setattr(settings, "MAX_IMAGE_SIZE_BYTES", 50)
    upload = _FakeUploadFile("image/jpeg", b"A" * 500)
    with pytest.raises(HTTPException) as exc_info:
        asyncio.run(validate_image_upload(upload))
    assert exc_info.value.status_code == 413
    assert len(upload.read_calls) == 1
    assert upload._offset <= 51


@pytest.mark.parametrize("fmt", ["JPEG", "PNG", "WEBP"])
def test_open_and_verify_image_accepts_allowed_formats(fmt: str):
    raw = _encode_image(fmt)
    img = open_and_verify_image(raw)
    assert img.size == (32, 32)


def test_open_and_verify_image_rejects_spoofed_gif_and_bmp():
    for fmt in ("GIF", "BMP"):
        raw = _encode_image(fmt)
        with pytest.raises(HTTPException) as exc_info:
            open_and_verify_image(raw)
        assert exc_info.value.status_code == 400
        assert "Unsupported image format" in exc_info.value.detail


def test_open_and_verify_image_rejects_corrupted_bytes():
    with pytest.raises(HTTPException) as exc_info:
        open_and_verify_image(b"not-an-image")
    assert exc_info.value.status_code == 400


def test_open_and_verify_image_rejects_excessive_dimensions(monkeypatch):
    monkeypatch.setattr(
        "app.services.prediction_service.MAX_IMAGE_PIXELS",
        100,
    )
    raw = _encode_image("PNG", size=(20, 20))
    with pytest.raises(HTTPException) as exc_info:
        open_and_verify_image(raw)
    assert exc_info.value.status_code == 400
    assert "exceeds maximum allowed limit" in exc_info.value.detail


def test_cors_does_not_combine_wildcard_origin_with_credentials():
    cors_entries = [m for m in app.user_middleware if m.cls is CORSMiddleware]
    assert len(cors_entries) == 1
    options = cors_entries[0].kwargs
    if "*" in options.get("allow_origins", []):
        assert options.get("allow_credentials") is False


def test_gitignore_excludes_env_files():
    repo_root = Path(__file__).resolve().parents[2]
    root_gitignore = (repo_root / ".gitignore").read_text(encoding="utf-8")
    backend_gitignore = (repo_root / "backend" / ".gitignore").read_text(encoding="utf-8")
    for text in (root_gitignore, backend_gitignore):
        lines = {line.strip() for line in text.splitlines() if line.strip()}
        assert ".env" in lines
        assert "*.env" in lines

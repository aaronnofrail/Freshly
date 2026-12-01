"""Shared fixtures and synthetic image helpers for Freshly AI tests."""

import base64
from io import BytesIO
from pathlib import Path
import sys
from typing import Iterator

from fastapi.testclient import TestClient
from PIL import Image, ImageDraw, ImageFilter, ImageFont
import pytest

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))

from app.config import get_settings
from app.main import app


@pytest.fixture(autouse=True)
def isolated_env(monkeypatch: pytest.MonkeyPatch) -> Iterator[None]:
    """Provide isolated deterministic env defaults for each test."""
    monkeypatch.setenv("AI_ENV", "test")
    monkeypatch.setenv("AI_INTERNAL_TOKEN", "test-internal-token")
    monkeypatch.setenv("AI_VLM_PROVIDER", "none")
    monkeypatch.delenv("AI_VLM_API_KEY", raising=False)
    monkeypatch.delenv("AI_ALLOWED_IMAGE_ROOT", raising=False)
    monkeypatch.setenv("AI_MAX_IMAGE_BYTES", "10485760")
    monkeypatch.setenv("AI_ENABLE_TESSERACT", "true")
    get_settings.cache_clear()
    yield
    get_settings.cache_clear()


@pytest.fixture()
def client() -> TestClient:
    """FastAPI TestClient bound to the internal AI application."""
    return TestClient(app, raise_server_exceptions=False)


@pytest.fixture()
def auth_headers() -> dict[str, str]:
    """Valid internal service authentication headers."""
    return {"X-Internal-Service-Token": "test-internal-token"}


def make_text_image_bytes(
    lines: list[str],
    *,
    fmt: str = "PNG",
    size: tuple[int, int] = (720, 260),
    blur_radius: float = 0.0,
) -> bytes:
    """Render a synthetic label image with high-contrast text."""
    image = Image.new("RGB", size, "white")
    draw = ImageDraw.Draw(image)
    try:
        font = ImageFont.load_default(size=28)
    except TypeError:  # pragma: no cover - older Pillow fallback
        font = ImageFont.load_default()
    y = 24
    for line in lines:
        draw.text((24, y), line, fill="black", font=font)
        y += 48

    if blur_radius > 0:
        image = image.filter(ImageFilter.GaussianBlur(radius=blur_radius))

    buf = BytesIO()
    image.save(buf, format=fmt)
    return buf.getvalue()


def make_solid_image_bytes(
    *,
    fmt: str = "PNG",
    size: tuple[int, int] = (200, 200),
    color: tuple[int, int, int] = (255, 255, 255),
) -> bytes:
    """Render a blank/uniform-contrast image."""
    image = Image.new("RGB", size, color)
    buf = BytesIO()
    image.save(buf, format=fmt)
    return buf.getvalue()


def encode_b64(raw: bytes) -> str:
    """Encode raw image bytes as plain base64 string."""
    return base64.b64encode(raw).decode("ascii")

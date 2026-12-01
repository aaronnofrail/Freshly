"""Image loading, format validation, and visual quality assessment."""

import base64
import binascii
from dataclasses import dataclass, field
from io import BytesIO
from pathlib import Path

from PIL import Image, ImageFilter, ImageStat, UnidentifiedImageError

from app.config import Settings

ALLOWED_MIME_TYPES: frozenset[str] = frozenset(
    {"image/jpeg", "image/png", "image/webp"}
)

FORMAT_TO_MIME: dict[str, str] = {
    "JPEG": "image/jpeg",
    "PNG": "image/png",
    "WEBP": "image/webp",
}

_LAPLACIAN_KERNEL = ImageFilter.Kernel(
    size=(3, 3),
    kernel=[0, 1, 0, 1, -4, 1, 0, 1, 0],
    scale=1,
    offset=128,
)


@dataclass(slots=True)
class LoadedImage:
    """Validated image plus visual quality diagnostics."""

    raw_bytes: bytes
    rgb_image: Image.Image
    detected_mime: str
    width: int
    height: int
    sharpness_score: float
    contrast_stddev: float
    is_blurry: bool
    warnings: list[str] = field(default_factory=list)
    evidence: list[str] = field(default_factory=list)


class UnsupportedImageError(Exception):
    """Raised when an image payload is empty, corrupted, oversized, or unsupported."""

    def __init__(self, code: str, message: str) -> None:
        super().__init__(message)
        self.code = code
        self.message = message


def normalize_mime_type(mime_type: str | None) -> str | None:
    """Normalize common MIME aliases such as image/jpg."""
    if not mime_type:
        return None
    cleaned = mime_type.split(";")[0].strip().lower()
    if cleaned == "image/jpg":
        return "image/jpeg"
    return cleaned or None


def _decode_base64_payload(
    encoded: str,
    max_bytes: int | None = None,
) -> tuple[bytes, str | None]:
    """Decode raw base64 or a data:image/...;base64,... URI."""
    data = encoded.strip()
    if not data:
        raise UnsupportedImageError("EMPTY_IMAGE", "Provided image_base64 payload is empty.")

    embedded_mime: str | None = None
    if data.startswith("data:"):
        if "," not in data:
            raise UnsupportedImageError("MALFORMED_IMAGE", "Malformed data URI in image_base64.")
        header, data = data.split(",", 1)
        mime_part = header[5:].split(";")[0].strip().lower()
        embedded_mime = normalize_mime_type(mime_part)

    if max_bytes is not None:
        max_b64_len = ((max_bytes + 2) // 3) * 4 + 256
        if len(data) > max_b64_len:
            raise UnsupportedImageError(
                "IMAGE_TOO_LARGE",
                f"Image exceeds maximum allowed size of {max_bytes} bytes.",
            )

    try:
        raw_bytes = base64.b64decode(data, validate=True)
    except (binascii.Error, ValueError) as exc:
        raise UnsupportedImageError(
            "MALFORMED_IMAGE", "Invalid base64 encoding in image payload."
        ) from exc

    return raw_bytes, embedded_mime


def _read_image_path(image_path: str, settings: Settings) -> bytes:
    """Read image bytes from disk with optional root directory confinement."""
    candidate = Path(image_path).expanduser()
    try:
        resolved = candidate.resolve(strict=True)
    except OSError as exc:
        raise UnsupportedImageError(
            "IMAGE_NOT_FOUND", "Referenced image_path does not exist or is unreadable."
        ) from exc

    if not resolved.is_file():
        raise UnsupportedImageError(
            "INVALID_IMAGE_PATH", "Referenced image_path is not a regular file."
        )

    if settings.allowed_image_root:
        allowed_root = Path(settings.allowed_image_root).expanduser().resolve()
        if not resolved.is_relative_to(allowed_root):
            raise UnsupportedImageError(
                "FORBIDDEN_IMAGE_PATH",
                "Referenced image_path is outside the allowed image directory.",
            )

    try:
        size = resolved.stat().st_size
        if size > settings.max_image_bytes:
            raise UnsupportedImageError(
                "IMAGE_TOO_LARGE",
                f"Image exceeds maximum allowed size of {settings.max_image_bytes} bytes.",
            )
        return resolved.read_bytes()
    except UnsupportedImageError:
        raise
    except OSError as exc:
        raise UnsupportedImageError(
            "IMAGE_UNREADABLE", "Unable to read image_path."
        ) from exc


def load_and_inspect_image(
    *,
    settings: Settings,
    image_bytes: bytes | None = None,
    image_base64: str | None = None,
    image_path: str | None = None,
    declared_mime: str | None = None,
) -> LoadedImage | None:
    """Validate and decode an image from bytes, base64, or path.

    Returns None only when no image source was supplied.
    Raises UnsupportedImageError for empty, oversized, malformed, or unsupported inputs.
    """
    normalized_declared = normalize_mime_type(declared_mime)
    if normalized_declared and normalized_declared not in ALLOWED_MIME_TYPES:
        raise UnsupportedImageError(
            "UNSUPPORTED_MIME_TYPE",
            f"Unsupported MIME type '{normalized_declared}'. Allowed: JPEG, PNG, WebP.",
        )

    raw_bytes: bytes | None = None
    embedded_mime: str | None = None

    if image_bytes is not None:
        raw_bytes = image_bytes
    elif image_base64 is not None:
        raw_bytes, embedded_mime = _decode_base64_payload(
            image_base64, max_bytes=settings.max_image_bytes
        )
    elif image_path is not None:
        raw_bytes = _read_image_path(image_path, settings)
    else:
        return None

    if embedded_mime and embedded_mime not in ALLOWED_MIME_TYPES:
        raise UnsupportedImageError(
            "UNSUPPORTED_MIME_TYPE",
            f"Unsupported MIME type '{embedded_mime}'. Allowed: JPEG, PNG, WebP.",
        )

    if not raw_bytes:
        raise UnsupportedImageError("EMPTY_IMAGE", "Image payload is empty (0 bytes).")

    if len(raw_bytes) > settings.max_image_bytes:
        raise UnsupportedImageError(
            "IMAGE_TOO_LARGE",
            f"Image exceeds maximum allowed size of {settings.max_image_bytes} bytes.",
        )

    try:
        with Image.open(BytesIO(raw_bytes)) as opened:
            image_format = (opened.format or "").upper()
            detected_mime = FORMAT_TO_MIME.get(image_format)
            if detected_mime is None:
                raise UnsupportedImageError(
                    "UNSUPPORTED_IMAGE_FORMAT",
                    f"Unsupported image format '{image_format or 'unknown'}'. Allowed: JPEG, PNG, WebP.",
                )
            opened.load()
            rgb_image = opened.convert("RGB")
    except UnsupportedImageError:
        raise
    except Image.DecompressionBombError as exc:
        raise UnsupportedImageError(
            "IMAGE_TOO_LARGE",
            "Image pixel dimensions exceed safe decoding limits.",
        ) from exc
    except (UnidentifiedImageError, OSError, SyntaxError, ValueError) as exc:
        raise UnsupportedImageError(
            "CORRUPTED_IMAGE", "Corrupted or unreadable image bytes."
        ) from exc

    for expected_mime in (normalized_declared, embedded_mime):
        if expected_mime and expected_mime != detected_mime:
            raise UnsupportedImageError(
                "MIME_MISMATCH",
                f"Declared MIME type '{expected_mime}' does not match detected format '{detected_mime}'.",
            )

    width, height = rgb_image.size
    gray = rgb_image.convert("L")
    # Downscale very large images for consistent Laplacian blur scoring.
    sample = gray.copy()
    sample.thumbnail((512, 512))
    contrast_stddev = float(ImageStat.Stat(sample).stddev[0])
    laplacian = sample.filter(_LAPLACIAN_KERNEL)
    # PIL Kernel leaves a 1-pixel unfiltered border that skews variance on uniform/blurred images.
    if laplacian.width >= 3 and laplacian.height >= 3:
        laplacian = laplacian.crop((1, 1, laplacian.width - 1, laplacian.height - 1))
    sharpness_score = float(ImageStat.Stat(laplacian).var[0])

    warnings: list[str] = []
    evidence: list[str] = [
        f"image_format:{detected_mime}",
        f"image_dimensions:{width}x{height}",
        f"sharpness_score:{sharpness_score:.1f}",
    ]

    is_tiny = width < 32 or height < 32
    is_blank = contrast_stddev < 3.0
    is_low_sharpness = sharpness_score < settings.blur_laplacian_threshold
    is_blurry = is_tiny or is_blank or is_low_sharpness

    if is_tiny:
        warnings.append("Image resolution is very low; text and food details may be unreadable.")
    if is_blank:
        warnings.append("Image has near-uniform contrast (blank or obscured frame).")
    elif is_low_sharpness:
        warnings.append("Image appears blurry or out of focus; manual confirmation required.")

    return LoadedImage(
        raw_bytes=raw_bytes,
        rgb_image=rgb_image,
        detected_mime=detected_mime,
        width=width,
        height=height,
        sharpness_score=round(sharpness_score, 2),
        contrast_stddev=round(contrast_stddev, 2),
        is_blurry=is_blurry,
        warnings=warnings,
        evidence=evidence,
    )

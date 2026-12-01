"""Pydantic request, response, and error schemas for the internal AI service."""

from datetime import date
from enum import StrEnum
from typing import Any, Literal
from uuid import UUID

from pydantic import BaseModel, ConfigDict, Field, field_validator, model_validator


class ScanMode(StrEnum):
    """Supported scan input contexts."""

    RECEIPT = "RECEIPT"
    PACKAGE = "PACKAGE"
    FRIDGE_ITEM = "FRIDGE_ITEM"
    UNKNOWN = "UNKNOWN"


class PackageDateType(StrEnum):
    """Printed package date types aligned with EXPIRY_INTELLIGENCE.md & OpenAPI."""

    EXPIRATION = "EXPIRATION"
    BEST_BEFORE = "BEST_BEFORE"
    USE_BY = "USE_BY"
    PRODUCTION = "PRODUCTION"
    PACKED_ON = "PACKED_ON"
    UNKNOWN = "UNKNOWN"


class StorageType(StrEnum):
    """Storage types aligned with StorageCondition in OpenAPI."""

    REFRIGERATED = "REFRIGERATED"
    FROZEN = "FROZEN"
    ROOM_TEMPERATURE = "ROOM_TEMPERATURE"
    PANTRY = "PANTRY"
    OTHER = "OTHER"
    UNKNOWN = "UNKNOWN"


class AnalysisStatus(StrEnum):
    """High-level extraction outcome returned to the Go worker."""

    COMPLETED = "COMPLETED"
    LOW_CONFIDENCE = "LOW_CONFIDENCE"
    UNSUPPORTED_INPUT = "UNSUPPORTED_INPUT"


ALLOWED_CATEGORY_SLUGS: frozenset[str] = frozenset(
    {
        "dairy",
        "meat",
        "seafood",
        "vegetables",
        "fruits",
        "grains",
        "bakery",
        "beverages",
        "frozen-food",
        "packaged-food",
        "condiments",
        "other",
    }
)

ALLOWED_UNIT_CODES: frozenset[str] = frozenset(
    {"g", "kg", "ml", "L", "piece", "pack", "bottle", "box"}
)


class AnalyzeScanRequest(BaseModel):
    """JSON payload accepted by POST /internal/v1/scans/analyze."""

    model_config = ConfigDict(extra="forbid")

    scan_session_id: UUID
    household_id: UUID
    scan_mode: ScanMode = ScanMode.UNKNOWN
    image_base64: str | None = None
    image_path: str | None = None
    mime_type: str | None = None
    hint_text: str | None = Field(default=None, max_length=4000)

    @field_validator("mime_type")
    @classmethod
    def normalize_mime_type(cls, value: str | None) -> str | None:
        if value is None:
            return None
        stripped = value.strip().lower()
        return stripped or None

    @model_validator(mode="after")
    def validate_single_image_source(self) -> "AnalyzeScanRequest":
        if self.image_base64 is not None and self.image_path is not None:
            raise ValueError("Provide either image_base64 or image_path, not both.")
        return self


class ScanCandidateResult(BaseModel):
    """Non-authoritative candidate food item extracted for user confirmation."""

    raw_label: str
    suggested_name: str
    suggested_category_slug: str = "other"
    suggested_quantity: float | None = Field(default=None, gt=0)
    suggested_unit_code: str | None = None
    suggested_storage_type: StorageType = StorageType.UNKNOWN
    detected_date_text: str | None = None
    detected_package_date_type: PackageDateType = PackageDateType.UNKNOWN
    detected_package_date: date | None = None
    confidence: float = Field(ge=0.0, le=1.0)
    evidence: list[str] = Field(default_factory=list)
    warnings: list[str] = Field(default_factory=list)
    uncertain_fields: list[str] = Field(default_factory=list)
    needs_confirmation: Literal[True] = True

    @field_validator("suggested_category_slug")
    @classmethod
    def validate_category_slug(cls, value: str) -> str:
        normalized = value.strip().lower()
        return normalized if normalized in ALLOWED_CATEGORY_SLUGS else "other"

    @field_validator("suggested_unit_code")
    @classmethod
    def validate_unit_code(cls, value: str | None) -> str | None:
        if value is None:
            return None
        stripped = value.strip()
        if stripped in ALLOWED_UNIT_CODES:
            return stripped
        lower_map = {code.lower(): code for code in ALLOWED_UNIT_CODES}
        return lower_map.get(stripped.lower())


class AnalyzeScanResponse(BaseModel):
    """Structured non-authoritative scan analysis response."""

    scan_session_id: UUID
    household_id: UUID
    scan_mode: ScanMode
    analysis_status: AnalysisStatus
    overall_confidence: float = Field(ge=0.0, le=1.0)
    candidates: list[ScanCandidateResult] = Field(default_factory=list)
    warnings: list[str] = Field(default_factory=list)
    extracted_text: str | None = None
    provider: str
    disclaimer: str = (
        "AI output is unconfirmed candidate data only; it is not a food safety "
        "guarantee or an authoritative expiry evaluation."
    )


class HealthResponse(BaseModel):
    """Health and readiness status for the internal AI service."""

    status: Literal["ok"] = "ok"
    service: str
    version: str
    environment: str
    ocr_available: bool
    vlm_configured: bool


class ErrorBody(BaseModel):
    """Standard Freshly error body."""

    code: str
    message: str
    details: list[dict[str, Any]] = Field(default_factory=list)


class ErrorResponse(BaseModel):
    """Standard Freshly error envelope matching API_CONTRACT.md."""

    error: ErrorBody

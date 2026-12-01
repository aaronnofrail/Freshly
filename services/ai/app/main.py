"""Internal FastAPI application for Freshly AI candidate extraction."""

from datetime import datetime, timezone
import json
import logging
import time
from typing import Any
from uuid import UUID, uuid4

from fastapi import Depends, FastAPI, File, Form, Request, UploadFile, status
from fastapi.exceptions import RequestValidationError
from fastapi.responses import JSONResponse
from starlette.exceptions import HTTPException as StarletteHTTPException

from app.auth import verify_internal_token
from app.config import Settings, get_settings
from app.schemas import (
    AnalyzeScanRequest,
    AnalyzeScanResponse,
    ErrorBody,
    ErrorResponse,
    HealthResponse,
    ScanMode,
)
from app.services.analyzer import ScanAnalyzer
from app.services.ocr_extractor import is_tesseract_available

logger = logging.getLogger("freshly.ai")
if not logger.handlers:
    handler = logging.StreamHandler()
    handler.setFormatter(logging.Formatter("%(message)s"))
    logger.addHandler(handler)
    logger.setLevel(logging.INFO)
    logger.propagate = False

_HTTP_STATUS_TO_CODE: dict[int, str] = {
    status.HTTP_400_BAD_REQUEST: "BAD_REQUEST",
    status.HTTP_401_UNAUTHORIZED: "UNAUTHORIZED",
    status.HTTP_403_FORBIDDEN: "FORBIDDEN",
    status.HTTP_404_NOT_FOUND: "NOT_FOUND",
    status.HTTP_405_METHOD_NOT_ALLOWED: "METHOD_NOT_ALLOWED",
    status.HTTP_415_UNSUPPORTED_MEDIA_TYPE: "UNSUPPORTED_MEDIA_TYPE",
    status.HTTP_422_UNPROCESSABLE_ENTITY: "VALIDATION_ERROR",
    status.HTTP_503_SERVICE_UNAVAILABLE: "SERVICE_UNAVAILABLE",
}


def get_analyzer(settings: Settings = Depends(get_settings)) -> ScanAnalyzer:
    """Provide a stateless ScanAnalyzer bound to current runtime settings."""
    return ScanAnalyzer(settings)


def _log_event(
    *,
    settings: Settings,
    request_id: str,
    operation: str,
    status_label: str,
    duration_ms: float,
    error_code: str | None = None,
) -> None:
    """Emit structured JSON logs without secrets, tokens, or raw image payloads."""
    record = {
        "timestamp": datetime.now(timezone.utc).isoformat(),
        "service": settings.app_name,
        "environment": settings.env,
        "request_id": request_id,
        "operation": operation,
        "status": status_label,
        "duration_ms": round(duration_ms, 2),
        "error_code": error_code,
    }
    logger.info(json.dumps(record))


def _sanitize_validation_errors(errors: list[Any]) -> list[dict[str, Any]]:
    """Convert FastAPI validation errors into JSON-safe detail dicts."""
    sanitized: list[dict[str, Any]] = []
    for err in errors:
        if not isinstance(err, dict):
            continue
        loc = [str(part) for part in err.get("loc", ())]
        sanitized.append(
            {
                "field": ".".join(loc),
                "message": str(err.get("msg", "Invalid value.")),
                "type": str(err.get("type", "validation_error")),
            }
        )
    return sanitized


def _error_response(
    status_code: int,
    *,
    code: str,
    message: str,
    details: list[dict[str, Any]] | None = None,
    request_id: str | None = None,
) -> JSONResponse:
    body = ErrorResponse(
        error=ErrorBody(
            code=code,
            message=message,
            details=details or [],
        )
    )
    headers = {"X-Request-ID": request_id} if request_id else None
    return JSONResponse(
        status_code=status_code,
        content=body.model_dump(mode="json"),
        headers=headers,
    )


async def _read_bounded_upload(upload: UploadFile, max_bytes: int) -> bytes:
    """Read upload stream up to max_bytes + 1 to detect oversized payloads safely."""
    limit = max_bytes + 1
    chunks: list[bytes] = []
    total = 0
    while total < limit:
        chunk = await upload.read(min(65536, limit - total))
        if not chunk:
            break
        chunks.append(chunk)
        total += len(chunk)
    return b"".join(chunks)


def create_app() -> FastAPI:
    """Create and configure the internal FastAPI AI service."""
    boot_settings = get_settings()
    is_dev = boot_settings.env.strip().lower() in {"development", "dev", "test"}

    application = FastAPI(
        title="Freshly Internal AI Service",
        version=boot_settings.app_version,
        description=(
            "Internal non-authoritative AI extraction service for Freshly. "
            "Returns uncertain candidate food/date suggestions only; Go backend "
            "and deterministic Expiry Intelligence remain authoritative."
        ),
        docs_url="/docs" if is_dev else None,
        redoc_url=None,
        openapi_url="/openapi.json" if is_dev else None,
    )

    @application.middleware("http")
    async def request_logging_middleware(request: Request, call_next: Any) -> Any:
        request_id = request.headers.get("X-Request-ID") or str(uuid4())
        request.state.request_id = request_id
        started = time.perf_counter()
        settings = get_settings()
        operation = f"{request.method} {request.url.path}"
        try:
            response = await call_next(request)
        except Exception as exc:
            duration_ms = (time.perf_counter() - started) * 1000.0
            _log_event(
                settings=settings,
                request_id=request_id,
                operation=operation,
                status_label="500",
                duration_ms=duration_ms,
                error_code=type(exc).__name__,
            )
            raise
        duration_ms = (time.perf_counter() - started) * 1000.0
        response.headers["X-Request-ID"] = request_id
        _log_event(
            settings=settings,
            request_id=request_id,
            operation=operation,
            status_label=str(response.status_code),
            duration_ms=duration_ms,
            error_code=None if response.status_code < 400 else f"HTTP_{response.status_code}",
        )
        return response

    @application.exception_handler(StarletteHTTPException)
    async def http_exception_handler(
        request: Request,
        exc: StarletteHTTPException,
    ) -> JSONResponse:
        request_id = getattr(request.state, "request_id", None)
        if isinstance(exc.detail, dict) and "code" in exc.detail and "message" in exc.detail:
            return _error_response(
                exc.status_code,
                code=str(exc.detail["code"]),
                message=str(exc.detail["message"]),
                details=list(exc.detail.get("details", [])),
                request_id=request_id,
            )
        code = _HTTP_STATUS_TO_CODE.get(exc.status_code, "HTTP_ERROR")
        message = str(exc.detail) if exc.detail else "Request failed."
        return _error_response(
            exc.status_code,
            code=code,
            message=message,
            request_id=request_id,
        )

    @application.exception_handler(RequestValidationError)
    async def validation_exception_handler(
        request: Request,
        exc: RequestValidationError,
    ) -> JSONResponse:
        request_id = getattr(request.state, "request_id", None)
        return _error_response(
            status.HTTP_422_UNPROCESSABLE_ENTITY,
            code="VALIDATION_ERROR",
            message="The request contains invalid data.",
            details=_sanitize_validation_errors(list(exc.errors())),
            request_id=request_id,
        )

    @application.exception_handler(Exception)
    async def unhandled_exception_handler(
        request: Request,
        _exc: Exception,
    ) -> JSONResponse:
        request_id = getattr(request.state, "request_id", None)
        return _error_response(
            status.HTTP_500_INTERNAL_SERVER_ERROR,
            code="INTERNAL_ERROR",
            message="An unexpected internal error occurred.",
            request_id=request_id,
        )

    @application.get("/health", response_model=HealthResponse, tags=["Health"])
    async def health(settings: Settings = Depends(get_settings)) -> HealthResponse:
        """Readiness/health probe for internal service supervision."""
        return HealthResponse(
            status="ok",
            service=settings.app_name,
            version=settings.app_version,
            environment=settings.env,
            ocr_available=settings.enable_tesseract and is_tesseract_available(),
            vlm_configured=settings.vlm_enabled,
        )

    @application.post(
        "/internal/v1/scans/analyze",
        response_model=AnalyzeScanResponse,
        dependencies=[Depends(verify_internal_token)],
        tags=["Internal Scans"],
    )
    async def analyze_scan(
        payload: AnalyzeScanRequest,
        analyzer: ScanAnalyzer = Depends(get_analyzer),
    ) -> AnalyzeScanResponse:
        """Analyze scan image/hint JSON payload and return non-authoritative candidates."""
        return await analyzer.analyze(
            scan_session_id=payload.scan_session_id,
            household_id=payload.household_id,
            scan_mode=payload.scan_mode,
            image_base64=payload.image_base64,
            image_path=payload.image_path,
            mime_type=payload.mime_type,
            hint_text=payload.hint_text,
        )

    @application.post(
        "/internal/v1/scans/analyze/upload",
        response_model=AnalyzeScanResponse,
        dependencies=[Depends(verify_internal_token)],
        tags=["Internal Scans"],
    )
    async def analyze_scan_upload(
        scan_session_id: UUID = Form(...),
        household_id: UUID = Form(...),
        scan_mode: ScanMode = Form(ScanMode.UNKNOWN),
        hint_text: str | None = Form(default=None, max_length=4000),
        file: UploadFile | None = File(default=None),
        settings: Settings = Depends(get_settings),
        analyzer: ScanAnalyzer = Depends(get_analyzer),
    ) -> AnalyzeScanResponse:
        """Analyze multipart-uploaded scan image and return non-authoritative candidates."""
        image_bytes: bytes | None = None
        mime_type: str | None = None
        if file is not None:
            try:
                image_bytes = await _read_bounded_upload(file, settings.max_image_bytes)
                mime_type = file.content_type
            finally:
                await file.close()

        return await analyzer.analyze(
            scan_session_id=scan_session_id,
            household_id=household_id,
            scan_mode=scan_mode,
            image_bytes=image_bytes,
            mime_type=mime_type,
            hint_text=hint_text,
        )

    return application


app = create_app()

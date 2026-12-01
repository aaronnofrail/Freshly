"""Orchestrates scan validation, local OCR/heuristics, and optional VLM fallback."""

from uuid import UUID

from app.config import Settings
from app.schemas import (
    AnalysisStatus,
    AnalyzeScanResponse,
    ScanMode,
)
from app.services.image_loader import UnsupportedImageError, load_and_inspect_image
from app.services.ocr_extractor import extract_local_candidates, run_ocr
from app.services.vlm_client import ExternalVLMError, OpenAICompatibleVLMClient


class ScanAnalyzer:
    """Stateless analyzer enforcing Freshly non-authoritative AI boundaries."""

    def __init__(
        self,
        settings: Settings,
        vlm_client: OpenAICompatibleVLMClient | None = None,
    ) -> None:
        self._settings = settings
        self._vlm_client = vlm_client or (
            OpenAICompatibleVLMClient(settings) if settings.vlm_enabled else None
        )

    async def analyze(
        self,
        *,
        scan_session_id: UUID,
        household_id: UUID,
        scan_mode: ScanMode,
        image_bytes: bytes | None = None,
        image_base64: str | None = None,
        image_path: str | None = None,
        mime_type: str | None = None,
        hint_text: str | None = None,
    ) -> AnalyzeScanResponse:
        """Analyze scan inputs and return non-authoritative candidate suggestions."""
        has_image_input = (
            image_bytes is not None
            or image_base64 is not None
            or image_path is not None
        )
        has_hint = bool(hint_text and hint_text.strip())

        if not has_image_input and not has_hint:
            return AnalyzeScanResponse(
                scan_session_id=scan_session_id,
                household_id=household_id,
                scan_mode=scan_mode,
                analysis_status=AnalysisStatus.UNSUPPORTED_INPUT,
                overall_confidence=0.0,
                candidates=[],
                warnings=["No image or hint_text was provided for analysis."],
                extracted_text=None,
                provider="local-validator",
            )

        try:
            loaded_image = load_and_inspect_image(
                settings=self._settings,
                image_bytes=image_bytes,
                image_base64=image_base64,
                image_path=image_path,
                declared_mime=mime_type,
            )
        except UnsupportedImageError as exc:
            return AnalyzeScanResponse(
                scan_session_id=scan_session_id,
                household_id=household_id,
                scan_mode=scan_mode,
                analysis_status=AnalysisStatus.UNSUPPORTED_INPUT,
                overall_confidence=0.0,
                candidates=[],
                warnings=[f"{exc.code}: {exc.message}"],
                extracted_text=None,
                provider="local-validator",
            )

        ocr_text = ""
        image_evidence: list[str] = []
        image_warnings: list[str] = []
        is_blurry = False

        if loaded_image is not None:
            image_evidence.extend(loaded_image.evidence)
            image_warnings.extend(loaded_image.warnings)
            is_blurry = loaded_image.is_blurry
            if not loaded_image.is_blurry or loaded_image.contrast_stddev >= 3.0:
                ocr_text, ocr_evidence = run_ocr(
                    loaded_image.rgb_image,
                    enable_tesseract=self._settings.enable_tesseract,
                )
                image_evidence.extend(ocr_evidence)

        local_candidates, local_status, local_confidence, local_warnings, extracted_text = (
            extract_local_candidates(
                scan_mode=scan_mode,
                ocr_text=ocr_text,
                hint_text=hint_text,
                image_evidence=image_evidence,
                image_warnings=image_warnings,
                is_blurry=is_blurry,
            )
        )

        if self._vlm_client is not None and self._settings.vlm_enabled:
            try:
                vlm_candidates, vlm_warnings = await self._vlm_client.extract_candidates(
                    scan_mode=scan_mode,
                    image_bytes=loaded_image.raw_bytes if loaded_image else None,
                    mime_type=loaded_image.detected_mime if loaded_image else None,
                    hint_text=hint_text,
                )
                if vlm_candidates:
                    if is_blurry:
                        for candidate in vlm_candidates:
                            candidate.confidence = round(min(candidate.confidence, 0.35), 2)
                            for warn in image_warnings:
                                if warn not in candidate.warnings:
                                    candidate.warnings.append(warn)
                    overall = round(
                        sum(c.confidence for c in vlm_candidates) / len(vlm_candidates),
                        2,
                    )
                    status = (
                        AnalysisStatus.LOW_CONFIDENCE
                        if is_blurry or overall < 0.50
                        else AnalysisStatus.COMPLETED
                    )
                    return AnalyzeScanResponse(
                        scan_session_id=scan_session_id,
                        household_id=household_id,
                        scan_mode=scan_mode,
                        analysis_status=status,
                        overall_confidence=overall,
                        candidates=vlm_candidates,
                        warnings=list(dict.fromkeys(image_warnings + vlm_warnings)),
                        extracted_text=extracted_text,
                        provider=f"vlm:{self._settings.vlm_provider}",
                    )
                local_warnings.append(
                    "External VLM returned no candidates; used local fallback extraction."
                )
            except ExternalVLMError as exc:
                local_warnings.append(
                    f"External VLM fallback ({exc.code}): {exc.message} Using deterministic local extraction."
                )
                if local_status == AnalysisStatus.COMPLETED and not extracted_text:
                    local_status = AnalysisStatus.LOW_CONFIDENCE

        return AnalyzeScanResponse(
            scan_session_id=scan_session_id,
            household_id=household_id,
            scan_mode=scan_mode,
            analysis_status=local_status,
            overall_confidence=local_confidence,
            candidates=local_candidates,
            warnings=list(dict.fromkeys(local_warnings)),
            extracted_text=extracted_text,
            provider="local-ocr-heuristic",
        )

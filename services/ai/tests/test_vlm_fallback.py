"""Tests for optional external VLM adapter and failure fallback behavior."""

import asyncio
import json
from uuid import uuid4

from fastapi.testclient import TestClient
import httpx
import pytest

from app.config import Settings
from app.main import app, get_analyzer
from app.schemas import AnalysisStatus, ScanMode
from app.services.analyzer import ScanAnalyzer
from app.services.vlm_client import ExternalVLMError, OpenAICompatibleVLMClient
from tests.conftest import encode_b64, make_text_image_bytes


def _vlm_settings() -> Settings:
    return Settings(
        internal_token="test-internal-token",
        vlm_provider="openai-compatible",
        vlm_api_key="sk-secret-do-not-leak",
        vlm_base_url="https://mock-vlm.local/v1",
        vlm_model="test-vision-model",
    )


def test_vlm_client_parses_structured_candidates_and_handles_null_warnings() -> None:
    async def handler(_request: httpx.Request) -> httpx.Response:
        content = json.dumps(
            {
                "candidates": [
                    {
                        "raw_label": "Organic Almond Milk 1L",
                        "suggested_name": "Almond Milk",
                        "suggested_category_slug": "unknown-slug",
                        "suggested_quantity": 1,
                        "suggested_unit_code": "L",
                        "suggested_storage_type": "REFRIGERATED",
                        "detected_date_text": "BB 2026-12-28",
                        "detected_package_date_type": "BEST_BEFORE",
                        "detected_package_date": "2026-12-28",
                        "confidence": 0.88,
                        "evidence": ["vlm_ocr:BB 2026-12-28"],
                        "warnings": [],
                        "uncertain_fields": [],
                        "needs_confirmation": False,
                    }
                ],
                "warnings": None,
            }
        )
        return httpx.Response(
            200,
            json={"choices": [{"message": {"content": f"```json\n{content}\n```"}}]},
        )

    transport = httpx.MockTransport(handler)
    settings = _vlm_settings()

    async def run() -> None:
        async with httpx.AsyncClient(transport=transport) as http_client:
            client = OpenAICompatibleVLMClient(settings, http_client=http_client)
            candidates, warnings = await client.extract_candidates(
                scan_mode=ScanMode.PACKAGE,
                image_bytes=make_text_image_bytes(["Almond Milk"]),
                mime_type="image/png",
                hint_text=None,
            )
            assert len(candidates) == 1
            assert candidates[0].suggested_category_slug == "other"
            assert candidates[0].needs_confirmation is True
            assert warnings == []

    asyncio.run(run())


@pytest.mark.parametrize(
    ("mode", "expected_error_code"),
    [
        ("timeout", "VLM_TIMEOUT"),
        ("network", "VLM_NETWORK_ERROR"),
        ("http_502", "VLM_HTTP_ERROR"),
        ("bad_json", "VLM_MALFORMED_RESPONSE"),
        ("missing_candidates", "VLM_INVALID_SCHEMA"),
        ("invalid_candidate", "VLM_INVALID_CANDIDATE"),
    ],
)
def test_vlm_failures_raise_sanitized_error_and_analyzer_falls_back_to_local(
    mode: str,
    expected_error_code: str,
) -> None:
    def make_transport() -> httpx.MockTransport:
        async def handler(request: httpx.Request) -> httpx.Response:
            if mode == "timeout":
                raise httpx.ReadTimeout("timed out", request=request)
            if mode == "network":
                raise httpx.ConnectError("connection refused", request=request)
            if mode == "http_502":
                return httpx.Response(502, json={"error": "bad gateway"})
            if mode == "bad_json":
                return httpx.Response(
                    200, json={"choices": [{"message": {"content": "not json"}}]}
                )
            if mode == "missing_candidates":
                return httpx.Response(
                    200, json={"choices": [{"message": {"content": "{}"}}]}
                )
            return httpx.Response(
                200,
                json={
                    "choices": [
                        {
                            "message": {
                                "content": json.dumps(
                                    {"candidates": [{"confidence": 5.0}]}
                                )
                            }
                        }
                    ]
                },
            )

        return httpx.MockTransport(handler)

    settings = _vlm_settings()

    async def run() -> None:
        async with httpx.AsyncClient(transport=make_transport()) as http_client:
            vlm_client = OpenAICompatibleVLMClient(settings, http_client=http_client)
            with pytest.raises(ExternalVLMError) as exc_info:
                await vlm_client.extract_candidates(
                    scan_mode=ScanMode.PACKAGE,
                    image_bytes=make_text_image_bytes(["Fresh Milk 1L"]),
                    mime_type="image/png",
                    hint_text="Fresh Milk 1L EXP 2026-12-25",
                )
            assert exc_info.value.code == expected_error_code
            assert "sk-secret" not in exc_info.value.message

            analyzer = ScanAnalyzer(settings=settings, vlm_client=vlm_client)
            response = await analyzer.analyze(
                scan_session_id=uuid4(),
                household_id=uuid4(),
                scan_mode=ScanMode.PACKAGE,
                image_bytes=make_text_image_bytes(["Fresh Milk 1L"]),
                mime_type="image/png",
                hint_text="Fresh Milk 1L\nEXP 2026-12-25",
            )
            assert response.provider == "local-ocr-heuristic"
            assert response.analysis_status == AnalysisStatus.COMPLETED
            assert response.candidates[0].suggested_name == "Fresh Milk"
            assert any(expected_error_code in w for w in response.warnings)
            assert "sk-secret" not in response.model_dump_json()

    asyncio.run(run())


def test_blurry_image_caps_vlm_confidence_via_api_endpoint(
    client: TestClient,
    auth_headers: dict[str, str],
) -> None:
    async def handler(_request: httpx.Request) -> httpx.Response:
        return httpx.Response(
            200,
            json={
                "choices": [
                    {
                        "message": {
                            "content": json.dumps(
                                {
                                    "candidates": [
                                        {
                                            "raw_label": "Fresh Milk",
                                            "suggested_name": "Fresh Milk",
                                            "suggested_category_slug": "dairy",
                                            "confidence": 0.95,
                                            "evidence": ["vlm_visual"],
                                            "warnings": [],
                                            "uncertain_fields": [],
                                        }
                                    ],
                                    "warnings": [],
                                }
                            )
                        }
                    }
                ]
            },
        )

    settings = _vlm_settings()
    http_client = httpx.AsyncClient(transport=httpx.MockTransport(handler))
    vlm_client = OpenAICompatibleVLMClient(settings, http_client=http_client)
    app.dependency_overrides[get_analyzer] = lambda: ScanAnalyzer(settings, vlm_client=vlm_client)
    try:
        blurry_png = make_text_image_bytes(["Fresh Milk"], blur_radius=4.0)
        resp = client.post(
            "/internal/v1/scans/analyze",
            json={
                "scan_session_id": str(uuid4()),
                "household_id": str(uuid4()),
                "scan_mode": "PACKAGE",
                "image_base64": encode_b64(blurry_png),
                "mime_type": "image/png",
            },
            headers=auth_headers,
        )
        assert resp.status_code == 200
        body = resp.json()
        assert body["provider"] == "vlm:openai-compatible"
        assert body["analysis_status"] == "LOW_CONFIDENCE"
        assert body["overall_confidence"] <= 0.35
        assert body["candidates"][0]["needs_confirmation"] is True
    finally:
        app.dependency_overrides.clear()
        asyncio.run(http_client.aclose())

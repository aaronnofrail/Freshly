"""API endpoint, authentication, validation, and boundary tests."""

from pathlib import Path
from uuid import uuid4

from fastapi.testclient import TestClient
import pytest

from app.config import get_settings
from tests.conftest import encode_b64, make_solid_image_bytes, make_text_image_bytes


def test_health_endpoint_reports_ready_without_vlm_key(client: TestClient) -> None:
    response = client.get("/health")
    assert response.status_code == 200
    body = response.json()
    assert body["status"] == "ok"
    assert body["service"] == "freshly-ai"
    assert body["environment"] == "test"
    assert isinstance(body["ocr_available"], bool)
    assert body["vlm_configured"] is False
    assert "X-Request-ID" in response.headers


def test_auth_rejects_missing_or_invalid_token_and_unconfigured_secret(
    client: TestClient,
    monkeypatch: pytest.MonkeyPatch,
) -> None:
    payload = {
        "scan_session_id": str(uuid4()),
        "household_id": str(uuid4()),
        "scan_mode": "PACKAGE",
        "hint_text": "Fresh Milk 1L EXP 2026-12-25",
    }

    missing = client.post("/internal/v1/scans/analyze", json=payload)
    assert missing.status_code == 401
    assert missing.json()["error"]["code"] == "UNAUTHORIZED"

    invalid = client.post(
        "/internal/v1/scans/analyze",
        json=payload,
        headers={"X-Internal-Service-Token": "wrong-token"},
    )
    assert invalid.status_code == 403
    assert invalid.json()["error"]["code"] == "FORBIDDEN"

    upload_missing = client.post(
        "/internal/v1/scans/analyze/upload",
        data={
            "scan_session_id": str(uuid4()),
            "household_id": str(uuid4()),
            "hint_text": "Apple",
        },
    )
    assert upload_missing.status_code == 401
    assert upload_missing.json()["error"]["code"] == "UNAUTHORIZED"

    monkeypatch.setenv("AI_INTERNAL_TOKEN", "")
    get_settings.cache_clear()
    unconfigured = client.post(
        "/internal/v1/scans/analyze",
        json=payload,
        headers={"X-Internal-Service-Token": "any-token"},
    )
    assert unconfigured.status_code == 503
    assert unconfigured.json()["error"]["code"] == "INTERNAL_AUTH_UNCONFIGURED"


def test_malformed_payloads_return_422_error_envelope(
    client: TestClient,
    auth_headers: dict[str, str],
) -> None:
    # Missing required UUID fields
    resp_missing = client.post(
        "/internal/v1/scans/analyze",
        json={"scan_mode": "PACKAGE"},
        headers=auth_headers,
    )
    assert resp_missing.status_code == 422
    assert resp_missing.json()["error"]["code"] == "VALIDATION_ERROR"

    # Extra unknown field rejected by ConfigDict(extra="forbid")
    resp_extra = client.post(
        "/internal/v1/scans/analyze",
        json={
            "scan_session_id": str(uuid4()),
            "household_id": str(uuid4()),
            "unexpected_field": "nope",
        },
        headers=auth_headers,
    )
    assert resp_extra.status_code == 422
    assert resp_extra.json()["error"]["code"] == "VALIDATION_ERROR"

    # Supplying both image_base64 and image_path rejected
    raw = make_solid_image_bytes()
    resp_both = client.post(
        "/internal/v1/scans/analyze",
        json={
            "scan_session_id": str(uuid4()),
            "household_id": str(uuid4()),
            "image_base64": encode_b64(raw),
            "image_path": "/tmp/example.png",
        },
        headers=auth_headers,
    )
    assert resp_both.status_code == 422
    assert resp_both.json()["error"]["code"] == "VALIDATION_ERROR"

    # Invalid JSON syntax
    resp_bad_json = client.post(
        "/internal/v1/scans/analyze",
        content=b"{not-json",
        headers={**auth_headers, "Content-Type": "application/json"},
    )
    assert resp_bad_json.status_code == 422
    assert resp_bad_json.json()["error"]["code"] == "VALIDATION_ERROR"


def test_analyze_valid_package_image_and_non_authoritative_boundaries(
    client: TestClient,
    auth_headers: dict[str, str],
) -> None:
    img_bytes = make_text_image_bytes(
        ["Fresh Milk 1L", "EXP 2026-12-25", "Keep refrigerated"]
    )
    response = client.post(
        "/internal/v1/scans/analyze",
        json={
            "scan_session_id": str(uuid4()),
            "household_id": str(uuid4()),
            "scan_mode": "PACKAGE",
            "image_base64": encode_b64(img_bytes),
            "mime_type": "image/png",
            "hint_text": "Fresh Milk 1L\nEXP 2026-12-25\nKeep refrigerated",
        },
        headers={**auth_headers, "X-Request-ID": "req-123"},
    )
    assert response.status_code == 200
    assert response.headers["X-Request-ID"] == "req-123"
    body = response.json()

    assert body["analysis_status"] == "COMPLETED"
    assert body["provider"] == "local-ocr-heuristic"
    assert "not a food safety guarantee" in body["disclaimer"].lower()
    assert len(body["candidates"]) == 1

    cand = body["candidates"][0]
    assert cand["suggested_name"] == "Fresh Milk"
    assert cand["suggested_category_slug"] == "dairy"
    assert cand["suggested_quantity"] == 1.0
    assert cand["suggested_unit_code"] == "L"
    assert cand["suggested_storage_type"] == "REFRIGERATED"
    assert cand["detected_package_date_type"] == "EXPIRATION"
    assert cand["detected_package_date"] == "2026-12-25"
    assert cand["needs_confirmation"] is True
    assert 0.0 < cand["confidence"] <= 0.95
    assert any(ev.startswith("image_format:") for ev in cand["evidence"])

    # Strict non-authoritative boundary: AI never emits expiry priorities or inventory confirmations.
    serialized = response.text.upper()
    for forbidden in ("URGENT_ATTENTION", "CONSUME_SOON", "CONFIRMED_INVENTORY"):
        assert forbidden not in serialized
    assert "priority" not in cand
    assert "food_safe" not in cand


def test_analyze_multipart_upload_endpoint(
    client: TestClient,
    auth_headers: dict[str, str],
) -> None:
    img_bytes = make_text_image_bytes(["Whole Wheat Bread", "BEST BEFORE 2026-12-20"])
    response = client.post(
        "/internal/v1/scans/analyze/upload",
        data={
            "scan_session_id": str(uuid4()),
            "household_id": str(uuid4()),
            "scan_mode": "PACKAGE",
            "hint_text": "Whole Wheat Bread 1 pack\nBEST BEFORE 2026-12-20",
        },
        files={"file": ("bread.png", img_bytes, "image/png")},
        headers=auth_headers,
    )
    assert response.status_code == 200
    body = response.json()
    assert body["analysis_status"] == "COMPLETED"
    cand = body["candidates"][0]
    assert cand["suggested_category_slug"] == "bakery"
    assert cand["detected_package_date_type"] == "BEST_BEFORE"
    assert cand["detected_package_date"] == "2026-12-20"
    assert cand["needs_confirmation"] is True


def test_image_path_confinement_allows_root_and_blocks_traversal(
    client: TestClient,
    auth_headers: dict[str, str],
    tmp_path: Path,
    monkeypatch: pytest.MonkeyPatch,
) -> None:
    allowed_dir = tmp_path / "allowed"
    outside_dir = tmp_path / "outside"
    allowed_dir.mkdir()
    outside_dir.mkdir()

    allowed_file = allowed_dir / "milk.png"
    outside_file = outside_dir / "secret.png"
    png_bytes = make_text_image_bytes(["Fresh Milk 1L", "EXP 2026-12-25"])
    allowed_file.write_bytes(png_bytes)
    outside_file.write_bytes(png_bytes)

    monkeypatch.setenv("AI_ALLOWED_IMAGE_ROOT", str(allowed_dir))
    get_settings.cache_clear()

    ok_resp = client.post(
        "/internal/v1/scans/analyze",
        json={
            "scan_session_id": str(uuid4()),
            "household_id": str(uuid4()),
            "image_path": str(allowed_file),
            "hint_text": "Fresh Milk 1L",
        },
        headers=auth_headers,
    )
    assert ok_resp.status_code == 200
    assert ok_resp.json()["analysis_status"] in {"COMPLETED", "LOW_CONFIDENCE"}

    blocked_resp = client.post(
        "/internal/v1/scans/analyze",
        json={
            "scan_session_id": str(uuid4()),
            "household_id": str(uuid4()),
            "image_path": str(outside_file),
        },
        headers=auth_headers,
    )
    assert blocked_resp.status_code == 200
    blocked_body = blocked_resp.json()
    assert blocked_body["analysis_status"] == "UNSUPPORTED_INPUT"
    assert blocked_body["candidates"] == []
    assert any("FORBIDDEN_IMAGE_PATH" in w for w in blocked_body["warnings"])

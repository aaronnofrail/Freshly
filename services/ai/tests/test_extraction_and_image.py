"""Tests for image validation, blur/blank handling, OCR fallback, and date ambiguity."""

import asyncio
from io import BytesIO
from uuid import uuid4

from fastapi.testclient import TestClient
from PIL import Image
import pytesseract
import pytest

from app.config import Settings, get_settings
from app.schemas import AnalysisStatus, PackageDateType, ScanMode, StorageType
from app.services.analyzer import ScanAnalyzer
from app.services.ocr_extractor import (
    extract_date_observation,
    extract_local_candidates,
    run_ocr,
)
from tests.conftest import encode_b64, make_solid_image_bytes, make_text_image_bytes


def test_blurry_blank_and_tiny_images_degrade_gracefully_to_low_confidence(
    client: TestClient,
    auth_headers: dict[str, str],
) -> None:
    blurry_bytes = make_text_image_bytes(
        ["Fresh Milk 1L", "EXP 2026-12-25"],
        blur_radius=4.0,
    )
    blurry_resp = client.post(
        "/internal/v1/scans/analyze",
        json={
            "scan_session_id": str(uuid4()),
            "household_id": str(uuid4()),
            "scan_mode": "PACKAGE",
            "image_base64": encode_b64(blurry_bytes),
            "mime_type": "image/png",
        },
        headers=auth_headers,
    )
    assert blurry_resp.status_code == 200
    blurry_body = blurry_resp.json()
    assert blurry_body["analysis_status"] == "LOW_CONFIDENCE"
    assert blurry_body["overall_confidence"] <= 0.35
    assert any("blurry" in w.lower() for w in blurry_body["warnings"])

    blank_bytes = make_solid_image_bytes()
    blank_resp = client.post(
        "/internal/v1/scans/analyze",
        json={
            "scan_session_id": str(uuid4()),
            "household_id": str(uuid4()),
            "scan_mode": "FRIDGE_ITEM",
            "image_base64": encode_b64(blank_bytes),
        },
        headers=auth_headers,
    )
    assert blank_resp.status_code == 200
    blank_body = blank_resp.json()
    assert blank_body["analysis_status"] == "LOW_CONFIDENCE"
    assert blank_body["overall_confidence"] <= 0.15
    assert blank_body["candidates"][0]["suggested_name"] == "Unidentified Food Item"
    assert blank_body["candidates"][0]["detected_package_date"] is None
    assert "suggested_name" in blank_body["candidates"][0]["uncertain_fields"]

    tiny_bytes = make_solid_image_bytes(size=(16, 16), color=(120, 120, 120))
    tiny_resp = client.post(
        "/internal/v1/scans/analyze",
        json={
            "scan_session_id": str(uuid4()),
            "household_id": str(uuid4()),
            "image_base64": encode_b64(tiny_bytes),
        },
        headers=auth_headers,
    )
    assert tiny_resp.status_code == 200
    tiny_body = tiny_resp.json()
    assert tiny_body["analysis_status"] == "LOW_CONFIDENCE"
    assert any("resolution is very low" in w.lower() for w in tiny_body["warnings"])


@pytest.mark.parametrize(
    ("payload_patch", "expected_code"),
    [
        ({"image_base64": ""}, "EMPTY_IMAGE"),
        ({"image_base64": "!!!not-base64!!!"}, "MALFORMED_IMAGE"),
        ({"image_base64": "data:image/png"}, "MALFORMED_IMAGE"),
        ({"image_base64": encode_b64(b"not-a-valid-image-stream")}, "CORRUPTED_IMAGE"),
        (
            {
                "image_base64": encode_b64(make_solid_image_bytes(fmt="PNG")),
                "mime_type": "image/jpeg",
            },
            "MIME_MISMATCH",
        ),
        (
            {
                "image_base64": encode_b64(make_solid_image_bytes(fmt="PNG")),
                "mime_type": "image/gif",
            },
            "UNSUPPORTED_MIME_TYPE",
        ),
        ({}, "No image or hint_text"),
    ],
)
def test_corrupt_empty_and_unsupported_inputs_return_unsupported_input(
    client: TestClient,
    auth_headers: dict[str, str],
    payload_patch: dict[str, str],
    expected_code: str,
) -> None:
    payload = {
        "scan_session_id": str(uuid4()),
        "household_id": str(uuid4()),
        **payload_patch,
    }
    response = client.post("/internal/v1/scans/analyze", json=payload, headers=auth_headers)
    assert response.status_code == 200
    body = response.json()
    assert body["analysis_status"] == "UNSUPPORTED_INPUT"
    assert body["overall_confidence"] == 0.0
    assert body["candidates"] == []
    assert any(expected_code in warning for warning in body["warnings"])


def test_unsupported_image_format_bmp_and_oversized_image(
    client: TestClient,
    auth_headers: dict[str, str],
    monkeypatch: pytest.MonkeyPatch,
) -> None:
    bmp_bytes = make_solid_image_bytes(fmt="BMP")
    bmp_resp = client.post(
        "/internal/v1/scans/analyze",
        json={
            "scan_session_id": str(uuid4()),
            "household_id": str(uuid4()),
            "image_base64": encode_b64(bmp_bytes),
        },
        headers=auth_headers,
    )
    assert bmp_resp.status_code == 200
    assert bmp_resp.json()["analysis_status"] == "UNSUPPORTED_INPUT"
    assert any("UNSUPPORTED_IMAGE_FORMAT" in w for w in bmp_resp.json()["warnings"])

    monkeypatch.setenv("AI_MAX_IMAGE_BYTES", "100")
    get_settings.cache_clear()
    big_png = make_text_image_bytes(["Fresh Milk 1L"])
    size_resp = client.post(
        "/internal/v1/scans/analyze",
        json={
            "scan_session_id": str(uuid4()),
            "household_id": str(uuid4()),
            "image_base64": encode_b64(big_png),
        },
        headers=auth_headers,
    )
    assert size_resp.status_code == 200
    assert size_resp.json()["analysis_status"] == "UNSUPPORTED_INPUT"
    assert any("IMAGE_TOO_LARGE" in w for w in size_resp.json()["warnings"])


def test_data_uri_jpeg_and_webp_supported(
    client: TestClient,
    auth_headers: dict[str, str],
) -> None:
    jpeg_bytes = make_text_image_bytes(["Greek Yogurt 500g"], fmt="JPEG")
    resp_jpeg = client.post(
        "/internal/v1/scans/analyze",
        json={
            "scan_session_id": str(uuid4()),
            "household_id": str(uuid4()),
            "image_base64": f"data:image/jpeg;base64,{encode_b64(jpeg_bytes)}",
            "hint_text": "Greek Yogurt 500g\nUSE BY 25/12/2026",
        },
        headers=auth_headers,
    )
    assert resp_jpeg.status_code == 200
    body = resp_jpeg.json()
    assert body["analysis_status"] == "COMPLETED"
    cand = body["candidates"][0]
    assert cand["suggested_category_slug"] == "dairy"
    assert cand["suggested_quantity"] == 500.0
    assert cand["suggested_unit_code"] == "g"
    assert cand["detected_package_date_type"] == "USE_BY"
    assert cand["detected_package_date"] == "2026-12-25"

    webp_bytes = make_text_image_bytes(["Frozen Dumplings"], fmt="WEBP")
    resp_webp = client.post(
        "/internal/v1/scans/analyze",
        json={
            "scan_session_id": str(uuid4()),
            "household_id": str(uuid4()),
            "image_base64": encode_b64(webp_bytes),
            "mime_type": "image/webp",
            "hint_text": "Frozen Dumplings 1 pack",
        },
        headers=auth_headers,
    )
    assert resp_webp.status_code == 200
    assert resp_webp.json()["candidates"][0]["suggested_storage_type"] == StorageType.FROZEN.value


def test_ambiguous_partial_and_unlabeled_dates_never_fabricated() -> None:
    ambiguous = extract_date_observation("EXP 05/06/2026")
    assert ambiguous.detected_date_text == "EXP 05/06/2026"
    assert ambiguous.detected_package_date_type == PackageDateType.EXPIRATION
    assert ambiguous.detected_package_date is None
    assert "detected_package_date" in ambiguous.uncertain_fields

    partial = extract_date_observation("BB 12/2026")
    assert partial.detected_package_date is None
    assert partial.detected_package_date_type == PackageDateType.BEST_BEFORE
    assert "detected_package_date" in partial.uncertain_fields

    unlabeled = extract_date_observation("2026-12-30")
    assert unlabeled.detected_package_date is not None
    assert unlabeled.detected_package_date.isoformat() == "2026-12-30"
    assert unlabeled.detected_package_date_type == PackageDateType.UNKNOWN
    assert "detected_package_date_type" in unlabeled.uncertain_fields

    label_only = extract_date_observation("USE BY unreadable")
    assert label_only.detected_package_date is None
    assert label_only.detected_package_date_type == PackageDateType.USE_BY
    assert "detected_package_date" in label_only.uncertain_fields


def test_receipt_mode_filters_noise_and_marks_receipt_dates_uncertain(
    client: TestClient,
    auth_headers: dict[str, str],
) -> None:
    response = client.post(
        "/internal/v1/scans/analyze",
        json={
            "scan_session_id": str(uuid4()),
            "household_id": str(uuid4()),
            "scan_mode": "RECEIPT",
            "hint_text": (
                "SUPERMARKET RECEIPT\n"
                "2026-12-01\n"
                "Fresh Milk 1L $3.50\n"
                "2 x Chicken Breast 500g\n"
                "Subtotal $12.00\n"
                "Total $13.20\n"
                "Thank you"
            ),
        },
        headers=auth_headers,
    )
    assert response.status_code == 200
    body = response.json()
    names = [c["suggested_name"] for c in body["candidates"]]
    assert "Fresh Milk" in names
    assert "Chicken Breast" in names
    assert not any("Total" in n or "Subtotal" in n for n in names)
    for cand in body["candidates"]:
        assert cand["detected_package_date_type"] == "UNKNOWN"
        assert "detected_package_date_type" in cand["uncertain_fields"]
        assert cand["needs_confirmation"] is True


def test_tesseract_failure_falls_back_cleanly(monkeypatch: pytest.MonkeyPatch) -> None:
    def broken_ocr(*_args: object, **_kwargs: object) -> str:
        raise pytesseract.TesseractError(1, "simulated tesseract crash")

    monkeypatch.setattr("app.services.ocr_extractor.pytesseract.image_to_string", broken_ocr)
    monkeypatch.setattr("app.services.ocr_extractor.is_tesseract_available", lambda: True)

    image = Image.open(BytesIO(make_text_image_bytes(["Apple"])))
    text, evidence = run_ocr(image, enable_tesseract=True)
    assert text == ""
    assert evidence == ["ocr_error:tesseract_execution_failed"]

    analyzer = ScanAnalyzer(Settings(internal_token="t", enable_tesseract=True))
    res = asyncio.run(
        analyzer.analyze(
            scan_session_id=uuid4(),
            household_id=uuid4(),
            scan_mode=ScanMode.PACKAGE,
            image_bytes=make_text_image_bytes(["Apple"]),
            mime_type="image/png",
        )
    )
    assert res.analysis_status == AnalysisStatus.LOW_CONFIDENCE
    assert "ocr_error:tesseract_execution_failed" in res.candidates[0].evidence


def test_ocr_and_hint_text_deduplicate_overlapping_lines() -> None:
    candidates, status, _conf, _warnings, extracted_text = extract_local_candidates(
        scan_mode=ScanMode.PACKAGE,
        ocr_text="Whole Wheat Bread\nBEST BEFORE 2026-12-20",
        hint_text="Whole Wheat Bread 1 pack\nBEST BEFORE 2026-12-20",
        image_evidence=["image_format:image/png"],
        image_warnings=[],
        is_blurry=False,
    )
    assert status == AnalysisStatus.COMPLETED
    assert len(candidates) == 1
    assert candidates[0].suggested_name == "Whole Wheat Bread"
    assert candidates[0].suggested_quantity == 1.0
    assert candidates[0].suggested_unit_code == "pack"
    assert extracted_text == "Whole Wheat Bread\nBEST BEFORE 2026-12-20\nWhole Wheat Bread 1 pack"

    receipt_candidates, _r_status, _r_conf, _r_warnings, _r_text = extract_local_candidates(
        scan_mode=ScanMode.RECEIPT,
        ocr_text="Fresh Milk 1L $3.50\n2 x Chicken Breast 500g",
        hint_text="Fresh Milk 1L $3.50\nGreek Yogurt 500g",
        image_evidence=[],
        image_warnings=[],
        is_blurry=False,
    )
    assert [c.suggested_name for c in receipt_candidates] == [
        "Fresh Milk",
        "Chicken Breast",
        "Greek Yogurt",
    ]

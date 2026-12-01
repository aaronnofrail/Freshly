"""Deterministic local OCR and heuristic food/date candidate extractor."""

from dataclasses import dataclass, field
from datetime import date
import re
import shutil

from PIL import Image, ImageOps
import pytesseract

from app.schemas import (
    AnalysisStatus,
    PackageDateType,
    ScanCandidateResult,
    ScanMode,
    StorageType,
)


def is_tesseract_available() -> bool:
    """Return True if the tesseract binary is available on PATH."""
    return shutil.which("tesseract") is not None


def run_ocr(rgb_image: Image.Image, enable_tesseract: bool = True) -> tuple[str, list[str]]:
    """Extract text via local Tesseract OCR with graceful fallback on errors."""
    if not enable_tesseract or not is_tesseract_available():
        return "", ["ocr_unavailable:tesseract_disabled_or_missing"]

    try:
        gray = ImageOps.grayscale(rgb_image)
        width, height = gray.size
        if max(width, height) < 400:
            scale = 2
            gray = gray.resize((width * scale, height * scale), Image.Resampling.LANCZOS)
        text = pytesseract.image_to_string(gray)
        cleaned = "\n".join(line.strip() for line in text.splitlines() if line.strip())
        evidence = [f"ocr_chars:{len(cleaned)}"] if cleaned else ["ocr_chars:0"]
        return cleaned, evidence
    except (pytesseract.TesseractError, OSError, ValueError):
        return "", ["ocr_error:tesseract_execution_failed"]


_MONTH_MAP: dict[str, int] = {
    "jan": 1, "january": 1, "januari": 1,
    "feb": 2, "february": 2, "februari": 2,
    "mar": 3, "march": 3, "maret": 3,
    "apr": 4, "april": 4,
    "may": 5, "mei": 5,
    "jun": 6, "june": 6, "juni": 6,
    "jul": 7, "july": 7, "juli": 7,
    "aug": 8, "august": 8, "agu": 8, "agustus": 8,
    "sep": 9, "sept": 9, "september": 9,
    "oct": 10, "october": 10, "okt": 10, "oktober": 10,
    "nov": 11, "november": 11,
    "dec": 12, "december": 12, "des": 12, "desember": 12,
}

_DATE_LABEL_PATTERNS: list[tuple[re.Pattern[str], PackageDateType]] = [
    (re.compile(r"\b(?:use\s*[-]?\s*by|ubd|gunakan\s+sebelum)\b", re.I), PackageDateType.USE_BY),
    (re.compile(r"\b(?:best\s*[-]?\s*before|best\s+by|bbe|bb|baik\s+digunakan\s+sebelum)\b", re.I), PackageDateType.BEST_BEFORE),
    (re.compile(r"\b(?:exp(?:iry|ires|iration)?(?:\s*date)?|tgl\s*k[ae]daluw?arsa|k[ae]daluw?arsa|ed)\b", re.I), PackageDateType.EXPIRATION),
    (re.compile(r"\b(?:packed\s*(?:on)?|pack\s*date|pkd)\b", re.I), PackageDateType.PACKED_ON),
    (re.compile(r"\b(?:prod(?:uction)?(?:\s*date)?|mfg|mfd|manufactured)\b", re.I), PackageDateType.PRODUCTION),
]

_DATE_LABEL_PRIORITY: dict[PackageDateType, int] = {
    PackageDateType.USE_BY: 5,
    PackageDateType.EXPIRATION: 4,
    PackageDateType.BEST_BEFORE: 3,
    PackageDateType.PACKED_ON: 2,
    PackageDateType.PRODUCTION: 1,
    PackageDateType.UNKNOWN: 0,
}

_MONTH_NAMES_RE = "|".join(sorted(_MONTH_MAP.keys(), key=len, reverse=True))
_DATE_VALUE_PATTERNS: list[tuple[str, re.Pattern[str]]] = [
    ("iso", re.compile(r"\b(20\d{2})[-/.](0?[1-9]|1[0-2])[-/.](0?[1-9]|[12]\d|3[01])\b")),
    ("dmy_name", re.compile(rf"\b(0?[1-9]|[12]\d|3[01])[\s\-./]+({_MONTH_NAMES_RE})[\s\-.,/]+(20\d{{2}}|\d{{2}})\b", re.I)),
    ("mdy_name", re.compile(rf"\b({_MONTH_NAMES_RE})[\s\-./]+(0?[1-9]|[12]\d|3[01])[\s\-.,/]+(20\d{{2}}|\d{{2}})\b", re.I)),
    ("dmy_num", re.compile(r"\b(0?[1-9]|[12]\d|3[01])[-/.](0?[1-9]|[12]\d|3[01])[-/.](20\d{2}|\d{2})\b")),
    ("my_name", re.compile(rf"\b({_MONTH_NAMES_RE})[\s\-./]+(20\d{{2}})\b", re.I)),
    ("my_num", re.compile(r"\b(0?[1-9]|1[0-2])[-/.](20\d{2})\b")),
]


@dataclass(slots=True)
class DateObservation:
    """Extracted date text, type, parsed date (if unambiguous), and uncertainties."""

    detected_date_text: str | None = None
    detected_package_date_type: PackageDateType = PackageDateType.UNKNOWN
    detected_package_date: date | None = None
    evidence: list[str] = field(default_factory=list)
    warnings: list[str] = field(default_factory=list)
    uncertain_fields: list[str] = field(default_factory=list)
    has_label: bool = False


def _safe_date(year: int, month: int, day: int) -> date | None:
    try:
        return date(year, month, day)
    except ValueError:
        return None


def _normalize_year(year_str: str) -> int:
    year = int(year_str)
    return 2000 + year if year < 100 else year


def _parse_date_segment(segment: str) -> tuple[date | None, str | None, bool]:
    """Parse a date substring into (date_or_none, matched_text, is_ambiguous)."""
    for kind, pattern in _DATE_VALUE_PATTERNS:
        match = pattern.search(segment)
        if not match:
            continue
        matched_text = match.group(0).strip()
        if kind == "iso":
            parsed = _safe_date(int(match.group(1)), int(match.group(2)), int(match.group(3)))
            return parsed, matched_text, parsed is None
        if kind == "dmy_name":
            day = int(match.group(1))
            month = _MONTH_MAP[match.group(2).lower()]
            year = _normalize_year(match.group(3))
            parsed = _safe_date(year, month, day)
            return parsed, matched_text, parsed is None
        if kind == "mdy_name":
            month = _MONTH_MAP[match.group(1).lower()]
            day = int(match.group(2))
            year = _normalize_year(match.group(3))
            parsed = _safe_date(year, month, day)
            return parsed, matched_text, parsed is None
        if kind == "dmy_num":
            first, second = int(match.group(1)), int(match.group(2))
            year = _normalize_year(match.group(3))
            if first > 12 and second <= 12:
                parsed = _safe_date(year, second, first)
                return parsed, matched_text, parsed is None
            if second > 12 and first <= 12:
                parsed = _safe_date(year, first, second)
                return parsed, matched_text, parsed is None
            if first == second and first <= 12:
                parsed = _safe_date(year, first, second)
                return parsed, matched_text, parsed is None
            # Both <= 12 and different (e.g. 05/06/2026): preserve text, do not guess.
            return None, matched_text, True
        if kind in {"my_name", "my_num"}:
            return None, matched_text, True
    return None, None, False


def extract_date_observation(text: str) -> DateObservation:
    """Extract package date text, semantic type, and parsed ISO date conservatively."""
    if not text.strip():
        return DateObservation()

    candidates: list[DateObservation] = []
    for line in text.splitlines():
        stripped = line.strip()
        if not stripped:
            continue

        detected_type = PackageDateType.UNKNOWN
        label_end = 0
        has_label = False
        for pattern, date_type in _DATE_LABEL_PATTERNS:
            label_match = pattern.search(stripped)
            if label_match:
                detected_type = date_type
                label_end = label_match.end()
                has_label = True
                break

        search_slice = stripped[label_end:] if has_label else stripped
        parsed_date, matched_value, is_ambiguous = _parse_date_segment(search_slice)
        if matched_value is None and has_label:
            parsed_date, matched_value, is_ambiguous = _parse_date_segment(stripped)

        if matched_value is None and not has_label:
            continue

        raw_date_text = stripped if has_label else matched_value
        obs = DateObservation(
            detected_date_text=raw_date_text,
            detected_package_date_type=detected_type,
            detected_package_date=parsed_date,
            has_label=has_label,
        )
        if raw_date_text:
            obs.evidence.append(f"date_text:{raw_date_text}")
        if has_label:
            obs.evidence.append(f"date_label:{detected_type.value}")
        else:
            obs.uncertain_fields.append("detected_package_date_type")
            obs.warnings.append("Detected date lacks an explicit label (EXP/BB/USE BY); marked UNKNOWN.")

        if matched_value is None:
            obs.uncertain_fields.append("detected_package_date")
            obs.warnings.append("Date label detected without a readable date value.")
        elif is_ambiguous or parsed_date is None:
            obs.uncertain_fields.append("detected_package_date")
            obs.warnings.append(
                f"Detected date '{matched_value}' is ambiguous or partial; manual confirmation required."
            )

        candidates.append(obs)

    if not candidates:
        return DateObservation()

    candidates.sort(
        key=lambda item: (
            1 if item.detected_package_date is not None else 0,
            _DATE_LABEL_PRIORITY[item.detected_package_date_type],
            1 if item.has_label else 0,
        ),
        reverse=True,
    )
    best = candidates[0]

    distinct_dates = {
        c.detected_package_date for c in candidates if c.detected_package_date is not None
    }
    if len(distinct_dates) > 1:
        best.evidence.append(f"additional_dates_detected:{len(distinct_dates)}")
        best.warnings.append("Multiple dates detected on text; verify the selected package date.")

    return best


_CATEGORY_KEYWORDS: list[tuple[str, tuple[str, ...]]] = [
    ("frozen-food", ("frozen", "ice cream", "es krim", "nugget", "nuggets", "gelato", "dumpling", "edamame")),
    ("dairy", ("milk", "susu", "cheese", "keju", "yogurt", "yoghurt", "butter", "mentega", "cream", "egg", "eggs", "telur")),
    ("meat", ("chicken", "ayam", "beef", "sapi", "pork", "steak", "sausage", "sosis", "bacon", "turkey", "lamb", "daging")),
    ("seafood", ("salmon", "tuna", "fish", "ikan", "shrimp", "udang", "prawn", "crab", "squid", "cumi")),
    ("vegetables", ("spinach", "bayam", "lettuce", "selada", "tomato", "tomat", "carrot", "wortel", "onion", "bawang", "broccoli", "brokoli", "cabbage", "potato", "kentang", "cucumber", "chili", "kale")),
    ("fruits", ("apple", "apel", "banana", "pisang", "orange", "jeruk", "mango", "mangga", "strawberry", "berry", "grape", "avocado", "lemon", "lime", "pear", "melon", "watermelon")),
    ("bakery", ("bread", "roti", "croissant", "bagel", "muffin", "cake", "kue", "tortilla", "pastry", "bun")),
    ("beverages", ("juice", "jus", "coffee", "kopi", "tea", "teh", "soda", "cola", "smoothie", "drink", "water")),
    ("grains", ("rice", "beras", "pasta", "noodle", "mie", "oat", "oats", "flour", "tepung", "cereal", "quinoa", "spaghetti")),
    ("condiments", ("sauce", "saus", "kecap", "ketchup", "mayo", "mayonnaise", "mustard", "oil", "minyak", "vinegar", "jam", "selai", "honey", "madu", "spice")),
    ("packaged-food", ("canned", "snack", "chips", "keripik", "biscuit", "crackers", "ramen", "soup")),
]

_DEFAULT_STORAGE_BY_CATEGORY: dict[str, StorageType] = {
    "dairy": StorageType.REFRIGERATED,
    "meat": StorageType.REFRIGERATED,
    "seafood": StorageType.REFRIGERATED,
    "frozen-food": StorageType.FROZEN,
    "grains": StorageType.PANTRY,
    "condiments": StorageType.PANTRY,
    "packaged-food": StorageType.PANTRY,
}

_UNIT_ALIASES: dict[str, str] = {
    "g": "g", "gr": "g", "gram": "g", "grams": "g",
    "kg": "kg", "kilogram": "kg", "kilograms": "kg",
    "ml": "ml", "milliliter": "ml", "milliliters": "ml",
    "l": "L", "lt": "L", "ltr": "L", "liter": "L", "liters": "L", "litre": "L",
    "pc": "piece", "pcs": "piece", "piece": "piece", "pieces": "piece", "buah": "piece",
    "pack": "pack", "packs": "pack", "pkt": "pack", "pouch": "pack",
    "bottle": "bottle", "bottles": "bottle", "btl": "bottle", "botol": "bottle",
    "box": "box", "boxes": "box", "carton": "box",
}

_UNIT_PATTERN = re.compile(
    r"\b(\d+(?:[.,]\d+)?)\s*(kg|grams?|gr|g|ml|liters?|litres?|ltr|lt|l|pcs|pieces?|pc|packs?|pkt|bottles?|btl|botol|boxes?|box|carton|buah)\b",
    re.I,
)
_LEADING_COUNT_RE = re.compile(r"^\s*(\d+(?:[.,]\d+)?)\s*[xX*]\s+")
_TRAILING_COUNT_RE = re.compile(r"\s+[xX*]\s*(\d+(?:[.,]\d+)?)\s*$")
_PRICE_RE = re.compile(r"(?:\$|rp\.?|idr|usd)?\s*\d{1,3}(?:[.,]\d{3})*(?:[.,]\d{2})\b|\b(?:rp\.?|idr)\s*\d+(?:[.,]\d{3})*", re.I)

_RECEIPT_NOISE_RE = re.compile(
    r"\b(total|subtotal|sub-total|tax|vat|ppn|discount|cash|change|kembalian|card|visa|mastercard|debit|credit|thank\s+you|terima\s+kasih|receipt|struk|invoice|cashier|kasir|telp?|phone|address|qty|price)\b",
    re.I,
)


def infer_category_slug(text: str) -> tuple[str, bool]:
    """Return (category_slug, matched_explicitly)."""
    lowered = text.lower()
    for slug, keywords in _CATEGORY_KEYWORDS:
        for keyword in keywords:
            if re.search(rf"\b{re.escape(keyword)}\b", lowered):
                return slug, True
    return "other", False


def infer_storage_type(text: str, category_slug: str) -> tuple[StorageType, bool]:
    """Return (storage_type, explicit_signal_found)."""
    lowered = text.lower()
    if re.search(r"\b(keep\s+frozen|freezer|frozen)\b", lowered):
        return StorageType.FROZEN, True
    if re.search(r"\b(keep\s+refrigerated|refrigerate|refrigerated|chilled|chill|fridge)\b", lowered):
        return StorageType.REFRIGERATED, True
    if re.search(r"\b(cool\s+dry\s+place|pantry|cupboard)\b", lowered):
        return StorageType.PANTRY, True
    if re.search(r"\b(room\s+temperature|ambient)\b", lowered):
        return StorageType.ROOM_TEMPERATURE, True
    if category_slug in _DEFAULT_STORAGE_BY_CATEGORY:
        return _DEFAULT_STORAGE_BY_CATEGORY[category_slug], False
    return StorageType.UNKNOWN, False


def extract_quantity_and_unit(text: str) -> tuple[float | None, str | None, str]:
    """Extract numeric quantity, canonical unit code, and remaining cleaned label."""
    cleaned = text.strip()
    leading = _LEADING_COUNT_RE.match(cleaned)
    count_qty: float | None = None
    if leading:
        count_qty = float(leading.group(1).replace(",", "."))
        cleaned = cleaned[leading.end():].strip()

    trailing = _TRAILING_COUNT_RE.search(cleaned)
    if trailing and count_qty is None:
        count_qty = float(trailing.group(1).replace(",", "."))
        cleaned = cleaned[:trailing.start()].strip()

    unit_match = _UNIT_PATTERN.search(cleaned)
    if unit_match:
        qty_val = float(unit_match.group(1).replace(",", "."))
        unit_raw = unit_match.group(2).lower()
        unit_code = _UNIT_ALIASES.get(unit_raw)
        if count_qty is not None and count_qty > 1:
            return count_qty, "pack" if unit_code in {"g", "ml", "kg", "L"} else (unit_code or "piece"), cleaned
        return qty_val if qty_val > 0 else None, unit_code, cleaned

    if count_qty is not None and count_qty > 0:
        return count_qty, "piece", cleaned

    return None, None, cleaned


def _clean_food_name(raw_line: str) -> str:
    """Strip prices, date snippets, storage disclaimers, and trailing punctuation."""
    text = _PRICE_RE.sub("", raw_line)
    for pattern, _ in _DATE_LABEL_PATTERNS:
        text = pattern.sub("", text)
    for _, pattern in _DATE_VALUE_PATTERNS:
        text = pattern.sub("", text)
    text = re.sub(r"\b(keep\s+refrigerated|keep\s+frozen|store\s+in\s+a?\s*cool\s+dry\s+place)\b", "", text, flags=re.I)
    text = _LEADING_COUNT_RE.sub("", text)
    text = _TRAILING_COUNT_RE.sub("", text)
    text = _UNIT_PATTERN.sub("", text)
    text = re.sub(r"\s{2,}", " ", text).strip(" -:|,*.\t")
    return text


def _build_candidate_from_text(
    *,
    raw_label: str,
    context_text: str,
    date_obs: DateObservation,
    base_confidence: float,
    extra_evidence: list[str],
    extra_warnings: list[str],
    is_blurry: bool,
) -> ScanCandidateResult:
    """Construct a single non-authoritative candidate from extracted text."""
    category_slug, cat_matched = infer_category_slug(context_text)
    storage_type, storage_explicit = infer_storage_type(context_text, category_slug)
    qty, unit_code, _ = extract_quantity_and_unit(raw_label)

    cleaned_name = _clean_food_name(raw_label)
    name_recognized = (
        bool(cleaned_name)
        and len(cleaned_name) >= 2
        and sum(1 for ch in cleaned_name if ch.isalpha()) >= 2
    )
    if not name_recognized:
        suggested_name = "Unidentified Food Item"
    else:
        suggested_name = cleaned_name.title() if cleaned_name.islower() or cleaned_name.isupper() else cleaned_name

    evidence = list(extra_evidence)
    warnings = list(extra_warnings)
    uncertain_fields: list[str] = []

    if name_recognized:
        evidence.append(f"extracted_label:{cleaned_name}")
    else:
        uncertain_fields.append("suggested_name")
        warnings.append("Could not reliably identify food name; manual entry recommended.")

    if cat_matched:
        evidence.append(f"category_keyword_match:{category_slug}")
    else:
        uncertain_fields.append("suggested_category_slug")

    if storage_explicit:
        evidence.append(f"storage_hint:{storage_type.value}")
    else:
        uncertain_fields.append("suggested_storage_type")

    if qty is None or unit_code is None:
        uncertain_fields.append("suggested_quantity")
    else:
        evidence.append(f"quantity_unit:{qty} {unit_code}")

    for field_name in date_obs.uncertain_fields:
        if field_name not in uncertain_fields:
            uncertain_fields.append(field_name)
    for warn in date_obs.warnings:
        if warn not in warnings:
            warnings.append(warn)
    for ev in date_obs.evidence:
        if ev not in evidence:
            evidence.append(ev)

    if date_obs.detected_date_text is None:
        if "detected_package_date" not in uncertain_fields:
            uncertain_fields.append("detected_package_date")

    confidence = base_confidence
    if name_recognized:
        confidence += 0.25
    if cat_matched:
        confidence += 0.15
    if date_obs.detected_package_date is not None:
        confidence += 0.20
    if date_obs.has_label:
        confidence += 0.10
    if qty is not None:
        confidence += 0.05
    if is_blurry:
        confidence = min(confidence, 0.35)
    if not name_recognized:
        confidence = min(confidence, 0.30)

    confidence = round(max(0.05, min(0.95, confidence)), 2)

    return ScanCandidateResult(
        raw_label=raw_label or "unreadable",
        suggested_name=suggested_name,
        suggested_category_slug=category_slug,
        suggested_quantity=qty,
        suggested_unit_code=unit_code,
        suggested_storage_type=storage_type,
        detected_date_text=date_obs.detected_date_text,
        detected_package_date_type=date_obs.detected_package_date_type,
        detected_package_date=date_obs.detected_package_date,
        confidence=confidence,
        evidence=evidence,
        warnings=warnings,
        uncertain_fields=uncertain_fields,
        needs_confirmation=True,
    )


def _extract_receipt_lines(combined_text: str) -> list[str]:
    """Filter raw OCR/hint lines to likely grocery receipt item lines."""
    item_lines: list[str] = []
    for raw_line in combined_text.splitlines():
        line = raw_line.strip()
        if len(line) < 3:
            continue
        if _RECEIPT_NOISE_RE.search(line):
            continue
        # Skip pure date/time/price/separator lines.
        alpha_chars = sum(1 for ch in line if ch.isalpha())
        if alpha_chars < 3:
            continue
        item_lines.append(line)
    return item_lines


def _normalize_text_key(text: str) -> str:
    """Normalize whitespace and case for line deduplication."""
    return re.sub(r"\s+", " ", text.strip()).casefold()


def _combine_text_sources(ocr_text: str, hint_text: str | None) -> str:
    """Merge OCR text and optional hint_text without duplicating overlapping lines."""
    ocr_lines = [line.strip() for line in ocr_text.splitlines() if line.strip()]
    hint_lines = [line.strip() for line in (hint_text or "").splitlines() if line.strip()]

    seen_ocr_keys = {_normalize_text_key(line) for line in ocr_lines}
    merged_lines = list(ocr_lines)
    seen_hint_keys: set[str] = set()
    for line in hint_lines:
        key = _normalize_text_key(line)
        if key in seen_ocr_keys or key in seen_hint_keys:
            continue
        seen_hint_keys.add(key)
        merged_lines.append(line)

    return "\n".join(merged_lines).strip()


def _dedupe_non_date_lines(combined_text: str) -> list[str]:
    """Extract non-date product lines deduplicated by cleaned food name."""
    deduped: list[str] = []
    index_by_name_key: dict[str, int] = {}

    for raw_line in combined_text.splitlines():
        line = raw_line.strip()
        if not line:
            continue
        cleaned = _clean_food_name(line)
        if not cleaned:
            continue

        name_key = _normalize_text_key(cleaned)
        if name_key not in index_by_name_key:
            index_by_name_key[name_key] = len(deduped)
            deduped.append(line)
            continue

        existing_idx = index_by_name_key[name_key]
        existing_line = deduped[existing_idx]
        existing_qty, existing_unit, _ = extract_quantity_and_unit(existing_line)
        new_qty, new_unit, _ = extract_quantity_and_unit(line)
        if (existing_qty is None or existing_unit is None) and (
            new_qty is not None and new_unit is not None
        ):
            deduped[existing_idx] = line

    return deduped


def extract_local_candidates(
    *,
    scan_mode: ScanMode,
    ocr_text: str,
    hint_text: str | None,
    image_evidence: list[str],
    image_warnings: list[str],
    is_blurry: bool,
) -> tuple[list[ScanCandidateResult], AnalysisStatus, float, list[str], str | None]:
    """Run deterministic local extraction across OCR text and optional hint_text."""
    combined_text = _combine_text_sources(ocr_text, hint_text)

    evidence_base = list(image_evidence)
    if hint_text and hint_text.strip():
        evidence_base.append("hint_text_provided")

    warnings: list[str] = list(image_warnings)

    if not combined_text:
        fallback = ScanCandidateResult(
            raw_label="unreadable_image",
            suggested_name="Unidentified Food Item",
            suggested_category_slug="other",
            suggested_quantity=None,
            suggested_unit_code=None,
            suggested_storage_type=StorageType.UNKNOWN,
            detected_date_text=None,
            detected_package_date_type=PackageDateType.UNKNOWN,
            detected_package_date=None,
            confidence=0.15 if not is_blurry else 0.10,
            evidence=evidence_base + ["no_readable_text_extracted"],
            warnings=warnings + ["No readable product text or date could be extracted; manual review required."],
            uncertain_fields=[
                "suggested_name",
                "suggested_category_slug",
                "suggested_quantity",
                "suggested_storage_type",
                "detected_package_date",
                "detected_package_date_type",
            ],
            needs_confirmation=True,
        )
        return (
            [fallback],
            AnalysisStatus.LOW_CONFIDENCE,
            fallback.confidence,
            fallback.warnings,
            None,
        )

    if scan_mode == ScanMode.RECEIPT:
        receipt_lines = _extract_receipt_lines(combined_text)
        receipt_date_obs = extract_date_observation(combined_text)
        if not receipt_lines:
            receipt_lines = [combined_text.splitlines()[0]]
            warnings.append("Could not isolate individual receipt lines; verify item details manually.")

        candidates: list[ScanCandidateResult] = []
        for idx, line in enumerate(receipt_lines):
            line_date_obs = extract_date_observation(line)
            if line_date_obs.detected_date_text is None and receipt_date_obs.detected_date_text is not None:
                line_date_obs = DateObservation(
                    detected_date_text=receipt_date_obs.detected_date_text,
                    detected_package_date_type=PackageDateType.UNKNOWN,
                    detected_package_date=receipt_date_obs.detected_package_date,
                    evidence=["receipt_date_context"] + receipt_date_obs.evidence,
                    warnings=["Receipt dates usually reflect purchase date rather than package expiry."],
                    uncertain_fields=["detected_package_date_type", "detected_package_date"],
                    has_label=False,
                )
            candidate = _build_candidate_from_text(
                raw_label=line,
                context_text=line,
                date_obs=line_date_obs,
                base_confidence=0.20,
                extra_evidence=evidence_base + [f"receipt_line_index:{idx}"],
                extra_warnings=warnings,
                is_blurry=is_blurry,
            )
            candidates.append(candidate)

        overall = round(sum(c.confidence for c in candidates) / len(candidates), 2)
        status = (
            AnalysisStatus.LOW_CONFIDENCE
            if is_blurry or overall < 0.50
            else AnalysisStatus.COMPLETED
        )
        return candidates, status, overall, warnings, combined_text

    # PACKAGE, FRIDGE_ITEM, or UNKNOWN mode: synthesize primary candidate from text/date lines.
    date_obs = extract_date_observation(combined_text)
    non_date_lines = _dedupe_non_date_lines(combined_text)
    raw_label = " ".join(non_date_lines[:2]) if non_date_lines else combined_text.splitlines()[0].strip()

    candidate = _build_candidate_from_text(
        raw_label=raw_label,
        context_text=combined_text,
        date_obs=date_obs,
        base_confidence=0.20,
        extra_evidence=evidence_base,
        extra_warnings=warnings,
        is_blurry=is_blurry,
    )

    all_warnings = list(dict.fromkeys(warnings + candidate.warnings))
    status = (
        AnalysisStatus.LOW_CONFIDENCE
        if is_blurry
        or candidate.confidence < 0.50
        or candidate.suggested_name == "Unidentified Food Item"
        else AnalysisStatus.COMPLETED
    )
    return [candidate], status, candidate.confidence, all_warnings, combined_text

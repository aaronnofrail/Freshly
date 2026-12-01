"""Optional external Vision-Language Model (VLM) adapter configured via env vars."""

import base64
import json
from typing import Any

import httpx
from pydantic import ValidationError

from app.config import Settings
from app.schemas import ScanCandidateResult, ScanMode

_SYSTEM_PROMPT = (
    "You are an information extraction assistant for Freshly. "
    "Extract candidate food items, printed date text, date labels, quantities, units, "
    "and storage hints from the image. Never make food-safety guarantees and never decide "
    "expiry priority. Return strict JSON: {\"candidates\": [...], \"warnings\": [...]}. "
    "Each candidate must contain: raw_label, suggested_name, suggested_category_slug, "
    "suggested_quantity, suggested_unit_code, suggested_storage_type, detected_date_text, "
    "detected_package_date_type, detected_package_date (YYYY-MM-DD or null), confidence (0..1), "
    "evidence (array of strings), warnings (array of strings), uncertain_fields (array of strings)."
)


class ExternalVLMError(Exception):
    """Sanitized exception raised when an optional external VLM provider fails."""

    def __init__(self, code: str, message: str) -> None:
        super().__init__(message)
        self.code = code
        self.message = message


def _strip_markdown_fences(content: str) -> str:
    text = content.strip()
    if text.startswith("```"):
        lines = text.splitlines()
        if lines and lines[0].startswith("```"):
            lines = lines[1:]
        if lines and lines[-1].strip() == "```":
            lines = lines[:-1]
        text = "\n".join(lines).strip()
    return text


class OpenAICompatibleVLMClient:
    """Async adapter for OpenAI-compatible multimodal chat completion endpoints."""

    def __init__(
        self,
        settings: Settings,
        http_client: httpx.AsyncClient | None = None,
    ) -> None:
        self._settings = settings
        self._http_client = http_client

    async def extract_candidates(
        self,
        *,
        scan_mode: ScanMode,
        image_bytes: bytes | None,
        mime_type: str | None,
        hint_text: str | None,
    ) -> tuple[list[ScanCandidateResult], list[str]]:
        """Call external VLM API and return validated candidate suggestions."""
        if not self._settings.vlm_enabled:
            raise ExternalVLMError("VLM_DISABLED", "External VLM provider is not configured.")

        user_content: list[dict[str, Any]] = [
            {
                "type": "text",
                "text": (
                    f"scan_mode={scan_mode.value}. "
                    f"hint_text={hint_text or 'none'}. "
                    "Extract unconfirmed candidate observations only."
                ),
            }
        ]
        if image_bytes is not None and mime_type is not None:
            encoded = base64.b64encode(image_bytes).decode("ascii")
            user_content.append(
                {
                    "type": "image_url",
                    "image_url": {"url": f"data:{mime_type};base64,{encoded}"},
                }
            )

        payload = {
            "model": self._settings.vlm_model,
            "temperature": 0.0,
            "response_format": {"type": "json_object"},
            "messages": [
                {"role": "system", "content": _SYSTEM_PROMPT},
                {"role": "user", "content": user_content},
            ],
        }
        headers = {
            "Authorization": f"Bearer {self._settings.vlm_api_key}",
            "Content-Type": "application/json",
        }
        endpoint = f"{self._settings.vlm_base_url.rstrip('/')}/chat/completions"

        try:
            if self._http_client is not None:
                response = await self._http_client.post(endpoint, json=payload, headers=headers)
            else:
                async with httpx.AsyncClient(
                    timeout=self._settings.vlm_timeout_seconds
                ) as client:
                    response = await client.post(endpoint, json=payload, headers=headers)
        except httpx.TimeoutException as exc:
            raise ExternalVLMError(
                "VLM_TIMEOUT", "External VLM provider request timed out."
            ) from exc
        except httpx.HTTPError as exc:
            raise ExternalVLMError(
                "VLM_NETWORK_ERROR", "Failed to reach external VLM provider."
            ) from exc

        if response.status_code >= 400:
            raise ExternalVLMError(
                "VLM_HTTP_ERROR",
                f"External VLM provider returned HTTP {response.status_code}.",
            )

        try:
            body = response.json()
            raw_message = body["choices"][0]["message"]["content"]
            parsed_json = json.loads(_strip_markdown_fences(raw_message))
        except (ValueError, KeyError, IndexError, TypeError) as exc:
            raise ExternalVLMError(
                "VLM_MALFORMED_RESPONSE",
                "External VLM provider returned malformed JSON payload.",
            ) from exc

        raw_candidates = parsed_json.get("candidates")
        if not isinstance(raw_candidates, list):
            raise ExternalVLMError(
                "VLM_INVALID_SCHEMA",
                "External VLM response did not include a candidates list.",
            )

        validated: list[ScanCandidateResult] = []
        for item in raw_candidates:
            if not isinstance(item, dict):
                continue
            item_copy = dict(item)
            item_copy["needs_confirmation"] = True
            try:
                validated.append(ScanCandidateResult.model_validate(item_copy))
            except ValidationError as exc:
                raise ExternalVLMError(
                    "VLM_INVALID_CANDIDATE",
                    "External VLM candidate failed schema validation.",
                ) from exc

        raw_warnings = parsed_json.get("warnings")
        warnings = (
            [str(w) for w in raw_warnings if isinstance(w, str) and w.strip()]
            if isinstance(raw_warnings, list)
            else []
        )
        return validated, warnings

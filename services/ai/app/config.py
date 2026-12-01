"""Configuration settings loaded from environment variables."""

from functools import lru_cache
from pydantic import Field
from pydantic_settings import BaseSettings, SettingsConfigDict


class Settings(BaseSettings):
    """Runtime configuration for the internal Freshly AI service."""

    model_config = SettingsConfigDict(
        env_prefix="AI_",
        env_file=".env",
        env_file_encoding="utf-8",
        extra="ignore",
    )

    app_name: str = "freshly-ai"
    app_version: str = "0.1.0"
    env: str = "development"
    host: str = "127.0.0.1"
    port: int = 8001

    internal_token: str = Field(default="", repr=False)
    internal_token_header: str = "X-Internal-Service-Token"

    max_image_bytes: int = 10 * 1024 * 1024  # 10 MB per TECHNICAL_ARCHITECTURE.md
    allowed_image_root: str | None = None

    enable_tesseract: bool = True
    blur_laplacian_threshold: float = 25.0

    vlm_provider: str = "none"
    vlm_api_key: str | None = Field(default=None, repr=False)
    vlm_base_url: str = "https://api.openai.com/v1"
    vlm_model: str = "gpt-4o-mini"
    vlm_timeout_seconds: float = 15.0

    @property
    def vlm_enabled(self) -> bool:
        """Return True only when an external VLM provider and API key are configured."""
        return (
            self.vlm_provider.strip().lower() not in {"", "none", "off", "disabled"}
            and bool(self.vlm_api_key and self.vlm_api_key.strip())
        )


@lru_cache
def get_settings() -> Settings:
    """Return cached settings instance (call get_settings.cache_clear() in tests when overriding env)."""
    return Settings()

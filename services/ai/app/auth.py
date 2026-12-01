"""Internal service-to-service token authentication."""

import hmac
from fastapi import Depends, HTTPException, Request, status

from app.config import Settings, get_settings


def verify_internal_token(
    request: Request,
    settings: Settings = Depends(get_settings),
) -> None:
    """Enforce internal token header authentication on internal endpoints."""
    provided = request.headers.get(settings.internal_token_header)
    if not provided:
        raise HTTPException(
            status_code=status.HTTP_401_UNAUTHORIZED,
            detail={
                "code": "UNAUTHORIZED",
                "message": "Missing internal service authentication token.",
                "details": [],
            },
        )

    expected = settings.internal_token
    if not expected:
        raise HTTPException(
            status_code=status.HTTP_503_SERVICE_UNAVAILABLE,
            detail={
                "code": "INTERNAL_AUTH_UNCONFIGURED",
                "message": "Internal service authentication is not configured.",
                "details": [],
            },
        )

    if not hmac.compare_digest(provided, expected):
        raise HTTPException(
            status_code=status.HTTP_403_FORBIDDEN,
            detail={
                "code": "FORBIDDEN",
                "message": "Invalid internal service authentication token.",
                "details": [],
            },
        )

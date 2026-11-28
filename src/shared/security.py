"""Dependencias de autenticación para endpoints internos."""

import secrets

from fastapi import Header, HTTPException, status

from shared.config import get_settings


def require_internal_token(authorization: str | None = Header(default=None)) -> None:
    """Valida el token que usa n8n para llamar a la API interna."""

    expected = get_settings().internal_api_token
    if not expected:
        raise HTTPException(
            status_code=status.HTTP_500_INTERNAL_SERVER_ERROR,
            detail="INTERNAL_API_TOKEN no está configurado",
        )

    if not authorization or not authorization.lower().startswith("bearer "):
        raise HTTPException(
            status_code=status.HTTP_401_UNAUTHORIZED,
            detail="Falta el token de autorización",
        )

    token = authorization[7:].strip()
    if not secrets.compare_digest(token, expected):
        raise HTTPException(
            status_code=status.HTTP_401_UNAUTHORIZED,
            detail="Token inválido",
        )

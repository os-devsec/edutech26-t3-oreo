"""Dependencias de autenticación compartidas."""

import hmac

from fastapi import Depends, Header

from shared.config import Settings, get_settings
from shared.errors import UnauthorizedError


def require_internal_token(
    authorization: str | None = Header(default=None),
    settings: Settings = Depends(get_settings),
) -> None:
    """Protege los endpoints internos con `Authorization: Bearer <INTERNAL_API_TOKEN>`.

    En desarrollo, si el token no está configurado, se permite el acceso para la demo.
    """
    expected = settings.internal_api_token
    if not expected:
        if settings.is_development:
            return
        raise UnauthorizedError("INTERNAL_API_TOKEN no configurado en el servidor")

    scheme, _, token = (authorization or "").partition(" ")
    if scheme.lower() != "bearer" or not hmac.compare_digest(token, expected):
        raise UnauthorizedError("Token interno inválido")

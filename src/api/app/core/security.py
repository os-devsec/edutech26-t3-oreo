"""Dependencias de autenticación compartidas."""

import hashlib
import hmac
import logging

from fastapi import Depends, Header, Request

from app.core.config import Settings, get_settings
from app.core.errors import UnauthorizedError

logger = logging.getLogger(__name__)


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


async def verify_webhook_signature(
    request: Request,
    x_signature: str | None = Header(default=None),
    x_webhook_secret: str | None = Header(default=None),
    settings: Settings = Depends(get_settings),
) -> None:
    """Valida que el webhook venga de la pasarela (o de n8n).

    Acepta, en orden de preferencia:
      * `X-Signature: sha256=<hex>` = HMAC-SHA256 del cuerpo crudo con PAYMENT_WEBHOOK_SECRET.
      * `X-Webhook-Secret: <secreto>` (secreto compartido, como el workflow 02 de n8n).
    """
    secret = settings.payment_webhook_secret
    if not secret:
        if settings.is_development:
            return
        raise UnauthorizedError("PAYMENT_WEBHOOK_SECRET no configurado en el servidor")

    if x_signature:
        body = await request.body()
        expected = hmac.new(secret.encode(), body, hashlib.sha256).hexdigest()
        received = x_signature.removeprefix("sha256=")
        if hmac.compare_digest(received, expected):
            return
    elif x_webhook_secret and hmac.compare_digest(x_webhook_secret, secret):
        return

    raise UnauthorizedError("Firma del webhook inválida")

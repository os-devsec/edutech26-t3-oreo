"""Cliente HTTP para disparar webhooks de n8n que devuelven un archivo."""

from dataclasses import dataclass

import httpx


class N8nError(Exception):
    """n8n respondió con error o con algo que no es el archivo esperado."""


class N8nTimeout(N8nError):
    """n8n no respondió dentro del tiempo límite."""


@dataclass(frozen=True)
class N8nFile:
    content: bytes
    content_type: str
    content_disposition: str | None


def solicitar_archivo(
    url: str,
    payload: dict,
    *,
    secret: str,
    timeout: float,
) -> N8nFile:
    """POST al webhook con `X-Webhook-Secret` y devuelve el binario de la respuesta."""

    headers = {"X-Webhook-Secret": secret} if secret else {}
    try:
        response = httpx.post(url, json=payload, headers=headers, timeout=timeout)
    except httpx.TimeoutException as exc:
        raise N8nTimeout("n8n no respondió a tiempo") from exc
    except httpx.HTTPError as exc:
        raise N8nError("No se pudo contactar a n8n") from exc

    if response.status_code >= 400:
        detalle = None
        try:
            detalle = response.json().get("detail")
        except ValueError:
            pass
        raise N8nError(detalle or f"n8n respondió {response.status_code}")

    return N8nFile(
        content=response.content,
        content_type=response.headers.get("content-type", ""),
        content_disposition=response.headers.get("content-disposition"),
    )

"""Generación de reportes PDF delegada a n8n.

La API valida la solicitud y la reenvía al webhook de n8n. n8n consulta la base
según el tipo (general o individual por representante), arma el PDF y lo
devuelve en la misma respuesta; la API lo entrega tal cual al navegador.
"""

import logging
import re
from datetime import datetime
from zoneinfo import ZoneInfo

from fastapi import HTTPException, status
from sqlalchemy.orm import Session

from api.reportes.schemas import ReporteRequest
from integrations.n8n import N8nError, N8nFile, N8nTimeout, solicitar_archivo
from shared.audit import registrar_auditoria
from shared.config import get_settings
from shared.models import Representante

logger = logging.getLogger(__name__)

_TZ = ZoneInfo("America/Guayaquil")
_FILENAME = re.compile(r'filename="?([^";]+)"?')


def nombre_archivo(data: ReporteRequest, disposition: str | None, hoy: str) -> str:
    """Usa el nombre que mande n8n; si no viene, arma uno estable."""

    match = _FILENAME.search(disposition or "")
    if match:
        return match.group(1)
    sufijo = data.representante_codigo if data.tipo == "individual" else "general"
    return f"reporte-{sufijo}-{hoy}.pdf"


def generar(db: Session, data: ReporteRequest) -> tuple[bytes, str]:
    """Devuelve (contenido_pdf, nombre_archivo)."""

    settings = get_settings()
    if not settings.n8n_report_webhook_url:
        raise HTTPException(
            status_code=status.HTTP_503_SERVICE_UNAVAILABLE,
            detail="La generación de reportes no está configurada (N8N_REPORT_WEBHOOK_URL)",
        )

    if data.tipo == "individual" and db.get(Representante, data.representante_codigo) is None:
        raise HTTPException(
            status_code=status.HTTP_404_NOT_FOUND,
            detail="La familia indicada no existe",
        )

    ahora = datetime.now(_TZ)
    payload = {
        "tipo": data.tipo,
        "representante_codigo": data.representante_codigo,
        "solicitado_en": ahora.isoformat(timespec="seconds"),
    }

    try:
        archivo: N8nFile = solicitar_archivo(
            settings.n8n_report_webhook_url,
            payload,
            secret=settings.n8n_webhook_secret,
            timeout=settings.n8n_report_timeout_seconds,
        )
    except N8nTimeout:
        logger.warning("Reporte %s: n8n no respondió a tiempo", data.tipo)
        raise HTTPException(
            status_code=status.HTTP_504_GATEWAY_TIMEOUT,
            detail="El reporte tardó demasiado en generarse. Intenta de nuevo.",
        )
    except N8nError as exc:
        logger.warning("Reporte %s: error de n8n (%s)", data.tipo, exc)
        raise HTTPException(
            status_code=status.HTTP_502_BAD_GATEWAY,
            detail="No se pudo generar el reporte. Intenta de nuevo.",
        )

    if not archivo.content.startswith(b"%PDF"):
        logger.warning("Reporte %s: n8n no devolvió un PDF (%s)", data.tipo, archivo.content_type)
        raise HTTPException(
            status_code=status.HTTP_502_BAD_GATEWAY,
            detail="n8n no devolvió un PDF válido.",
        )

    filename = nombre_archivo(data, archivo.content_disposition, ahora.date().isoformat())
    registrar_auditoria(
        db,
        actor="usuario",
        accion="reporte_generado",
        entidad="representante" if data.tipo == "individual" else "radar",
        entidad_id=data.representante_codigo or "general",
        detalle={"tipo": data.tipo, "archivo": filename, "bytes": len(archivo.content)},
    )
    db.commit()
    return archivo.content, filename

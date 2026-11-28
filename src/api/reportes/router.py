"""Endpoint de reportes PDF para los botones del radar."""

from fastapi import APIRouter, Depends, Response
from sqlalchemy.orm import Session

from api.reportes import service
from api.reportes.schemas import ReporteRequest
from shared.db import get_db

router = APIRouter(prefix="/reportes", tags=["reportes"])


@router.post(
    "",
    response_class=Response,
    responses={200: {"content": {"application/pdf": {}}, "description": "PDF del reporte"}},
)
def generar_reporte(payload: ReporteRequest, db: Session = Depends(get_db)) -> Response:
    """Genera el reporte general del radar o el individual de una familia.

    n8n consulta la base y arma el PDF; la respuesta se descarga como adjunto.
    """
    contenido, filename = service.generar(db, payload)
    return Response(
        content=contenido,
        media_type="application/pdf",
        headers={
            "Content-Disposition": f'attachment; filename="{filename}"',
            "Cache-Control": "no-store",
        },
    )

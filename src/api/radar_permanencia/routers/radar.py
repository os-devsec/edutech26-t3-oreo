from datetime import date

from fastapi import APIRouter, Depends, Query, status
from sqlalchemy.orm import Session

from shared.security import require_internal_token
from api.radar_permanencia.db import get_session
from api.radar_permanencia.schemas import (
    CaseDetailOut,
    CaseListOut,
    CaseStatusIn,
    DashboardSummaryOut,
    RadarRunOut,
)
from api.radar_permanencia.services import radar as service

router = APIRouter(
    prefix="/api/v1/radar",
    tags=["radar de permanencia"],
    dependencies=[Depends(require_internal_token)],
)


@router.get("/summary", response_model=DashboardSummaryOut)
def dashboard_summary(conn: Session = Depends(get_session)):
    """Resumen de la corrida más reciente disponible."""
    return service.summary(conn)


@router.get("/cases", response_model=CaseListOut)
def list_cases(
    nivel: str | None = Query(default=None, pattern="^(bajo|medio|alto)$"),
    estado: str | None = Query(default=None, pattern="^(abierto|en_gestion|cerrado)$"),
    curso: str | None = Query(default=None, min_length=1, max_length=20),
    q: str | None = Query(default=None, min_length=1, max_length=80),
    limit: int = Query(default=50, ge=1, le=200),
    offset: int = Query(default=0, ge=0),
    conn: Session = Depends(get_session),
):
    """Busca casos por nivel, estado, curso o código de estudiante/familia."""
    return service.list_cases(
        conn,
        nivel=nivel,
        estado=estado,
        curso=curso,
        query=q,
        limit=limit,
        offset=offset,
    )


@router.get("/cases/{case_id}", response_model=CaseDetailOut)
def get_case(case_id: int, conn: Session = Depends(get_session)):
    """Detalle del caso familiar sin cédulas, teléfonos ni correos."""
    return service.get_case(conn, case_id)


@router.post("/calculate", response_model=RadarRunOut, status_code=status.HTTP_200_OK)
def calculate(
    fecha_corte: date | None = None,
    conn: Session = Depends(get_session),
):
    """Calcula puntajes y actualiza el caso vigente de cada familia de forma idempotente."""
    return service.calculate(conn, fecha_corte or service.today_guayaquil())


@router.patch("/cases/{case_id}/status", response_model=CaseDetailOut)
def update_case_status(
    case_id: int,
    data: CaseStatusIn,
    conn: Session = Depends(get_session),
):
    """Registra seguimiento humano y deja un evento en la auditoría."""
    return service.update_status(conn, case_id, data)

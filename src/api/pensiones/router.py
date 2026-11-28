"""Endpoints internos de pensiones."""

from fastapi import APIRouter, Depends, Query
from sqlalchemy.orm import Session

from api.pensiones import service
from api.pensiones.schemas import PensionesPorVencerResponse
from shared.db import get_db
from shared.security import require_internal_token

router = APIRouter(
    prefix="/pensiones",
    tags=["pensiones"],
    dependencies=[Depends(require_internal_token)],
)


@router.get("/por-vencer", response_model=PensionesPorVencerResponse)
def por_vencer(
    dias: int = Query(default=7, ge=1, le=30),
    db: Session = Depends(get_db),
) -> PensionesPorVencerResponse:
    return service.listar_por_vencer(db, dias)

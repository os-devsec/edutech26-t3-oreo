"""Endpoints del módulo de cobranza para el front."""

from datetime import date

from fastapi import APIRouter, Depends, HTTPException, Query, status
from sqlalchemy.orm import Session

from api.cobranza import repository, service
from api.cobranza.schemas import (
    EstadoPromesa,
    PromesaItem,
    PromesaListResponse,
    PromesaResumen,
    PromesaUpdate,
)
from shared.db import get_db

router = APIRouter(prefix="/cobranza", tags=["cobranza"])


@router.get("/promesas", response_model=PromesaListResponse)
def listar_promesas(
    estado: EstadoPromesa | None = None,
    q: str | None = None,
    fecha_desde: date | None = None,
    fecha_hasta: date | None = None,
    solo_vencidas: bool = False,
    caso_id: int | None = Query(default=None, ge=1),
    page: int = Query(default=1, ge=1),
    page_size: int = Query(default=20, ge=1, le=100),
    db: Session = Depends(get_db),
) -> PromesaListResponse:
    return repository.listar_promesas(
        db,
        estado=estado,
        q=q,
        fecha_desde=fecha_desde,
        fecha_hasta=fecha_hasta,
        solo_vencidas=solo_vencidas,
        caso_id=caso_id,
        page=page,
        page_size=page_size,
    )


@router.get("/resumen", response_model=PromesaResumen)
def resumen_promesas(db: Session = Depends(get_db)) -> PromesaResumen:
    return repository.resumen_promesas(db)


@router.get("/promesas/{promesa_id}", response_model=PromesaItem)
def obtener_promesa(
    promesa_id: int, db: Session = Depends(get_db)
) -> PromesaItem:
    item = repository.obtener_promesa(db, promesa_id)
    if item is None:
        raise HTTPException(
            status_code=status.HTTP_404_NOT_FOUND,
            detail="Promesa de pago no encontrada",
        )
    return item


@router.patch("/promesas/{promesa_id}", response_model=PromesaItem)
def actualizar_promesa(
    promesa_id: int,
    payload: PromesaUpdate,
    db: Session = Depends(get_db),
) -> PromesaItem:
    return service.actualizar_promesa(db, promesa_id, payload)

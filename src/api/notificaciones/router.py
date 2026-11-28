"""Endpoints internos de notificaciones."""

from fastapi import APIRouter, Depends, status
from sqlalchemy.orm import Session

from api.notificaciones import service
from api.notificaciones.schemas import NotificacionCreate, NotificacionResponse
from shared.db import get_db
from shared.security import require_internal_token

router = APIRouter(
    prefix="/notificaciones",
    tags=["notificaciones"],
    dependencies=[Depends(require_internal_token)],
)


@router.post(
    "",
    response_model=NotificacionResponse,
    status_code=status.HTTP_201_CREATED,
)
def crear_notificacion(
    payload: NotificacionCreate,
    db: Session = Depends(get_db),
) -> NotificacionResponse:
    return service.crear_notificacion(db, payload)

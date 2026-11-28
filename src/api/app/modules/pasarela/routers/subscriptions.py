from datetime import date

from fastapi import APIRouter, Depends, Query, Response, status
from psycopg2.extensions import connection

from app.core.db import get_db
from app.core.security import require_internal_token
from app.modules.pasarela.gateway import PaymentGateway, get_gateway
from app.modules.pasarela.schemas import CobroPendienteOut, SubscriptionCreate, SubscriptionOut
from app.modules.pasarela.services import suscripciones as service

router = APIRouter(
    prefix="/subscriptions",
    tags=["suscripciones"],
    dependencies=[Depends(require_internal_token)],
)


@router.post("", response_model=SubscriptionOut, status_code=status.HTTP_201_CREATED)
def crear_suscripcion(
    data: SubscriptionCreate,
    response: Response,
    conn: connection = Depends(get_db),
    gateway: PaymentGateway = Depends(get_gateway),
):
    """Crea el cobro automático de una matrícula (o reactiva uno cancelado)."""
    suscripcion, creada = service.crear(conn, gateway, data)
    if not creada:
        response.status_code = status.HTTP_200_OK
    return suscripcion


@router.get("/due", response_model=list[CobroPendienteOut])
def cobros_pendientes(
    fecha: date | None = Query(default=None, description="Simula otra fecha (AAAA-MM-DD). Por defecto, hoy."),
    conn: connection = Depends(get_db),
):
    """Cobros que hay que ejecutar en la fecha indicada (función `cobros_pendientes`)."""
    return service.pendientes(conn, fecha or date.today())


@router.post("/{suscripcion_id}/cancel", response_model=SubscriptionOut)
def cancelar_suscripcion(suscripcion_id: int, conn: connection = Depends(get_db)):
    """Desactiva el cobro automático. Es idempotente."""
    return service.cancelar(conn, suscripcion_id)

from fastapi import APIRouter, Depends, Header, Query, Response, status
from psycopg2.extensions import connection

from shared.db import get_db
from shared.security import require_internal_token
from integrations.pagos.gateway import PaymentGateway, get_gateway
from api.pasarela.schemas import EstadoPago, PaymentHistoryOut, PaymentOut, PaymentSimulate
from api.pasarela.services import pagos as service

router = APIRouter(
    prefix="/payments",
    tags=["pagos"],
    dependencies=[Depends(require_internal_token)],
)


@router.post("/simulate", response_model=PaymentOut, status_code=status.HTTP_201_CREATED)
def simular_cobro(
    data: PaymentSimulate,
    response: Response,
    idempotency_key: str | None = Header(default=None, alias="Idempotency-Key"),
    conn: connection = Depends(get_db),
    gateway: PaymentGateway = Depends(get_gateway),
):
    """Cobra una pensión con la pasarela simulada.

    Reenviar la misma `idempotency_key` (cuerpo o header `Idempotency-Key`) devuelve
    el pago original con status 200 y no vuelve a cobrar.
    """
    pago, repetido = service.simular(conn, gateway, data, idempotency_key)
    if repetido:
        response.status_code = status.HTTP_200_OK
        response.headers["Idempotent-Replay"] = "true"
    return pago


@router.get("/history/{matricula_id}", response_model=PaymentHistoryOut)
def historial_pagos(
    matricula_id: int,
    estado: EstadoPago | None = Query(default=None),
    conn: connection = Depends(get_db),
):
    """Historial de intentos de pago de todas las pensiones de una matrícula."""
    return service.historial(conn, matricula_id, estado)

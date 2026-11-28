"""Casos de uso de cobros: simulación idempotente, confirmación por webhook e historial."""

from datetime import date
from decimal import Decimal

from psycopg2.extensions import connection

from app.core.errors import ConflictError, NotFoundError, UnprocessableError
from app.modules.pasarela.gateway import ChargeRequest, PaymentGateway
from app.modules.pasarela.repositories import matriculas as matriculas_repo
from app.modules.pasarela.repositories import metodos_pago as metodos_repo
from app.modules.pasarela.repositories import pagos as pagos_repo
from app.modules.pasarela.repositories import suscripciones as suscripciones_repo
from app.modules.pasarela.schemas import (
    PaymentHistoryItem,
    PaymentHistoryOut,
    PaymentOut,
    PaymentSimulate,
    PaymentWebhookIn,
    WebhookAck,
)
from app.modules.pasarela.services.fechas import cobro_del_mes_siguiente
from app.modules.pasarela.services.suscripciones import tarjeta_vigente

# Transiciones que acepta el webhook: estado_actual -> estados_nuevos
_TRANSICIONES = {
    "pendiente": {"exitoso", "fallido"},
    "fallido": {"exitoso"},  # confirmación tardía de la pasarela
    "exitoso": {"reembolsado"},
    "reembolsado": set(),
}


def _to_out(conn: connection, pago: dict) -> PaymentOut:
    return PaymentOut(**pago, pension_estado=matriculas_repo.get_pension_estado(conn, pago["pension_id"]))


def _tras_cobro_exitoso(conn: connection, pago: dict) -> None:
    """Si el pago fue automático, mueve la suscripción al mes siguiente."""
    if pago["canal"] != "tarjeta_automatico":
        return
    pension = matriculas_repo.get_pension(conn, pago["pension_id"])
    suscripcion = suscripciones_repo.get_by_matricula(conn, pension["matricula_id"])
    if suscripcion:
        nueva = cobro_del_mes_siguiente(pension["mes"], suscripcion["dia_cobro"])
        suscripciones_repo.advance_proximo_cobro(conn, suscripcion["id"], nueva)


def simular(
    conn: connection,
    gateway: PaymentGateway,
    data: PaymentSimulate,
    idempotency_header: str | None = None,
) -> tuple[PaymentOut, bool]:
    """Ejecuta un cobro contra la pasarela simulada. Devuelve (pago, es_repeticion).

    Con la misma clave de idempotencia se devuelve el pago original sin volver a cobrar.
    """
    key = data.idempotency_key or idempotency_header
    if key:
        previo = pagos_repo.get_by_idempotency_key(conn, key)
        if previo:
            return _to_out(conn, previo), True

    # Bloquea la pensión para que dos cobros con claves distintas no corran a la vez.
    pension = matriculas_repo.get_pension(conn, data.pension_id, for_update=True)
    if pension is None:
        raise NotFoundError(f"Pensión {data.pension_id} no existe")
    if pension["estado"] == "pagado":
        raise ConflictError("La pensión ya está pagada")

    suscripcion = suscripciones_repo.get_by_matricula(conn, pension["matricula_id"])
    metodo_id = data.metodo_pago_id or (suscripcion["metodo_pago_id"] if suscripcion else None)
    if metodo_id is None:
        raise UnprocessableError("Indica metodo_pago_id: la matrícula no tiene suscripción")
    metodo = metodos_repo.get(conn, metodo_id)
    if metodo is None or metodo["representante_codigo"] != pension["representante_codigo"]:
        raise NotFoundError(f"Método de pago {metodo_id} no existe para este representante")
    if not tarjeta_vigente(metodo, date.today()):
        raise UnprocessableError("La tarjeta no está activa o ya venció")

    nro_intento = data.nro_intento or pagos_repo.next_intento(conn, pension["id"])
    if data.canal == "tarjeta_automatico":
        if suscripcion is None or not suscripcion["activo"]:
            raise UnprocessableError("La matrícula no tiene una suscripción activa")
        if nro_intento > suscripcion["max_reintentos"]:
            raise UnprocessableError("Se superó el máximo de reintentos de la suscripción")

    # Mismo formato que cobros_pendientes(), así n8n y la API generan la misma clave.
    key = key or f"pension-{pension['id']}-intento-{nro_intento}"
    monto: Decimal = data.monto or pension["valor"]

    pago = pagos_repo.insert_pending(
        conn,
        pension_id=pension["id"],
        metodo_pago_id=metodo["id"],
        monto=monto,
        canal=data.canal,
        nro_intento=nro_intento,
        idempotency_key=key,
    )
    if pago is None:  # otra petición con la misma clave ganó la carrera
        return _to_out(conn, pagos_repo.get_by_idempotency_key(conn, key)), True

    resultado = gateway.charge(
        ChargeRequest(
            token=metodo["token_pasarela"],
            ultimos4=metodo["ultimos4"],
            monto=monto,
            idempotency_key=key,
            forzar=data.resultado_forzado,
        )
    )

    if data.modo == "asincrono":
        # La pasarela confirmará después por POST /webhooks/payment.
        pago = pagos_repo.update_resultado(conn, pago["id_pago"], estado="pendiente", referencia_pasarela=resultado.referencia)
        return _to_out(conn, pago), False

    pago = pagos_repo.update_resultado(
        conn,
        pago["id_pago"],
        estado="exitoso" if resultado.aprobado else "fallido",
        referencia_pasarela=resultado.referencia,
        codigo_respuesta=resultado.codigo_respuesta,
    )
    if resultado.aprobado:
        _tras_cobro_exitoso(conn, pago)
    return _to_out(conn, pago), False


def procesar_webhook(conn: connection, evento: PaymentWebhookIn) -> WebhookAck:
    pago = pagos_repo.find_for_update(
        conn,
        id_pago=evento.id_pago,
        referencia_pasarela=evento.referencia_pasarela,
        idempotency_key=evento.idempotency_key,
    )
    if pago is None:
        raise NotFoundError("Pago no encontrado para el evento recibido")
    if evento.monto is not None and evento.monto != pago["monto"]:
        raise UnprocessableError("El monto del evento no coincide con el pago")

    if pago["estado"] == evento.estado:
        # La pasarela puede reenviar el mismo evento: se confirma sin cambios.
        return WebhookAck(procesado=False, motivo="evento_duplicado", pago=_to_out(conn, pago))
    if evento.estado not in _TRANSICIONES[pago["estado"]]:
        raise ConflictError(f"Transición no permitida: {pago['estado']} -> {evento.estado}")

    if evento.estado == "exitoso":
        pension = matriculas_repo.get_pension(conn, pago["pension_id"], for_update=True)
        if pension["estado"] == "pagado":
            raise ConflictError("La pensión ya fue pagada por otro intento; considera reembolsar este pago")

    pago = pagos_repo.update_resultado(
        conn,
        pago["id_pago"],
        estado=evento.estado,
        codigo_respuesta=evento.codigo_respuesta,
    )
    if evento.estado == "exitoso":
        _tras_cobro_exitoso(conn, pago)
    return WebhookAck(procesado=True, pago=_to_out(conn, pago))


def historial(conn: connection, matricula_id: int, estado: str | None = None) -> PaymentHistoryOut:
    if matriculas_repo.get_matricula(conn, matricula_id) is None:
        raise NotFoundError(f"Matrícula {matricula_id} no existe")
    filas = pagos_repo.history_by_matricula(conn, matricula_id, estado)
    total = sum((f["monto"] for f in filas if f["estado"] == "exitoso"), Decimal("0"))
    return PaymentHistoryOut(
        matricula_id=matricula_id,
        total_pagado=total,
        pagos=[PaymentHistoryItem(**f) for f in filas],
    )

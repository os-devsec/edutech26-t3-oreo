"""Casos de uso de suscripciones (cobro automático mensual)."""

from datetime import date

from psycopg2.extensions import connection

from app.core.errors import ConflictError, NotFoundError, UnprocessableError
from app.modules.pasarela.gateway import PaymentGateway
from app.modules.pasarela.repositories import matriculas as matriculas_repo
from app.modules.pasarela.repositories import metodos_pago as metodos_repo
from app.modules.pasarela.repositories import suscripciones as suscripciones_repo
from app.modules.pasarela.schemas import MetodoPagoOut, SubscriptionCreate, SubscriptionOut
from app.modules.pasarela.services.fechas import proximo_dia_cobro

_CONTRATOS_CERRADOS = {"finalizado", "rescindido"}


def tarjeta_vigente(metodo: dict, fecha: date) -> bool:
    return metodo["estado"] == "activa" and (metodo["anio_expiracion"], metodo["mes_expiracion"]) >= (
        fecha.year,
        fecha.month,
    )


def _to_out(suscripcion: dict, metodo: dict) -> SubscriptionOut:
    return SubscriptionOut(
        id=suscripcion["id"],
        matricula_id=suscripcion["matricula_id"],
        metodo_pago=MetodoPagoOut.model_validate(metodo),
        dia_cobro=suscripcion["dia_cobro"],
        activo=suscripcion["activo"],
        max_reintentos=suscripcion["max_reintentos"],
        proximo_cobro=suscripcion["proximo_cobro"],
    )


def crear(conn: connection, gateway: PaymentGateway, data: SubscriptionCreate) -> tuple[SubscriptionOut, bool]:
    """Crea (o reactiva) la suscripción de una matrícula. Devuelve (suscripción, creada)."""
    matricula = matriculas_repo.get_matricula(conn, data.matricula_id)
    if matricula is None:
        raise NotFoundError(f"Matrícula {data.matricula_id} no existe")
    if matricula["estado_contrato"] in _CONTRATOS_CERRADOS:
        raise UnprocessableError(f"El contrato está {matricula['estado_contrato']}; no admite cobro automático")

    existente = suscripciones_repo.get_by_matricula(conn, data.matricula_id, for_update=True)
    if existente and existente["activo"]:
        raise ConflictError(f"La matrícula ya tiene la suscripción activa {existente['id']}")

    representante = matricula["representante_codigo"]
    if data.tarjeta is not None:
        tokenizada = gateway.tokenize(data.tarjeta)
        metodo = metodos_repo.create(
            conn,
            representante_codigo=representante,
            token=tokenizada.token,
            marca=tokenizada.marca,
            ultimos4=tokenizada.ultimos4,
            mes_expiracion=data.tarjeta.mes_expiracion,
            anio_expiracion=data.tarjeta.anio_expiracion,
            nombre_titular=data.tarjeta.nombre_titular,
        )
    else:
        metodo = metodos_repo.get(conn, data.metodo_pago_id)
        if metodo is None or metodo["representante_codigo"] != representante:
            raise NotFoundError(f"Método de pago {data.metodo_pago_id} no existe para este representante")
        if not tarjeta_vigente(metodo, date.today()):
            raise UnprocessableError("La tarjeta no está activa o ya venció")

    proximo = data.proximo_cobro or proximo_dia_cobro(data.dia_cobro, date.today())
    campos = dict(
        metodo_pago_id=metodo["id"],
        dia_cobro=data.dia_cobro,
        max_reintentos=data.max_reintentos,
        proximo_cobro=proximo,
    )
    if existente:
        suscripcion = suscripciones_repo.reactivate(conn, existente["id"], **campos)
        return _to_out(suscripcion, metodo), False

    suscripcion = suscripciones_repo.create(conn, matricula_id=data.matricula_id, **campos)
    return _to_out(suscripcion, metodo), True


def cancelar(conn: connection, suscripcion_id: int) -> SubscriptionOut:
    suscripcion = suscripciones_repo.get(conn, suscripcion_id, for_update=True)
    if suscripcion is None:
        raise NotFoundError(f"Suscripción {suscripcion_id} no existe")
    if suscripcion["activo"]:
        suscripcion = suscripciones_repo.set_activo(conn, suscripcion_id, False)
    metodo = metodos_repo.get(conn, suscripcion["metodo_pago_id"])
    return _to_out(suscripcion, metodo)


def pendientes(conn: connection, fecha: date) -> list[dict]:
    return suscripciones_repo.cobros_pendientes(conn, fecha)

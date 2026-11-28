"""Reglas de negocio para editar promesas de pago."""

from datetime import datetime, timezone
from decimal import Decimal

from fastapi import HTTPException, status
from sqlalchemy.orm import Session

from api.cobranza import repository
from api.cobranza.schemas import PromesaItem, PromesaUpdate
from shared.audit import registrar_auditoria
from shared.models import PromesaPago

CAMPOS_NO_NULOS = ("monto", "fecha_compromiso", "estado", "monto_abonado")


def _snapshot(promesa: PromesaPago) -> dict:
    return {
        "monto": promesa.monto,
        "fecha_compromiso": promesa.fecha_compromiso,
        "estado": promesa.estado,
        "monto_abonado": promesa.monto_abonado,
        "fecha_abono": promesa.fecha_abono,
    }


def actualizar_promesa(
    db: Session, promesa_id: int, payload: PromesaUpdate
) -> PromesaItem:
    promesa = db.get(PromesaPago, promesa_id)
    if not promesa:
        raise HTTPException(
            status_code=status.HTTP_404_NOT_FOUND,
            detail="Promesa de pago no encontrada",
        )

    if not payload.model_fields_set:
        raise HTTPException(
            status_code=status.HTTP_422_UNPROCESSABLE_ENTITY,
            detail="Debes enviar al menos un campo para actualizar",
        )

    antes = _snapshot(promesa)
    cambios = payload.model_dump(exclude_unset=True)

    for campo in CAMPOS_NO_NULOS:
        if campo in cambios and cambios[campo] is None:
            raise HTTPException(
                status_code=status.HTTP_422_UNPROCESSABLE_ENTITY,
                detail=f"El campo '{campo}' no puede ser nulo",
            )

    for campo, valor in cambios.items():
        setattr(promesa, campo, valor)

    if promesa.monto is None or Decimal(promesa.monto) <= 0:
        raise HTTPException(
            status_code=status.HTTP_422_UNPROCESSABLE_ENTITY,
            detail="El monto debe ser mayor a cero",
        )

    if promesa.monto_abonado is None:
        promesa.monto_abonado = Decimal("0")

    if Decimal(promesa.monto_abonado) < 0:
        raise HTTPException(
            status_code=status.HTTP_422_UNPROCESSABLE_ENTITY,
            detail="El monto abonado no puede ser negativo",
        )

    if Decimal(promesa.monto_abonado) > Decimal(promesa.monto):
        raise HTTPException(
            status_code=status.HTTP_422_UNPROCESSABLE_ENTITY,
            detail="El monto abonado no puede superar el monto de la promesa",
        )

    if Decimal(promesa.monto_abonado) > 0 and promesa.fecha_abono is None:
        raise HTTPException(
            status_code=status.HTTP_422_UNPROCESSABLE_ENTITY,
            detail="Si registras un abono, debes indicar la fecha de abono",
        )

    if promesa.estado == "cumplida":
        if Decimal(promesa.monto_abonado) != Decimal(promesa.monto):
            raise HTTPException(
                status_code=status.HTTP_422_UNPROCESSABLE_ENTITY,
                detail="Para marcar la promesa como cumplida, el abono debe cubrir el monto completo",
            )
        if promesa.fecha_abono is None:
            raise HTTPException(
                status_code=status.HTTP_422_UNPROCESSABLE_ENTITY,
                detail="Para marcar la promesa como cumplida, debes indicar la fecha de abono",
            )

    promesa.actualizado_en = datetime.now(timezone.utc)
    despues = _snapshot(promesa)

    registrar_auditoria(
        db,
        actor="usuario",
        accion="editar_promesa",
        entidad="promesa_pago",
        entidad_id=promesa.id,
        detalle={"antes": antes, "despues": despues},
    )

    db.commit()

    item = repository.obtener_promesa(db, promesa.id)
    if item is None:
        raise HTTPException(
            status_code=status.HTTP_500_INTERNAL_SERVER_ERROR,
            detail="No se pudo leer la promesa actualizada",
        )
    return item

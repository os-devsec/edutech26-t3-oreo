"""Registro de envíos de notificaciones (recordatorios, ofertas, etc.)."""

from datetime import datetime, timezone

from fastapi import HTTPException, status
from sqlalchemy import text
from sqlalchemy.orm import Session

from api.notificaciones.schemas import NotificacionCreate, NotificacionResponse
from shared.models import Notificacion


def crear_notificacion(
    db: Session, payload: NotificacionCreate
) -> NotificacionResponse:
    row = (
        db.execute(
            text(
                """
                SELECT e.representante_codigo
                FROM estudiante e
                JOIN pension p ON p.estudiante_codigo = e.codigo
                WHERE e.codigo = :estudiante_codigo
                  AND p.id = :pension_id
                """
            ),
            {
                "estudiante_codigo": payload.estudiante_codigo,
                "pension_id": payload.pension_id,
            },
        )
        .mappings()
        .first()
    )

    if not row:
        raise HTTPException(
            status_code=status.HTTP_404_NOT_FOUND,
            detail="No existe la pensión para el estudiante indicado",
        )

    representante_codigo = row["representante_codigo"]

    caso = (
        db.execute(
            text(
                """
                SELECT id
                FROM caso_permanencia
                WHERE representante_codigo = :representante_codigo
                  AND estado IN ('abierto', 'en_gestion')
                ORDER BY fecha_calculo DESC, id DESC
                LIMIT 1
                """
            ),
            {"representante_codigo": representante_codigo},
        )
        .mappings()
        .first()
    )

    notificacion = Notificacion(
        representante_codigo=representante_codigo,
        caso_id=int(caso["id"]) if caso else None,
        pension_id=payload.pension_id,
        canal=payload.canal,
        plantilla=payload.plantilla,
        estado=payload.estado,
        enviado_en=datetime.now(timezone.utc) if payload.estado == "enviado" else None,
    )

    db.add(notificacion)
    db.commit()
    db.refresh(notificacion)

    return NotificacionResponse(
        id=notificacion.id,
        representante_codigo=notificacion.representante_codigo,
        caso_id=notificacion.caso_id,
        pension_id=notificacion.pension_id,
        canal=notificacion.canal,
        plantilla=notificacion.plantilla,
        estado=notificacion.estado,
        enviado_en=notificacion.enviado_en,
    )

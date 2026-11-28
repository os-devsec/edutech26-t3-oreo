"""Registro de auditoría."""

from fastapi.encoders import jsonable_encoder
from sqlalchemy.orm import Session

from shared.models import Auditoria


def registrar_auditoria(
    db: Session,
    *,
    actor: str,
    accion: str,
    entidad: str,
    entidad_id: str | int,
    detalle: dict | None = None,
) -> None:
    """Agrega una fila de auditoría a la sesión actual (sin hacer commit)."""

    db.add(
        Auditoria(
            actor=actor,
            accion=accion,
            entidad=entidad,
            entidad_id=str(entidad_id),
            detalle=jsonable_encoder(detalle or {}),
        )
    )

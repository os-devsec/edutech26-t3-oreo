"""Esquemas del servicio de notificaciones."""

from datetime import datetime
from typing import Literal

from pydantic import BaseModel

CanalNotificacion = Literal["whatsapp", "correo"]
EstadoNotificacion = Literal["pendiente", "enviado", "fallido"]


class NotificacionCreate(BaseModel):
    pension_id: int
    estudiante_codigo: str
    canal: CanalNotificacion
    plantilla: str
    estado: EstadoNotificacion = "pendiente"


class NotificacionResponse(BaseModel):
    id: int
    representante_codigo: str
    caso_id: int | None
    pension_id: int | None
    canal: str
    plantilla: str
    estado: str
    enviado_en: datetime | None

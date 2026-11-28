"""Esquemas del servicio de cobranza."""

from datetime import date, datetime
from decimal import Decimal
from typing import Literal

from pydantic import BaseModel, Field

from shared.schemas import CasoInfo, EstudianteInfo, PensionInfo, RepresentanteInfo

EstadoPromesa = Literal["pendiente", "cumplida", "incumplida"]


class PromesaItem(BaseModel):
    id: int
    conversacion_id: int
    pension_id: int
    monto: float
    fecha_compromiso: date
    estado: EstadoPromesa
    monto_abonado: float
    fecha_abono: date | None = None
    actualizado_en: datetime
    caso_id: int
    conversacion_estado: str
    escalado_humano: bool
    incumplidas_caso: int
    pension: PensionInfo
    estudiante: EstudianteInfo
    representante: RepresentanteInfo
    caso: CasoInfo


class PromesaListResponse(BaseModel):
    items: list[PromesaItem]
    total: int
    page: int
    page_size: int


class PromesaUpdate(BaseModel):
    monto: Decimal | None = Field(default=None, gt=0)
    fecha_compromiso: date | None = None
    estado: EstadoPromesa | None = None
    monto_abonado: Decimal | None = Field(default=None, ge=0)
    fecha_abono: date | None = None


class PromesaResumen(BaseModel):
    pendientes: int
    cumplidas: int
    incumplidas: int
    escaladas: int
    monto_pendiente: float
    total: int

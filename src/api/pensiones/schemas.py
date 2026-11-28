"""Esquemas del servicio de pensiones."""

from datetime import date

from pydantic import BaseModel


class PensionPorVencer(BaseModel):
    pension_id: int
    estudiante_codigo: str
    nombre_estudiante: str
    nombre_representante: str
    telefono_representante: str
    mes: str
    valor: float
    fecha_vencimiento: date
    dias_para_vencimiento: int


class PensionesPorVencerResponse(BaseModel):
    pensiones: list[PensionPorVencer]

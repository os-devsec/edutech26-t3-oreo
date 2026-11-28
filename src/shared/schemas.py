"""Esquemas compartidos entre servicios."""

from datetime import date

from pydantic import BaseModel


class RepresentanteInfo(BaseModel):
    codigo: str
    nombre: str
    telefono: str
    correo: str | None = None


class EstudianteInfo(BaseModel):
    codigo: str
    nombre: str | None = None
    curso: str
    paralelo: str | None = None


class PensionInfo(BaseModel):
    id: int
    mes: str
    valor: float
    estado: str
    fecha_pago: date | None = None


class CasoInfo(BaseModel):
    id: int
    estado: str
    nivel: str
    escalado: bool = False

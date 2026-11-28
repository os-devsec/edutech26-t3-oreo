from datetime import date, datetime
from decimal import Decimal
from typing import Literal

from pydantic import BaseModel, ConfigDict, Field


class RiskFactors(BaseModel):
    modelo: str = "mvp-1"
    puntaje_pensiones: Decimal = Field(ge=0, le=50)
    puntaje_asistencia: Decimal = Field(ge=0, le=30)
    puntaje_notas: Decimal = Field(ge=0, le=20)
    meses_mora: int = Field(ge=0)
    cuotas_vencidas: int = Field(default=0, ge=0)
    monto_vencido: Decimal = Field(default=0, ge=0)
    pagos_tardios_90_dias: int = Field(ge=0)
    cambio_faltas_puntos_porcentuales: Decimal = Field(ge=-100, le=100)
    descenso_promedio: Decimal = Field(ge=0, le=10)


class DashboardSummaryOut(BaseModel):
    fecha_calculo: date | None
    fecha_datos: date | None = None
    total_familias: int = Field(ge=0)
    riesgo_alto: int = Field(ge=0)
    riesgo_medio: int = Field(ge=0)
    riesgo_bajo: int = Field(ge=0)
    casos_abiertos: int = Field(ge=0)


class RepresentanteResumen(BaseModel):
    codigo: str
    nombre: str | None = None
    telefono: str | None = None
    correo: str | None = None


class EstudianteResumen(BaseModel):
    codigo: str
    nombre: str | None = None
    curso: str | None = None
    paralelo: str | None = None
    estado: str | None = None


class CaseListItem(BaseModel):
    id: int
    representante_codigo: str
    representante: RepresentanteResumen
    estudiantes: list[str]
    estudiantes_detalle: list[EstudianteResumen] = Field(default_factory=list)
    cursos: list[str]
    fecha_calculo: date
    puntaje_riesgo: Decimal
    nivel: Literal["bajo", "medio", "alto"]
    estado: Literal["abierto", "en_gestion", "cerrado"]
    promesas_pendientes: int = Field(default=0, ge=0)
    factores: RiskFactors


class CaseListOut(BaseModel):
    total: int = Field(ge=0)
    items: list[CaseListItem]


class AuditItem(BaseModel):
    accion: Literal["calculado", "estado_actualizado"]
    estado_anterior: str | None
    estado_nuevo: str | None
    detalle: str | None
    creado_en: datetime


class CaseDetailOut(CaseListItem):
    auditoria: list[AuditItem]


class CaseStatusIn(BaseModel):
    model_config = ConfigDict(str_strip_whitespace=True, extra="forbid")
    estado: Literal["abierto", "en_gestion", "cerrado"]
    detalle: str = Field(min_length=3, max_length=500)


class RadarRunOut(BaseModel):
    fecha_calculo: date
    familias_calculadas: int = Field(ge=0)
    casos_alto: int = Field(ge=0)
    casos_medio: int = Field(ge=0)
    casos_bajo: int = Field(ge=0)
    casos_creados: int = Field(default=0, ge=0)
    casos_existentes: int = Field(default=0, ge=0)
    solo_nuevos: bool = False
    modelo: str = "mvp-1"

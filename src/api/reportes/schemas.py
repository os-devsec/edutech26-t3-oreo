"""Esquemas del servicio de reportes."""

from typing import Literal

from pydantic import BaseModel, Field, model_validator

TipoReporte = Literal["general", "individual"]


class ReporteRequest(BaseModel):
    tipo: TipoReporte
    representante_codigo: str | None = Field(
        default=None,
        pattern=r"^REP-[0-9]{3,}$",
        description="Obligatorio si tipo=individual: familia del reporte.",
    )

    @model_validator(mode="after")
    def _representante_si_individual(self) -> "ReporteRequest":
        if self.tipo == "individual" and not self.representante_codigo:
            raise ValueError("representante_codigo es obligatorio para el reporte individual")
        if self.tipo == "general":
            self.representante_codigo = None
        return self

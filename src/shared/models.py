"""Modelos ORM de las tablas usadas por la API de cobranza."""

from datetime import date, datetime, timezone
from decimal import Decimal

from sqlalchemy import Boolean, Date, DateTime, ForeignKey, Numeric, SmallInteger, String, func
from sqlalchemy.dialects.postgresql import JSONB
from sqlalchemy.orm import DeclarativeBase, Mapped, mapped_column


def _utcnow() -> datetime:
    return datetime.now(timezone.utc)


class Base(DeclarativeBase):
    pass


class Representante(Base):
    __tablename__ = "representante"

    codigo: Mapped[str] = mapped_column(String, primary_key=True)
    nombre: Mapped[str] = mapped_column(String, nullable=False)
    telefono: Mapped[str] = mapped_column(String, nullable=False)
    correo: Mapped[str | None] = mapped_column(String)


class Estudiante(Base):
    __tablename__ = "estudiante"

    codigo: Mapped[str] = mapped_column(String, primary_key=True)
    representante_codigo: Mapped[str] = mapped_column(
        String, ForeignKey("representante.codigo"), nullable=False
    )
    curso: Mapped[str] = mapped_column(String, nullable=False)
    paralelo: Mapped[str | None] = mapped_column(String(1))
    beca_porcentaje: Mapped[int] = mapped_column(SmallInteger, nullable=False, default=0)
    estado: Mapped[str] = mapped_column(String, nullable=False, default="activo")
    fecha_ingreso: Mapped[date] = mapped_column(Date, nullable=False, default=date.today)
    fecha_retiro: Mapped[date | None] = mapped_column(Date)
    motivo_retiro: Mapped[str | None] = mapped_column(String)
    # Columna agregada por la migración 001_cobranza.sql
    nombre: Mapped[str | None] = mapped_column(String)


class Pension(Base):
    __tablename__ = "pension"

    id: Mapped[int] = mapped_column(primary_key=True)
    estudiante_codigo: Mapped[str] = mapped_column(
        String, ForeignKey("estudiante.codigo"), nullable=False
    )
    mes: Mapped[str] = mapped_column(String(7), nullable=False)
    valor: Mapped[Decimal] = mapped_column(Numeric(10, 2), nullable=False)
    fecha_vencimiento: Mapped[date] = mapped_column(Date, nullable=False)
    estado: Mapped[str] = mapped_column(String, nullable=False, default="por_vencer")
    fecha_pago: Mapped[date | None] = mapped_column(Date)


class CasoPermanencia(Base):
    __tablename__ = "caso_permanencia"

    id: Mapped[int] = mapped_column(primary_key=True)
    representante_codigo: Mapped[str] = mapped_column(
        String, ForeignKey("representante.codigo"), nullable=False
    )
    fecha_calculo: Mapped[date] = mapped_column(Date, nullable=False, default=date.today)
    puntaje_riesgo: Mapped[Decimal] = mapped_column(Numeric, nullable=False)
    nivel: Mapped[str] = mapped_column(String, nullable=False)
    factores: Mapped[dict] = mapped_column(JSONB, nullable=False, default=dict)
    estado: Mapped[str] = mapped_column(String, nullable=False, default="abierto")
    resultado: Mapped[str | None] = mapped_column(String)


class ConversacionCobranza(Base):
    __tablename__ = "conversacion_cobranza"

    id: Mapped[int] = mapped_column(primary_key=True)
    caso_id: Mapped[int] = mapped_column(
        ForeignKey("caso_permanencia.id"), nullable=False
    )
    # Columna agregada por la migración 001_cobranza.sql
    pension_id: Mapped[int | None] = mapped_column(ForeignKey("pension.id"))
    canal: Mapped[str] = mapped_column(String, nullable=False)
    inicio: Mapped[datetime] = mapped_column(
        DateTime(timezone=True), nullable=False, default=_utcnow, server_default=func.now()
    )
    estado: Mapped[str] = mapped_column(String, nullable=False, default="iniciada")
    resumen_ia: Mapped[str | None] = mapped_column(String)
    escalado_humano: Mapped[bool] = mapped_column(Boolean, nullable=False, default=False)


class PromesaPago(Base):
    __tablename__ = "promesa_pago"

    id: Mapped[int] = mapped_column(primary_key=True)
    conversacion_id: Mapped[int] = mapped_column(
        ForeignKey("conversacion_cobranza.id"), nullable=False
    )
    pension_id: Mapped[int] = mapped_column(ForeignKey("pension.id"), nullable=False)
    monto: Mapped[Decimal] = mapped_column(Numeric(10, 2), nullable=False)
    fecha_compromiso: Mapped[date] = mapped_column(Date, nullable=False)
    estado: Mapped[str] = mapped_column(String, nullable=False, default="pendiente")
    # Columnas agregadas por la migración 001_cobranza.sql
    monto_abonado: Mapped[Decimal] = mapped_column(
        Numeric(10, 2), nullable=False, default=Decimal("0"), server_default="0"
    )
    fecha_abono: Mapped[date | None] = mapped_column(Date)
    actualizado_en: Mapped[datetime] = mapped_column(
        DateTime(timezone=True), nullable=False, default=_utcnow, server_default=func.now()
    )


class Notificacion(Base):
    __tablename__ = "notificacion"

    id: Mapped[int] = mapped_column(primary_key=True)
    representante_codigo: Mapped[str] = mapped_column(
        String, ForeignKey("representante.codigo"), nullable=False
    )
    caso_id: Mapped[int | None] = mapped_column(ForeignKey("caso_permanencia.id"))
    # Columna agregada por la migración 001_cobranza.sql
    pension_id: Mapped[int | None] = mapped_column(ForeignKey("pension.id"))
    canal: Mapped[str] = mapped_column(String, nullable=False)
    plantilla: Mapped[str] = mapped_column(String, nullable=False)
    estado: Mapped[str] = mapped_column(String, nullable=False, default="pendiente")
    enviado_en: Mapped[datetime | None] = mapped_column(DateTime(timezone=True))


class Auditoria(Base):
    __tablename__ = "auditoria"

    id: Mapped[int] = mapped_column(primary_key=True)
    actor: Mapped[str] = mapped_column(String, nullable=False)
    accion: Mapped[str] = mapped_column(String, nullable=False)
    entidad: Mapped[str] = mapped_column(String, nullable=False)
    entidad_id: Mapped[str] = mapped_column(String, nullable=False)
    detalle: Mapped[dict] = mapped_column(JSONB, nullable=False, default=dict)
    creado_en: Mapped[datetime] = mapped_column(
        DateTime(timezone=True), nullable=False, default=_utcnow, server_default=func.now()
    )

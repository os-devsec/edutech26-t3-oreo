"""Esquemas Pydantic (entrada/salida) del módulo de pasarela.

Los datos de tarjeta solo existen en `TarjetaIn`, en memoria, el tiempo justo
para tokenizarlos. Número y CVV son `SecretStr` para que no aparezcan en logs,
reprs ni respuestas, y nunca se guardan en la base.
"""

from datetime import date, datetime
from decimal import Decimal
from typing import Literal

from pydantic import BaseModel, ConfigDict, Field, SecretStr, field_validator, model_validator

EstadoPago = Literal["pendiente", "exitoso", "fallido", "reembolsado"]
CanalTarjeta = Literal["tarjeta_automatico", "tarjeta_manual"]


def _luhn_ok(numero: str) -> bool:
    total = 0
    for i, ch in enumerate(reversed(numero)):
        d = int(ch)
        if i % 2 == 1:
            d *= 2
            if d > 9:
                d -= 9
        total += d
    return total % 10 == 0


# ---------------------------------------------------------------------------
# Métodos de pago
# ---------------------------------------------------------------------------
class TarjetaIn(BaseModel):
    numero: SecretStr = Field(description="PAN de 12 a 19 dígitos. Solo se usa para tokenizar.")
    cvv: SecretStr = Field(description="Se valida y se descarta. Nunca se guarda.")
    mes_expiracion: int = Field(ge=1, le=12)
    anio_expiracion: int = Field(ge=2020, le=2100)
    nombre_titular: str = Field(min_length=2, max_length=120)

    @field_validator("numero")
    @classmethod
    def _validar_numero(cls, v: SecretStr) -> SecretStr:
        digits = v.get_secret_value().replace(" ", "").replace("-", "")
        if not digits.isdigit() or not 12 <= len(digits) <= 19 or not _luhn_ok(digits):
            raise ValueError("número de tarjeta inválido")
        return SecretStr(digits)

    @field_validator("cvv")
    @classmethod
    def _validar_cvv(cls, v: SecretStr) -> SecretStr:
        raw = v.get_secret_value()
        if not raw.isdigit() or len(raw) not in (3, 4):
            raise ValueError("CVV inválido")
        return v

    @model_validator(mode="after")
    def _no_vencida(self) -> "TarjetaIn":
        hoy = date.today()
        if (self.anio_expiracion, self.mes_expiracion) < (hoy.year, hoy.month):
            raise ValueError("la tarjeta está vencida")
        return self


class MetodoPagoOut(BaseModel):
    model_config = ConfigDict(from_attributes=True)

    id: int
    marca: str
    ultimos4: str
    mes_expiracion: int
    anio_expiracion: int
    estado: str


# ---------------------------------------------------------------------------
# Suscripciones (cobro_automatico)
# ---------------------------------------------------------------------------
class SubscriptionCreate(BaseModel):
    matricula_id: int
    metodo_pago_id: int | None = Field(default=None, description="Tarjeta ya tokenizada del representante.")
    tarjeta: TarjetaIn | None = Field(default=None, description="Tarjeta nueva; se tokeniza en la pasarela.")
    consentimiento: bool = Field(
        default=False, description="Autorización expresa de débito automático. Obligatoria con tarjeta nueva."
    )
    dia_cobro: int = Field(default=1, ge=1, le=28)
    max_reintentos: int = Field(default=3, ge=1, le=10)
    proximo_cobro: date | None = Field(default=None, description="Por defecto, el próximo `dia_cobro`.")

    @model_validator(mode="after")
    def _un_metodo(self) -> "SubscriptionCreate":
        if (self.metodo_pago_id is None) == (self.tarjeta is None):
            raise ValueError("envía exactamente uno: metodo_pago_id o tarjeta")
        if self.tarjeta is not None and not self.consentimiento:
            raise ValueError("se requiere consentimiento=true para registrar una tarjeta")
        return self


class SubscriptionOut(BaseModel):
    id: int
    matricula_id: int
    metodo_pago: MetodoPagoOut
    dia_cobro: int
    activo: bool
    max_reintentos: int
    proximo_cobro: date


class CobroPendienteOut(BaseModel):
    """Fila de `cobros_pendientes()`. El token de la pasarela no se expone."""

    pension_id: int
    matricula_id: int
    representante_codigo: str
    metodo_pago_id: int
    monto: Decimal
    nro_intento: int
    idempotency_key: str


# ---------------------------------------------------------------------------
# Pagos
# ---------------------------------------------------------------------------
class PaymentSimulate(BaseModel):
    pension_id: int
    metodo_pago_id: int | None = Field(
        default=None, description="Si se omite, se usa la tarjeta de la suscripción de la matrícula."
    )
    monto: Decimal | None = Field(default=None, gt=0, max_digits=10, decimal_places=2)
    canal: CanalTarjeta = "tarjeta_automatico"
    nro_intento: int | None = Field(default=None, ge=1)
    idempotency_key: str | None = Field(default=None, min_length=8, max_length=120)
    modo: Literal["sincrono", "asincrono"] = Field(
        default="sincrono",
        description="asincrono deja el pago en 'pendiente' hasta que llegue POST /webhooks/payment.",
    )
    resultado_forzado: Literal["exitoso", "fallido"] | None = Field(
        default=None, description="Solo demo: fuerza la respuesta del simulador."
    )


class PaymentOut(BaseModel):
    id_pago: int
    pension_id: int
    metodo_pago_id: int | None
    monto: Decimal
    fecha_pago: datetime
    estado: EstadoPago
    canal: str
    referencia_pasarela: str | None
    codigo_respuesta: str | None
    nro_intento: int
    idempotency_key: str
    pension_estado: str | None = None


class PaymentHistoryItem(BaseModel):
    id_pago: int
    pension_id: int
    mes: str
    monto: Decimal
    fecha_pago: datetime
    estado: EstadoPago
    canal: str
    nro_intento: int
    codigo_respuesta: str | None
    referencia_pasarela: str | None
    tarjeta_marca: str | None
    tarjeta_ultimos4: str | None


class PaymentHistoryOut(BaseModel):
    matricula_id: int
    total_pagado: Decimal
    pagos: list[PaymentHistoryItem]


# ---------------------------------------------------------------------------
# Webhooks
# ---------------------------------------------------------------------------
class PaymentWebhookIn(BaseModel):
    """Confirmación enviada por la pasarela (o reenviada por n8n).

    Identifica el pago por `referencia_pasarela`, `idempotency_key` o `id_pago`.
    """

    evento: str = Field(default="payment.updated", max_length=60)
    referencia_pasarela: str | None = Field(default=None, max_length=80)
    idempotency_key: str | None = Field(default=None, max_length=120)
    id_pago: int | None = None
    estado: Literal["exitoso", "fallido", "reembolsado"]
    codigo_respuesta: str | None = Field(default=None, max_length=40)
    monto: Decimal | None = Field(default=None, gt=0)

    @model_validator(mode="after")
    def _identificador(self) -> "PaymentWebhookIn":
        if not (self.referencia_pasarela or self.idempotency_key or self.id_pago):
            raise ValueError("falta referencia_pasarela, idempotency_key o id_pago")
        return self


class WebhookAck(BaseModel):
    recibido: bool = True
    procesado: bool
    motivo: str | None = None
    pago: PaymentOut

"""Adaptador de la pasarela de pagos.

`PaymentGateway` es el contrato que debe cumplir cualquier proveedor real
(PayPhone, Kushki, Datafast...). `MockGateway` lo simula para la demo:

  * Tokeniza la tarjeta y devuelve solo token, marca y últimos 4.
  * Aprueba todos los cobros salvo tarjetas de prueba que terminan en:
      0002 -> fondos_insuficientes
      0069 -> tarjeta_expirada
      0119 -> error_procesador
"""

import secrets
from dataclasses import dataclass
from decimal import Decimal
from functools import lru_cache
from typing import Protocol

from app.core.config import get_settings
from app.modules.pasarela.schemas import TarjetaIn


@dataclass(frozen=True)
class TokenizedCard:
    token: str
    marca: str
    ultimos4: str


@dataclass(frozen=True)
class ChargeRequest:
    token: str
    ultimos4: str
    monto: Decimal
    idempotency_key: str
    forzar: str | None = None


@dataclass(frozen=True)
class ChargeResult:
    aprobado: bool
    referencia: str
    codigo_respuesta: str | None


class PaymentGateway(Protocol):
    def tokenize(self, tarjeta: TarjetaIn) -> TokenizedCard: ...

    def charge(self, request: ChargeRequest) -> ChargeResult: ...


def detectar_marca(numero: str) -> str:
    if numero.startswith("4"):
        return "visa"
    if numero[:2] in {"34", "37"}:
        return "amex"
    if numero[:2] in {"36", "38"} or numero[:3] in {"300", "301", "302", "303", "304", "305"}:
        return "diners"
    if numero.startswith("6011") or numero.startswith("65") or numero[:3] in {"644", "645", "646", "647", "648", "649"}:
        return "discover"
    if 51 <= int(numero[:2]) <= 55 or 2221 <= int(numero[:4]) <= 2720:
        return "mastercard"
    raise ValueError("marca de tarjeta no soportada")


class MockGateway:
    _RECHAZOS = {
        "0002": "fondos_insuficientes",
        "0069": "tarjeta_expirada",
        "0119": "error_procesador",
    }

    def tokenize(self, tarjeta: TarjetaIn) -> TokenizedCard:
        numero = tarjeta.numero.get_secret_value()
        # El CVV solo se habría enviado al proveedor real; aquí se descarta.
        return TokenizedCard(
            token=f"tok_sim_{secrets.token_hex(16)}",
            marca=detectar_marca(numero),
            ultimos4=numero[-4:],
        )

    def charge(self, request: ChargeRequest) -> ChargeResult:
        referencia = f"txn_sim_{secrets.token_hex(12)}"
        if request.forzar == "exitoso":
            return ChargeResult(True, referencia, "aprobado")
        if request.forzar == "fallido":
            return ChargeResult(False, referencia, "rechazo_simulado")
        motivo = self._RECHAZOS.get(request.ultimos4)
        if motivo:
            return ChargeResult(False, referencia, motivo)
        return ChargeResult(True, referencia, "aprobado")


@lru_cache
def get_gateway() -> PaymentGateway:
    provider = get_settings().payment_provider
    if provider == "mock":
        return MockGateway()
    raise NotImplementedError(f"Proveedor de pagos '{provider}' aún no implementado")

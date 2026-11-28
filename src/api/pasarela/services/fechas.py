"""Cálculo de fechas de cobro."""

from datetime import date


def proximo_dia_cobro(dia_cobro: int, desde: date) -> date:
    """Primera fecha >= `desde` que cae en `dia_cobro` (1..28, existe en todos los meses)."""
    candidato = desde.replace(day=dia_cobro)
    if candidato >= desde:
        return candidato
    return _sumar_mes(candidato)


def cobro_del_mes_siguiente(mes: str, dia_cobro: int) -> date:
    """Para una pensión 'AAAA-MM', fecha de cobro del mes siguiente."""
    anio, m = (int(x) for x in mes.split("-"))
    return _sumar_mes(date(anio, m, dia_cobro))


def _sumar_mes(d: date) -> date:
    if d.month == 12:
        return d.replace(year=d.year + 1, month=1)
    return d.replace(month=d.month + 1)

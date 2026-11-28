"""Registro de módulos de la API.

Cada módulo es un paquete en `app/modules/<nombre>/` que expone una lista
`routers`. Para agregar uno nuevo (matrículas, contratos, chat...), créalo con
la misma estructura y súmalo a `MODULES`.
"""

from app.modules import pasarela

MODULES = [pasarela]

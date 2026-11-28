"""Registro de módulos de la API.

Cada módulo es un paquete en `api/<nombre>/` con sus routers, schemas,
services y repositories. `main.py` monta los routers de todos los módulos en
una sola app FastAPI. Lo compartido (BD, config, errores, seguridad) vive en
`shared/`.

Módulos activos: cobranza, pensiones, notificaciones y radar_permanencia.
"""

MODULES: list[str] = [
    "cobranza",
    "notificaciones",
    "pensiones",
    "radar_permanencia",
]

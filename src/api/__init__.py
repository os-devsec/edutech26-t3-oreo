"""Registro de módulos de la API.

Cada módulo es un paquete en `api/<nombre>/` con solo su propio servicio
(routers, schemas, services, repositories) y expone una lista `routers`.
Lo compartido (BD, config, errores, seguridad) vive en `shared/` y los
adaptadores externos en `integrations/`. Para agregar un módulo nuevo
(matrículas, contratos, chat...), créalo así y súmalo a `MODULES`; `main.py`
lo monta automáticamente.
"""

from api import pasarela

MODULES = [pasarela]

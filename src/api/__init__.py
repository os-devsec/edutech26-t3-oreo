"""Registro de módulos de la API.

Cada módulo es un paquete en `api/<nombre>/` con solo su propio servicio
(routers, schemas, services, repositories) y expone una lista `routers`.
Lo compartido (BD, config, errores, seguridad) vive en `shared/` y los
adaptadores externos en `integrations/`.

Estado actual: el módulo `permanencia` (radar, cobranza, becas) todavía no
está implementado. Cuando exista, se agrega aquí y `main.py` lo monta solo.
"""

MODULES: list = []

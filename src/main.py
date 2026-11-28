"""Punto de entrada de la API modular de Colegio 360.

Un solo FastAPI levanta todos los servicios: cobranza, pensiones,
notificaciones, radar de permanencia y reportes. Cada servicio vive en su carpeta dentro
de `api/` y comparte config, BD, errores y seguridad desde `shared/`.
"""

import logging
from contextlib import asynccontextmanager

from fastapi import Depends, FastAPI, HTTPException
from fastapi.middleware.cors import CORSMiddleware
from sqlalchemy import text
from sqlalchemy.orm import Session

from api.cobranza.router import router as cobranza_router
from api.notificaciones.router import router as notificaciones_router
from api.pensiones.router import router as pensiones_router
from api.radar_permanencia.routers.radar import router as radar_router
from api.reportes.router import router as reportes_router
from shared.config import get_settings
from shared.db import engine, get_db
from shared.errors import register_error_handlers

settings = get_settings()

logging.basicConfig(
    level=logging.INFO,
    format="%(asctime)s %(levelname)s %(name)s %(message)s",
)
logger = logging.getLogger("colegio360")


@asynccontextmanager
async def lifespan(app: FastAPI):
    with engine.connect() as conn:
        conn.execute(text("SELECT 1"))
    logger.info("Conexión a base de datos verificada")
    yield


app = FastAPI(
    title=settings.app_name,
    version="0.1.0",
    description="API de cobranza, promesas de pago y radar de permanencia",
    lifespan=lifespan,
)

app.add_middleware(
    CORSMiddleware,
    allow_origins=settings.cors_origin_list,
    allow_credentials=False,
    allow_methods=["*"],
    allow_headers=["*"],
    # El front lee el nombre del PDF de este header al descargar reportes.
    expose_headers=["Content-Disposition"],
)

register_error_handlers(app)

app.include_router(cobranza_router, prefix="/api")
app.include_router(pensiones_router, prefix="/api")
app.include_router(notificaciones_router, prefix="/api")
app.include_router(reportes_router, prefix="/api")
app.include_router(radar_router)


@app.get("/health", tags=["health"])
def health() -> dict:
    return {"status": "ok", "env": settings.app_env}


@app.get("/ready", tags=["health"])
def ready(db: Session = Depends(get_db)) -> dict:
    """Comprueba que las tablas que usan los servicios estén disponibles."""

    tablas = db.execute(
        text(
            """
            SELECT
                to_regclass('public.caso_permanencia') IS NOT NULL AS casos,
                to_regclass('public.promesa_pago') IS NOT NULL AS promesas,
                to_regclass('public.estudiante') IS NOT NULL AS estudiantes,
                to_regclass('public.pension') IS NOT NULL AS pensiones,
                to_regclass('public.asistencia') IS NOT NULL AS asistencia,
                to_regclass('public.nota') IS NOT NULL AS notas
            """
        )
    ).mappings().one()

    if not all(tablas.values()):
        raise HTTPException(
            status_code=503,
            detail="Faltan tablas del esquema escolar requerido",
        )
    return {"estado": "listo", "base_datos": "conectada"}

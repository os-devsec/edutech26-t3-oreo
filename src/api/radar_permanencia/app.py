"""App independiente para la API del Radar de Permanencia.

Desde src/: python -m uvicorn api.radar_permanencia.app:app --reload --port 8001
Swagger: http://127.0.0.1:8001/docs
"""

import logging
from contextlib import asynccontextmanager

from fastapi import Depends, FastAPI, HTTPException, Request
from fastapi.middleware.cors import CORSMiddleware
from fastapi.responses import JSONResponse
from sqlalchemy import text
from sqlalchemy.exc import IntegrityError, OperationalError, ProgrammingError, SQLAlchemyError
from sqlalchemy.orm import Session

from api.radar_permanencia.db import engine, get_session
from shared.errors import register_error_handlers
from api.radar_permanencia.routers import routers

logger = logging.getLogger(__name__)


@asynccontextmanager
async def lifespan(_: FastAPI):
    yield
    engine.dispose()


app = FastAPI(title="Radar de Permanencia · EduPay", version="0.1.0", lifespan=lifespan)
app.add_middleware(
    CORSMiddleware,
    allow_origins=["http://localhost:5173", "http://127.0.0.1:5173"],
    allow_methods=["GET", "POST", "PATCH", "OPTIONS"],
    allow_headers=["Authorization", "Content-Type"],
)
register_error_handlers(app)


@app.exception_handler(SQLAlchemyError)
async def database_error(_: Request, exc: SQLAlchemyError) -> JSONResponse:
    if isinstance(exc, IntegrityError):
        constraint = getattr(getattr(exc.orig, "diag", None), "constraint_name", None)
        logger.warning("Radar database integrity error: %s", constraint or "constraint")
        return JSONResponse(
            status_code=409,
            content={"error": "integridad", "detalle": "La operación no cumple una regla de integridad."},
        )
    if isinstance(exc, OperationalError):
        logger.error("Radar database connection failed: %s", type(exc).__name__)
        return JSONResponse(
            status_code=503,
            content={
                "error": "conexion_bd",
                "detalle": "No se pudo conectar a PostgreSQL. Configura DATABASE_URL en el .env de la raíz del repositorio.",
            },
        )
    if isinstance(exc, ProgrammingError):
        logger.error("Radar database schema query failed: %s", type(exc).__name__)
        return JSONResponse(
            status_code=503,
            content={
                "error": "esquema_bd",
                "detalle": "PostgreSQL respondió, pero falta la migración del Radar o el esquema escolar no coincide.",
            },
        )
    logger.error("Radar database operation failed: %s", type(exc).__name__)
    return JSONResponse(
        status_code=503,
        content={
            "error": "base_datos_no_disponible",
            "detalle": "No se pudo completar la consulta. Verifica la conexión y la migración del Radar.",
        },
    )

for router in routers:
    app.include_router(router)


@app.get("/health", tags=["sistema"])
def health() -> dict[str, str]:
    return {"estado": "ok", "servicio": "radar-permanencia"}


@app.get("/ready", tags=["sistema"])
def readiness(session: Session = Depends(get_session)) -> dict[str, str]:
    tables = session.execute(text("""
        SELECT to_regclass('public.caso_permanencia') IS NOT NULL AS casos,
               to_regclass('public.auditoria') IS NOT NULL AS auditoria,
               to_regclass('public.estudiante') IS NOT NULL AS estudiantes,
               to_regclass('public.pension') IS NOT NULL AS pensiones,
               to_regclass('public.asistencia') IS NOT NULL AS asistencia,
               to_regclass('public.nota') IS NOT NULL AS notas
    """)).mappings().one()
    if not all(tables.values()):
        raise HTTPException(
            status_code=503,
            detail="La conexión funciona, pero faltan tablas del esquema escolar requerido.",
        )
    return {"estado": "listo", "base_datos": "conectada"}

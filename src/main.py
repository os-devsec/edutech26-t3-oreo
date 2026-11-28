"""Punto de entrada de la API modular de Colegio 360."""

import logging
from contextlib import asynccontextmanager

from fastapi import FastAPI
from fastapi.middleware.cors import CORSMiddleware
from sqlalchemy import text

from api.cobranza.router import router as cobranza_router
from api.notificaciones.router import router as notificaciones_router
from api.pensiones.router import router as pensiones_router
from shared.config import get_settings
from shared.db import engine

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
    description="API de cobranza y promesas de pago de Colegio 360",
    lifespan=lifespan,
)

app.add_middleware(
    CORSMiddleware,
    allow_origins=settings.cors_origin_list,
    allow_credentials=False,
    allow_methods=["*"],
    allow_headers=["*"],
)

app.include_router(cobranza_router, prefix="/api")
app.include_router(pensiones_router, prefix="/api")
app.include_router(notificaciones_router, prefix="/api")


@app.get("/health", tags=["health"])
def health() -> dict:
    return {"status": "ok", "env": settings.app_env}

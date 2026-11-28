"""Errores de dominio y sus manejadores HTTP.

Los servicios lanzan `AppError` (o sus subclases) y nunca devuelven respuestas
HTTP directamente. Los mensajes no deben incluir datos personales.
"""

import logging

import psycopg2
from fastapi import FastAPI, Request
from fastapi.responses import JSONResponse

logger = logging.getLogger(__name__)


class AppError(Exception):
    status_code = 400
    code = "error"

    def __init__(self, message: str, *, code: str | None = None):
        super().__init__(message)
        self.message = message
        if code:
            self.code = code


class NotFoundError(AppError):
    status_code = 404
    code = "no_encontrado"


class ConflictError(AppError):
    status_code = 409
    code = "conflicto"


class UnprocessableError(AppError):
    status_code = 422
    code = "regla_de_negocio"


class UnauthorizedError(AppError):
    status_code = 401
    code = "no_autorizado"


def register_error_handlers(app: FastAPI) -> None:
    @app.exception_handler(AppError)
    async def _app_error(_: Request, exc: AppError) -> JSONResponse:
        return JSONResponse(
            status_code=exc.status_code,
            content={"error": exc.code, "detalle": exc.message},
        )

    @app.exception_handler(psycopg2.IntegrityError)
    async def _integrity_error(_: Request, exc: psycopg2.IntegrityError) -> JSONResponse:
        # Solo se loguea el código SQLSTATE y la restricción, nunca los valores.
        constraint = getattr(getattr(exc, "diag", None), "constraint_name", None)
        logger.warning("IntegrityError %s en %s", exc.pgcode, constraint)
        return JSONResponse(
            status_code=409,
            content={"error": "integridad", "detalle": f"Restricción violada: {constraint or 'desconocida'}"},
        )

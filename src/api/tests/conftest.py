"""Pruebas de integración contra un PostgreSQL real.

Requiere TEST_DATABASE_URL apuntando a una base vacía, por ejemplo:
    docker compose up -d db
    TEST_DATABASE_URL=postgresql://postgres:postgres@localhost:5433/colegio_test pytest
Cada prueba recrea el esquema `public` desde db/01_esquema.sql.
"""

import os
from datetime import date
from pathlib import Path

import psycopg2
import pytest

TEST_DB = os.environ.get("TEST_DATABASE_URL")
if not TEST_DB:
    pytest.skip("TEST_DATABASE_URL no definido", allow_module_level=True)

os.environ["DATABASE_URL"] = TEST_DB
os.environ["APP_ENV"] = "development"
os.environ["INTERNAL_API_TOKEN"] = "token-de-prueba"
os.environ["PAYMENT_WEBHOOK_SECRET"] = "secreto-de-prueba"

from fastapi.testclient import TestClient  # noqa: E402

from app.core import db as core_db  # noqa: E402
from app.main import app  # noqa: E402

SCHEMA = (Path(__file__).resolve().parents[1] / "db" / "01_esquema.sql").read_text(encoding="utf-8")
MES_ACTUAL = date.today().strftime("%Y-%m")

SEED = f"""
INSERT INTO representante (codigo, nombre, telefono, cedula, nacionalidad, direccion, correo)
VALUES ('REP-001', 'Representante Demo', '0990000000', '0000000001', 'Ecuador', 'Calle 1', 'rep1@demo.test'),
       ('REP-002', 'Otro Representante', '0990000001', '0000000002', 'Ecuador', 'Calle 2', 'rep2@demo.test');
INSERT INTO estudiante (codigo, nombre, curso, paralelo, anio_nacimiento, genero, representante_codigo, fecha_ingreso)
VALUES ('EST-001', 'Estudiante Demo', '8vo EGB', 'A', 2013, 'F', 'REP-001', '2025-09-01');
INSERT INTO matricula (estudiante_codigo, representante_codigo, anio_lectivo, curso, paralelo,
                       valor_matricula, valor_pension_mensual, estado_contrato, fecha_firma)
VALUES ('EST-001', 'REP-001', '2026-2027', '8vo EGB', 'A', 250, 185, 'vigente', now());
INSERT INTO pension (matricula_id, mes, valor, fecha_vencimiento)
VALUES (1, '{MES_ACTUAL}', 185, date_trunc('month', CURRENT_DATE)::date + 9);
"""


@pytest.fixture()
def client():
    core_db.close_pool()
    conn = psycopg2.connect(TEST_DB)
    conn.autocommit = True
    with conn.cursor() as cur:
        cur.execute("DROP SCHEMA public CASCADE; CREATE SCHEMA public;")
        cur.execute(SCHEMA)
        cur.execute(SEED)
    conn.close()
    with TestClient(app, headers={"Authorization": "Bearer token-de-prueba"}) as c:
        yield c

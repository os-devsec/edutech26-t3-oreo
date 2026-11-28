"""Pruebas del endpoint de reportes sin base de datos ni n8n reales."""

import os

os.environ.setdefault("DATABASE_URL", "postgresql://u:p@localhost:5432/test")
os.environ["N8N_REPORT_WEBHOOK_URL"] = "http://n8n.test/webhook/reporte-radar"
os.environ["N8N_WEBHOOK_SECRET"] = "secreto-de-prueba"

import pytest  # noqa: E402
from fastapi.testclient import TestClient  # noqa: E402

from api.reportes import service  # noqa: E402
from integrations.n8n import N8nError, N8nFile, N8nTimeout  # noqa: E402
from main import app  # noqa: E402
from shared.config import get_settings  # noqa: E402
from shared.db import get_db  # noqa: E402

PDF = b"%PDF-1.7 demo"


class FakeSession:
    def __init__(self, representantes=("REP-006",)):
        self.representantes = set(representantes)
        self.added = []
        self.commits = 0

    def get(self, _model, codigo):
        return object() if codigo in self.representantes else None

    def add(self, obj):
        self.added.append(obj)

    def commit(self):
        self.commits += 1


@pytest.fixture()
def db():
    get_settings.cache_clear()
    session = FakeSession()
    app.dependency_overrides[get_db] = lambda: session
    yield session
    app.dependency_overrides.clear()


@pytest.fixture()
def client(db):
    # Sin `with`: no corre el lifespan, que verifica la base real.
    return TestClient(app)


@pytest.fixture()
def n8n(monkeypatch):
    calls = []

    def fake(url, payload, *, secret, timeout):
        calls.append({"url": url, "payload": payload, "secret": secret})
        return N8nFile(PDF, "application/pdf", 'attachment; filename="reporte-REP-006-2026-11-28.pdf"')

    monkeypatch.setattr(service, "solicitar_archivo", fake)
    return calls


def test_reporte_individual_devuelve_pdf(client, db, n8n):
    r = client.post("/api/reportes", json={"tipo": "individual", "representante_codigo": "REP-006"})
    assert r.status_code == 200
    assert r.content == PDF
    assert r.headers["content-type"] == "application/pdf"
    assert r.headers["content-disposition"] == 'attachment; filename="reporte-REP-006-2026-11-28.pdf"'
    assert n8n[0]["payload"]["tipo"] == "individual"
    assert n8n[0]["payload"]["representante_codigo"] == "REP-006"
    assert n8n[0]["secret"] == "secreto-de-prueba"
    assert db.added and db.commits == 1  # auditoría


def test_reporte_general_ignora_representante(client, n8n):
    r = client.post("/api/reportes", json={"tipo": "general", "representante_codigo": "REP-006"})
    assert r.status_code == 200
    assert n8n[0]["payload"]["representante_codigo"] is None


def test_individual_requiere_representante_existente(client, n8n):
    assert client.post("/api/reportes", json={"tipo": "individual"}).status_code == 422
    assert client.post("/api/reportes", json={"tipo": "individual", "representante_codigo": "x"}).status_code == 422
    r = client.post("/api/reportes", json={"tipo": "individual", "representante_codigo": "REP-999"})
    assert r.status_code == 404
    assert n8n == []  # no se llamó a n8n


@pytest.mark.parametrize(
    "error, status",
    [(N8nTimeout("lento"), 504), (N8nError("falló"), 502)],
)
def test_errores_de_n8n(client, monkeypatch, error, status):
    def fake(*_a, **_k):
        raise error

    monkeypatch.setattr(service, "solicitar_archivo", fake)
    r = client.post("/api/reportes", json={"tipo": "general"})
    assert r.status_code == status
    assert isinstance(r.json()["detail"], str)


def test_respuesta_que_no_es_pdf(client, monkeypatch):
    monkeypatch.setattr(service, "solicitar_archivo", lambda *_a, **_k: N8nFile(b"<html>", "text/html", None))
    assert client.post("/api/reportes", json={"tipo": "general"}).status_code == 502


def test_sin_webhook_configurado(client, monkeypatch, n8n):
    monkeypatch.setenv("N8N_REPORT_WEBHOOK_URL", "")
    get_settings.cache_clear()
    assert client.post("/api/reportes", json={"tipo": "general"}).status_code == 503
    get_settings.cache_clear()


def test_cors_expone_content_disposition(client, n8n):
    r = client.post("/api/reportes", json={"tipo": "general"}, headers={"Origin": "http://localhost:5173"})
    assert "content-disposition" in r.headers.get("access-control-expose-headers", "").lower()

# `src/api` · Módulos de la API (FastAPI)

Aquí vive **solo** el código propio de cada servicio. Todo lo compartido está fuera:

```text
src/
├── main.py              # app FastAPI única: monta los routers de todos los módulos
├── shared/              # disponible para todas las APIs
│   ├── config.py        # Settings (lee el .env de la raíz)
│   ├── db.py            # pool PostgreSQL + get_db (1 transacción por request)
│   ├── errors.py        # AppError, NotFound, Conflict... y sus manejadores
│   └── security.py      # Bearer interno para n8n
├── integrations/        # WhatsApp, LLM y PDF
├── api/
│   ├── __init__.py      # MODULES = [] (permanencia: pendiente)
│   └── permanencia/     # radar, cobranza y becas (pendiente)
│       ├── routers/     # solo HTTP
│       ├── schemas.py   # Pydantic de entrada/salida
│       ├── services/    # casos de uso y reglas de negocio
│       └── repositories/# SQL por tabla
├── db/                  # esquema SQL (pendiente)
└── tests/
```

**Estado actual:** `MODULES = []`. La app responde `GET /health` y nada más. El módulo `permanencia` se agrega cuando exista su código.

**Nuevo módulo:** crea `api/<nombre>/` con `routers/`, `schemas.py`, `services/` y `repositories/`, expón `routers = [...]` en su `__init__.py` y agrégalo a `MODULES` en `api/__init__.py`. Usa `shared.db.get_db`, `shared.errors` y `shared.security`; no copies esa lógica dentro del módulo.

Regla de capas: `routers` → `services` → `repositories`. Los routers no tienen SQL y los repositorios no tienen reglas de negocio.

---

## Cómo correrla

```bash
cd src
python -m venv .venv
.venv\Scripts\activate          # Linux/macOS: source .venv/bin/activate
pip install -r requirements.txt
uvicorn main:app --reload --port 8000
```

Documentación interactiva: http://localhost:8000/docs

Variables en el `.env` de la raíz: `DATABASE_URL`, `INTERNAL_API_TOKEN`, `APP_ENV`. Con `APP_ENV=development` y el token vacío, la API no exige credenciales (solo para la demo local).

---

## Endpoints previstos del módulo `permanencia`

| Método | Endpoint | Quién | Qué hace |
| --- | --- | --- | --- |
| POST | `/api/radar/ejecutar` | n8n 05 | Recalcula y hace upsert de casos desde `v_riesgo_permanencia` |
| GET | `/api/casos` | admin | Lista priorizada con filtros `nivel`, `estado`, `con_mora` |
| GET | `/api/casos/{id}` | admin | Expediente completo de la familia |
| POST | `/api/casos/{id}/conversaciones` | n8n 06 | Abre conversación y registra la oferta |
| POST | `/api/conversaciones/{id}/respuestas` | n8n 06 | Crea promesas según la intención |
| POST | `/api/promesas/{id}/cumplir` | admin/n8n | Confirma abono; cierra la pensión si cubre el valor |
| POST | `/api/promesas/{id}/incumplir` | n8n | Escala a humano tras 2 incumplimientos |
| POST | `/api/pensiones/{id}/pago` | admin | Pago total manual |
| POST | `/api/casos/{id}/reporte` | admin | Genera propuesta y PDF |
| POST | `/api/propuestas/{id}/aprobar` | admin | Aplica beca, recalcula pensiones y notifica |
| POST | `/api/propuestas/{id}/rechazar` | admin | Cierra la propuesta |
| POST | `/api/casos/{id}/cerrar` | admin | Resultado: retenido, retirado o sin contacto |
| POST | `/api/notificaciones` | n8n | Registra el envío |
| GET/POST | `/api/representantes/{codigo}/consentimiento` | admin | Lee o registra consentimiento |
| GET | `/api/dashboard/metricas` | admin | Cartera, mora, casos, promesas y becas |

**Reglas duras** (en `services/cobranza.py`): máximo 2 promesas por pensión, suma ≤ deuda, prórroga ≤ 5 días, una conversación activa por caso, sin ofertas si hay promesa vigente.

**Consentimiento:** no hay columna en el modelo; se registra como evento en `AUDITORIA` (`accion='consentimiento_whatsapp'`, `detalle.otorgado`). Gana el último evento.

---

## Pruebas

```bash
docker run -d --name colegio-pg-test -e POSTGRES_PASSWORD=postgres -e POSTGRES_DB=colegio_test -p 5433:5432 postgres:16-alpine
cd src
TEST_DATABASE_URL=postgresql://postgres:postgres@localhost:5433/colegio_test python -m pytest
```

Cada prueba **borra y recrea** el esquema desde `db/01_esquema.sql`: usa siempre una base desechable, nunca la de Supabase. Las pruebas se escribirán junto con el módulo `permanencia`.

---

## Lo que ya no existe

Se eliminaron el módulo `pasarela`, el adaptador `integrations/pagos`, sus pruebas y los workflows `01`–`04`. No hay cobro con tarjeta, suscripciones, webhooks de pago, matrícula digital, contratos ni chatbot de padres. El dinero lo confirma administración; la conversación es de cobranza, no de FAQ.

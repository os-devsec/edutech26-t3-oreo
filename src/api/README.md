# `src/api` · Módulos de la API (FastAPI)

Aquí vive **solo** el código propio de cada servicio. Todo lo compartido está fuera:

```text
src/
├── main.py              # app FastAPI única: monta los routers de todos los módulos
├── shared/              # disponible para todas las APIs
│   ├── config.py        # Settings (lee el .env de la raíz)
│   ├── db.py            # pool PostgreSQL + get_db (1 transacción por request)
│   ├── errors.py        # AppError, NotFound, Conflict... y sus manejadores
│   └── security.py      # Bearer interno y firma de webhooks
├── integrations/
│   └── pagos/gateway.py # contrato de la pasarela + MockGateway
├── api/
│   ├── __init__.py      # MODULES = [pasarela, ...]
│   └── pasarela/        # solo el servicio de pagos
│       ├── routers/     # subscriptions.py, payments.py, webhooks.py (solo HTTP)
│       ├── schemas.py   # Pydantic de entrada/salida
│       ├── services/    # casos de uso y reglas de negocio
│       └── repositories/# SQL por tabla
├── web/                 # frontend (aparte)
├── db/01_esquema.sql    # esquema PostgreSQL
├── tests/               # pruebas de integración
├── docker-compose.yml   # PostgreSQL local con el esquema cargado
└── requirements.txt
```

**Nuevo módulo:** crea `api/<nombre>/` con `routers/`, `schemas.py`, `services/` y
`repositories/`, expón `routers = [...]` en su `__init__.py` y agrégalo a `MODULES` en
`api/__init__.py`. Usa `shared.db.get_db`, `shared.errors` y `shared.security`; no copies
esa lógica dentro del módulo.

Regla de capas: `routers` → `services` → `repositories`. Los routers no tienen SQL y los
repositorios no tienen reglas de negocio.

## Cómo correrla

```bash
cd src
docker compose up -d db          # opcional: PostgreSQL local; o usa DATABASE_URL del .env
python -m venv .venv && .venv/Scripts/activate   # Windows (Linux/Mac: source .venv/bin/activate)
pip install -r requirements.txt
uvicorn main:app --reload --port 8000
```

Documentación interactiva: http://localhost:8000/docs

Variables (en el `.env` de la raíz): `DATABASE_URL`, `INTERNAL_API_TOKEN`,
`PAYMENT_WEBHOOK_SECRET`, `PAYMENT_PROVIDER=mock`, `APP_ENV`. Con `APP_ENV=development`
y los secretos vacíos, la API no exige token (solo para la demo local).

## Endpoints del módulo pasarela

Todos, salvo el webhook, requieren `Authorization: Bearer <INTERNAL_API_TOKEN>`.

| Método | Endpoint | Qué hace |
| --- | --- | --- |
| POST | `/subscriptions` | Crea el `cobro_automatico` de una matrícula. Recibe `metodo_pago_id` o una `tarjeta` nueva (se tokeniza; solo se guardan token, marca y últimos 4). Si la suscripción estaba cancelada, la reactiva. |
| GET | `/subscriptions/due?fecha=AAAA-MM-DD` | Llama a `cobros_pendientes(fecha)`. No expone el token de la tarjeta. |
| POST | `/payments/simulate` | Cobra una pensión con la pasarela simulada e inserta el `pago`. Idempotente por `idempotency_key` (cuerpo o header `Idempotency-Key`). `modo=asincrono` deja el pago `pendiente` hasta el webhook. |
| GET | `/payments/history/{matricula_id}` | Historial de intentos de pago de las pensiones de la matrícula. Filtro opcional `?estado=`. |
| POST | `/subscriptions/{id}/cancel` | `activo = false`. Idempotente. |
| POST | `/webhooks/payment` | Confirmación de la pasarela: actualiza `pago.estado` (el trigger sincroniza la pensión). Firma `X-Signature: sha256=<HMAC del cuerpo>` o `X-Webhook-Secret`. Eventos repetidos se aceptan sin cambios. |

### Flujo con n8n

1. Cron diario → `GET /subscriptions/due`.
2. Por cada fila → `POST /payments/simulate` con el mismo cuerpo (`pension_id`, `metodo_pago_id`,
   `monto`, `nro_intento`, `idempotency_key`). Si n8n reintenta, no hay cobro doble.
3. Pago exitoso → la pensión queda `pagado` y `proximo_cobro` pasa al mes siguiente.
   Pago fallido → la fila vuelve a aparecer al día siguiente con `nro_intento + 1`, hasta `max_reintentos`.

### Tarjetas de prueba (MockGateway)

| Termina en | Resultado |
| --- | --- |
| `0002` | `fondos_insuficientes` |
| `0069` | `tarjeta_expirada` |
| `0119` | `error_procesador` |
| cualquier otra válida (p. ej. `4242 4242 4242 4242`) | aprobado |

También se puede forzar con `"resultado_forzado": "exitoso" | "fallido"`.

### Seguridad de datos de tarjeta

- El número y el CVV solo viven en memoria como `SecretStr` mientras se tokenizan; nunca se
  guardan, ni se devuelven, ni se loguean.
- `GET /subscriptions/due` y el historial muestran solo marca y últimos 4.
- Los errores de integridad se reportan con el nombre de la restricción, sin valores.

## Pruebas

```bash
docker run -d --name colegio-pg-test -e POSTGRES_PASSWORD=postgres -e POSTGRES_DB=colegio_test -p 5433:5432 postgres:16-alpine
cd src
TEST_DATABASE_URL=postgresql://postgres:postgres@localhost:5433/colegio_test python -m pytest
```

Cada prueba **borra y recrea** el esquema desde `db/01_esquema.sql`: usa siempre una base desechable, nunca la de Supabase.

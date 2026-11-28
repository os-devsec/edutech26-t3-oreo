# `src/api` · Módulos de la API (FastAPI)

Aquí vive **solo** el código propio de cada servicio. Todo lo compartido está fuera:

```text
src/
├── main.py                    # app FastAPI única: monta todos los routers
├── shared/                    # config, BD, errores, seguridad, auditoría
├── integrations/              # adaptadores externos
├── api/
│   ├── __init__.py            # MODULES con los módulos activos
│   ├── cobranza/              # router.py, schemas.py, service.py, repository.py
│   ├── pensiones/             # pensiones próximas a vencer
│   ├── notificaciones/        # registro de envíos
│   └── radar_permanencia/     # routers/, schemas.py, services/, repositories/
│       └── app.py             # arranque legacy en 8001 (no es el canonical)
├── shared/db/                 # migraciones y seed
└── web/                       # front React + TypeScript
```

**Módulos activos:** `cobranza`, `notificaciones`, `pensiones` y `radar_permanencia`. `main.py` los monta en un solo servidor en el puerto 8000; no hace falta levantar el radar por separado.

**Nuevo módulo:** crea `api/<nombre>/` con sus capas, expón el `APIRouter` y regístralo en `main.py` y en `MODULES` (`api/__init__.py`). Usa `shared.db.get_db`, `shared.errors` y `shared.security`; no copies esa lógica dentro del módulo.

Regla de capas: `routers` → `services` → `repositories`. Los routers no tienen SQL y los repositorios no tienen reglas de negocio.

## Endpoints activos

| Método | Endpoint | Quién | Qué hace |
| --- | --- | --- | --- |
| `GET` | `/api/cobranza/promesas` | front | Listado paginado; filtro `caso_id` para saltar desde el radar |
| `GET` | `/api/cobranza/promesas/{id}` | front | Detalle de una promesa |
| `PATCH` | `/api/cobranza/promesas/{id}` | front | Edita monto, fecha, estado y abono |
| `GET` | `/api/cobranza/resumen` | front | KPIs de cobranza |
| `GET` | `/api/v1/radar/summary` | front | Indicadores de la última corrida |
| `GET` | `/api/v1/radar/cases` | front | Casos familiares con puntaje y factores |
| `GET` | `/api/v1/radar/cases/{id}` | front | Detalle y auditoría |
| `PATCH` | `/api/v1/radar/cases/{id}/status` | front | Cambia el seguimiento del caso |
| `POST` | `/api/v1/radar/calculate` | n8n 05 | Recalcula y hace upsert de casos (token interno) |
| `GET` | `/api/pensiones/por-vencer` | n8n | Pensiones próximas a vencer sin promesa pendiente |
| `POST` | `/api/notificaciones` | n8n | Registra un envío |

Las lecturas del front y los `PATCH` no piden token en la demo. `POST /calculate`, `/api/pensiones/por-vencer` y `/api/notificaciones` sí usan `Authorization: Bearer <INTERNAL_API_TOKEN>`.

**Reglas duras:** el radar agrupa hermanos por representante y escala el puntaje en 50/30/20 (pensiones/asistencia/notas); la escalada por incumplimientos cuenta casos, no promesas. No existe `consentimiento_whatsapp`: n8n decide cuándo enviar.

## Cómo correrla

```bash
cd src
python -m venv .venv
.venv\Scripts\activate          # Linux/macOS: source .venv/bin/activate
pip install -r requirements.txt
uvicorn main:app --reload --port 8000
```

Documentación interactiva: <http://localhost:8000/docs>. Variables en el `.env` de la raíz: `DATABASE_URL`, `INTERNAL_API_TOKEN`, `APP_ENV`, `CORS_ORIGINS`.

## Pruebas

```bash
cd src
python -m compileall -q main.py shared api
cd web && npm run build
```

Para pruebas contra PostgreSQL, usa una base desechable con `TEST_DATABASE_URL`; nunca la de Supabase.

## Lo que ya no existe

Se eliminaron el módulo `pasarela`, el adaptador `integrations/pagos` y los workflows `01`–`04`. No hay cobro con tarjeta ni chatbot de padres. El dinero lo confirma administración; la conversación es de cobranza.

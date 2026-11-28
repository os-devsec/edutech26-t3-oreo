# API de cobranza · Colegio 360

API modular en FastAPI para consultar y editar promesas de pago. n8n escribe directamente en Supabase; esta API expone la lectura y edición que consume el front y mantiene los endpoints internos que ya usa el workflow de recordatorios.

## Estructura

```text
src/
├── main.py
├── api/
│   ├── cobranza/       # promesas: listado, detalle, edición y resumen
│   ├── pensiones/      # GET /api/pensiones/por-vencer
│   └── notificaciones/ # POST /api/notificaciones
├── shared/
│   ├── config.py
│   ├── db.py
│   ├── models.py
│   ├── schemas.py
│   ├── security.py
│   ├── audit.py
│   └── db/
│       ├── migrate.py
│       ├── seed_demo.py
│       └── migrations/
└── web/                # front Vite + React
```

## Requisitos

- Python 3.11+
- Node.js 20+ para el front
- Acceso a la base PostgreSQL/Supabase

## Instalación

```bash
cd src
python -m venv .venv
# Windows
.venv\Scripts\activate
# Linux/macOS
source .venv/bin/activate

pip install -r requirements.txt
```

Copia el archivo de variables y completa `DATABASE_URL` e `INTERNAL_API_TOKEN`:

```bash
cp .env.example .env
```

La API busca `.env` en el directorio actual y en `../.env`. En local puedes reutilizar el `.env` de la raíz del repositorio.

## Migración y datos de demo

```bash
cd src
python -m shared.db.migrate
python -m shared.db.seed_demo
```

Para recrear los datos de demo:

```bash
python -m shared.db.seed_demo --reset
```

El seed solo borra los casos marcados con `factores->>'origen' = 'seed_demo'`.

## Ejecutar

```bash
cd src
uvicorn main:app --reload --port 8000
```

Documentación interactiva: `http://localhost:8000/docs`.

## Endpoints

### Front

| Método | Ruta | Descripción |
| --- | --- | --- |
| `GET` | `/api/cobranza/promesas` | Listado paginado con representante, estudiante y pensión |
| `GET` | `/api/cobranza/promesas/{id}` | Detalle de una promesa |
| `PATCH` | `/api/cobranza/promesas/{id}` | Edita monto, fecha, estado y abono |
| `GET` | `/api/cobranza/resumen` | Conteos para los KPIs |

Filtros del listado: `estado`, `q`, `fecha_desde`, `fecha_hasta`, `solo_vencidas`, `page`, `page_size`.

En `/resumen`, `escaladas` cuenta **casos distintos** (no promesas), porque la regla de negocio escala por caso.

### n8n

Estos endpoints requieren `Authorization: Bearer <INTERNAL_API_TOKEN>`.

| Método | Ruta | Descripción |
| --- | --- | --- |
| `GET` | `/api/pensiones/por-vencer?dias=7` | Pensiones próximas a vencer sin promesa pendiente |
| `POST` | `/api/notificaciones` | Registra un envío (canal, plantilla, estado) |

## Ejemplos

```bash
# Listado
curl "http://localhost:8000/api/cobranza/promesas?estado=pendiente&page=1&page_size=20"

# Resumen
curl "http://localhost:8000/api/cobranza/resumen"

# Editar una promesa
curl -X PATCH "http://localhost:8000/api/cobranza/promesas/1" \
  -H "Content-Type: application/json" \
  -d '{
    "monto": 185.00,
    "fecha_compromiso": "2026-12-05",
    "estado": "cumplida",
    "monto_abonado": 185.00,
    "fecha_abono": "2026-12-04"
  }'

# Endpoint interno de n8n
curl "http://localhost:8000/api/pensiones/por-vencer?dias=7" \
  -H "Authorization: Bearer $INTERNAL_API_TOKEN"
```

## Reglas de edición

- `monto > 0`.
- `monto_abonado` entre 0 y `monto`.
- Si `monto_abonado > 0`, se exige `fecha_abono`.
- Si `estado = cumplida`, el abono debe cubrir el monto y tener fecha.
- Cada cambio queda en `AUDITORIA` con actor `usuario`.

## Front

```bash
cd src/web
npm install
npm run dev
```

El front usa `VITE_API_URL` para apuntar a la API. Para producción:

```bash
npm run build
```

Sube `dist/` al bucket S3. Si la API corre en un EC2 detrás de HTTPS, configura `CORS_ORIGINS` con el dominio del front.

> Para la demo el front está abierto. Después del hackathon conviene agregar login o token de administrador.

## Contrato para n8n

El detalle de las consultas que n8n debe ejecutar para abrir conversaciones, crear promesas y conciliar está en [`docs/n8n-cobranza.md`](docs/n8n-cobranza.md).

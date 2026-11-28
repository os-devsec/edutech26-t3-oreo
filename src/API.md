# API de cobranza y permanencia · Colegio 360

API modular en FastAPI para consultar y editar promesas de pago y para consultar el radar de permanencia. Todos los servicios viven en un solo `main.py`. n8n escribe directamente en Supabase; esta API es el BFF del front y conserva los endpoints internos que usan los workflows.

## Estructura

```text
src/
├── main.py
├── api/
│   ├── cobranza/       # promesas: listado, detalle, edición y resumen
│   ├── pensiones/      # GET /api/pensiones/por-vencer
│   ├── notificaciones/ # POST /api/notificaciones
│   └── radar_permanencia/ # casos, señales, resumen y cálculo del radar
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
└── web/                # front Vite + React + TypeScript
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

Filtros del listado: `estado`, `q`, `fecha_desde`, `fecha_hasta`, `solo_vencidas`, `caso_id`, `page`, `page_size`.

`caso_id` permite abrir directamente las promesas de la familia seleccionada en el radar.

En `/resumen`, `escaladas` cuenta **casos distintos** (no promesas), porque la regla de negocio escala por caso.

### Radar de permanencia (front)

| Método | Ruta | Descripción |
| --- | --- | --- |
| `GET` | `/api/v1/radar/summary` | Indicadores de la corrida más reciente (`fecha_calculo`, `fecha_datos`) |
| `GET` | `/api/v1/radar/cases` | Casos familiares con puntaje, nivel, representante, estudiantes y factores |
| `GET` | `/api/v1/radar/cases/{id}` | Detalle, familia, factores y auditoría del caso |
| `PATCH` | `/api/v1/radar/cases/{id}/status` | Actualiza el seguimiento (`abierto`, `en_gestion`, `cerrado`) |

Filtros del listado: `nivel`, `estado`, `curso`, `q`, `limit`, `offset`. La lectura consulta todas las familias de `estudiante`/`representante` y las vistas `v_tendencia_asistencia`, `v_tendencia_notas` y `pension`; no depende de ventanas relativas a hoy.

### Reportes PDF (front)

| Método | Ruta | Descripción |
| --- | --- | --- |
| `POST` | `/api/reportes` | Body `{"tipo": "general"}` o `{"tipo": "individual", "representante_codigo": "REP-006"}`. Responde `application/pdf` con `Content-Disposition: attachment`. |

La API valida la solicitud, comprueba que la familia exista y reenvía a n8n (`N8N_REPORT_WEBHOOK_URL`, header `X-Webhook-Secret`). n8n consulta la base, arma el PDF y lo devuelve; la API lo entrega al navegador y registra `reporte_generado` en `auditoria`. Errores: `404` familia inexistente, `422` cuerpo inválido, `502` n8n falló o no devolvió PDF, `503` webhook sin configurar, `504` n8n tardó más de `N8N_REPORT_TIMEOUT_SECONDS`.

El detalle de la señal, la fórmula y el flujo de los reportes con n8n están en [`docs/radar-permanencia.md`](docs/radar-permanencia.md).

### n8n

Estos endpoints requieren `Authorization: Bearer <INTERNAL_API_TOKEN>`.

| Método | Ruta | Descripción |
| --- | --- | --- |
| `GET` | `/api/pensiones/por-vencer?dias=7` | Pensiones próximas a vencer sin promesa pendiente |
| `POST` | `/api/notificaciones` | Registra un envío (canal, plantilla, estado) |
| `POST` | `/api/v1/radar/calculate` | Recalcula los casos del radar (lo dispara n8n a las 05:00) |
| `POST` | `/api/v1/radar/calculate?solo_nuevos=true` | Siembra solo las familias sin caso, conservando los existentes |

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

# Promesas de una familia vista en el radar
curl "http://localhost:8000/api/cobranza/promesas?caso_id=11"

# Endpoints internos de n8n
curl "http://localhost:8000/api/pensiones/por-vencer?dias=7" \
  -H "Authorization: Bearer $INTERNAL_API_TOKEN"

curl -X POST "http://localhost:8000/api/v1/radar/calculate" \
  -H "Authorization: Bearer $INTERNAL_API_TOKEN"

# Una sola vez: crear los casos faltantes sin tocar los de demo
curl -X POST "http://localhost:8000/api/v1/radar/calculate?solo_nuevos=true" \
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

El front usa `VITE_API_URL` para apuntar a la API. En una sola pantalla conviven dos pestañas: **Libro de promesas** y **Radar de permanencia**. Desde un caso del radar se salta a sus promesas con `caso_id`. Para producción:

```bash
npm run build
```

Sube `dist/` al bucket S3. Si la API corre en un EC2 detrás de HTTPS, configura `CORS_ORIGINS` con el dominio del front.

> Para la demo el front está abierto. Después del hackathon conviene agregar login o token de administrador.

## Contrato para n8n

El detalle de las consultas que n8n debe ejecutar para abrir conversaciones, crear promesas y conciliar está en [`docs/n8n-cobranza.md`](docs/n8n-cobranza.md).

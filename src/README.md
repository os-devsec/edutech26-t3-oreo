# `src/` · Código de la aplicación

Una sola API FastAPI (`main.py`) levanta todos los servicios del MVP: **cobranza**, **pensiones**, **notificaciones**, **radar de permanencia** y **reportes**. El front es un sitio Vite + React + TypeScript con tres pestañas: promesas, radar y asistente de datos.

## Mapa de módulos

```text
src/
├── main.py              # app FastAPI única: monta los routers de todos los módulos
├── api/                 # un paquete por servicio (ver api/README.md)
│   ├── cobranza/        # listado, detalle, edición y resumen de promesas
│   ├── pensiones/       # pensiones próximas a vencer para recordatorios
│   ├── notificaciones/  # registro de envíos
│   ├── radar_permanencia/ # señales, casos familiares y cálculo nocturno
│   └── reportes/        # reportes PDF generados por n8n
├── integrations/        # cliente de webhooks de n8n
├── shared/              # config, BD, errores, seguridad, auditoría y migraciones
├── web/                 # front React + TypeScript (pestañas + salto radar → promesas)
└── tests/               # pruebas
```

| Carpeta | Responsabilidad | No debe contener |
| --- | --- | --- |
| `api/` | Casos de uso, endpoints, validación y autorización. | Componentes de UI, HTML, estilos. |
| `integrations/` | Adaptadores externos. | Reglas de negocio del colegio. |
| `shared/` | Config, pool de BD, errores, tokens y utilidades puras. | Secretos, lógica de un módulo. |
| `web/` | Interfaz y clientes tipados. | Secretos del servidor. |

## Ejecutar

```bash
cd src
python -m venv .venv
.venv\Scripts\activate        # Windows
pip install -r requirements.txt

python -m shared.db.migrate
python -m shared.db.seed_demo

uvicorn main:app --reload --port 8000
```

En otra terminal:

```bash
cd src/web
npm install
npm run dev
```

- API: <http://localhost:8000/docs> · Salud: `/health` · Ready: `/ready`
- Front: <http://localhost:5173>

## Flujos implementados

### Radar nocturno

`POST /api/v1/radar/calculate` (token interno) lee `pension`, `asistencia`, `nota` y hermanos en `estudiante`, calcula `puntaje_riesgo` 0–100 por familia y crea o actualiza `caso_permanencia` con `nivel` y los tres factores. Lo dispara el workflow 06 Radar de n8n a las 05:00.

Detalle de la fórmula: [`docs/radar-permanencia.md`](docs/radar-permanencia.md).

### Cobranza

n8n llama a las funciones SQL de Supabase (`supabase/colegio/05_cobranza_funciones.sql`): recordatorios los días 5, 10, 15, 20 y 25, oferta de **pagar hoy, prórroga al 15 o fraccionar 50 % al 15 + 50 % al 20**, y registro de la promesa cuando la familia responde por WhatsApp. La API sirve el listado al front y expone `GET /api/pensiones/por-vencer` y `POST /api/notificaciones` para recordatorios. La conciliación nocturna marca cumplidas/incumplidas, escala por caso y marca pensiones pagadas.

Contrato SQL: [`docs/n8n-cobranza.md`](docs/n8n-cobranza.md).

### Reportes PDF

Los botones **Generar reporte general** e **individual** llaman a `POST /api/reportes`. La API reenvía la solicitud a n8n (workflow 08), que consulta la base, arma el PDF con Gotenberg y lo devuelve; el navegador lo descarga. Contrato en [`docs/radar-permanencia.md`](docs/radar-permanencia.md#6-reportes-pdf-n8n).

### Front único

`web/src/App.tsx` muestra tres pestañas sobre la misma página: Promesas, Radar de permanencia y Asistente de datos. Desde un caso del radar, **Ver promesas** navega al libro con `?caso_id=<id>`. Las ediciones de promesas y el cambio de seguimiento del radar quedan en `AUDITORIA`.

## Convenciones

- **Python tipado:** FastAPI + Pydantic v2 + SQLAlchemy 2. Router → service → repository.
- **Validación en el borde:** todo payload se valida antes de tocar la base.
- **Secretos solo en el servidor:** el front no recibe `INTERNAL_API_TOKEN`.
- **Idempotencia:** una corrida del radar no duplica casos; n8n no duplica promesas.
- **Auditoría:** toda acción que mueve dinero o seguimiento escribe en `AUDITORIA`.
- **Moneda:** `numeric(10,2)` en la base; el front formatea en USD.
- **Errores sin PII:** no loguees nombres, teléfonos ni contenido de conversaciones.
- **La IA no decide:** clasifica y redacta; el humano aprueba.

## Estado de la demo

- [x] Migración y seed de 5 casos demo.
- [x] Radar con puntaje, factores y seguimiento por familia.
- [x] Promesas con representante, abonos y validaciones.
- [x] Escalado contado por caso, no por familia.
- [x] API única y front React + TypeScript en la misma página.
- [x] Reportes PDF general e individual vía n8n.
- [ ] Login y roles: la demo está abierta a propósito.

> Fuera del hackathon conviene agregar autenticación y restringir CORS.

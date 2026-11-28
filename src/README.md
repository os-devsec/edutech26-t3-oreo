# `src/` · Código de la aplicación

Una sola API FastAPI (`main.py`) levanta todos los servicios del MVP: **cobranza**, **pensiones**, **notificaciones** y **radar de permanencia**. El front es un sitio Vite + React + TypeScript con promesas y radar en la misma pantalla.

## Mapa de módulos

```text
src/
├── main.py              # app FastAPI única: monta los routers de todos los módulos
├── api/                 # un paquete por servicio (ver api/README.md)
│   ├── cobranza/        # listado, detalle, edición y resumen de promesas
│   ├── pensiones/       # pensiones próximas a vencer para recordatorios
│   ├── notificaciones/  # registro de envíos
│   └── radar_permanencia/ # señales, casos familiares y cálculo nocturno
├── integrations/        # adaptadores de WhatsApp, LLM y PDF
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

`POST /api/v1/radar/calculate` (token interno) lee `pension`, `asistencia`, `nota` y hermanos en `estudiante`, calcula `puntaje_riesgo` 0–100 por familia y crea o actualiza `caso_permanencia` con `nivel` y los tres factores. Lo dispara el workflow 05 de n8n a las 05:00.

Detalle de la fórmula: [`docs/radar-permanencia.md`](docs/radar-permanencia.md).

### Cobranza

n8n escribe directo en Supabase: abre la conversación, ofrece `pago_hoy`, `fraccionar_2` o `prorroga_5` y crea las promesas. La API sirve el listado al front y expone `GET /api/pensiones/por-vencer` y `POST /api/notificaciones` para recordatorios. La conciliación nocturna marca cumplidas/incumplidas, escala por caso y marca pensiones pagadas.

Contrato SQL: [`docs/n8n-cobranza.md`](docs/n8n-cobranza.md).

### Front único

`web/src/App.tsx` muestra dos pestañas sobre la misma página. Desde un caso del radar, **Ver promesas** navega al libro con `?caso_id=<id>`. Las ediciones de promesas y el cambio de seguimiento del radar quedan en `AUDITORIA`.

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
- [ ] Login y roles: la demo está abierta a propósito.

> Fuera del hackathon conviene agregar autenticación y restringir CORS.

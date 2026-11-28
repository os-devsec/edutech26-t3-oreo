# `src/` · Código de la aplicación

> **Estado:** limpieza completada. Se eliminó el módulo de pasarela, el adaptador de pagos y los workflows viejos. La app levanta con `GET /health`; el módulo `permanencia` es el siguiente entregable.

---

## Mapa de módulos

```text
src/
├── main.py         # App FastAPI única: monta las APIs de todos los módulos
├── api/            # Un paquete por servicio, solo su código (ver api/README.md)
├── integrations/   # WhatsApp, LLM y generación de PDF
├── shared/         # Compartido: config, BD, errores, seguridad
├── db/             # Esquema SQL (pendiente: 01_esquema.sql)
└── tests/          # Pruebas de integración (pendiente)
```

| Carpeta | Responsabilidad | No debe contener |
| --- | --- | --- |
| `api/` | Casos de uso, endpoints, validación de entrada y autorización. | Componentes de UI, HTML, estilos. |
| `integrations/` | Adaptadores de WhatsApp, LLM y PDF. | Reglas de negocio del colegio. |
| `shared/` | Config, pool de BD, errores, tokens y utilidades puras. | Secretos, lógica de un módulo. |
| `db/` | Esquema, vistas y funciones SQL. | Datos reales. |
| `tests/` | Pruebas contra PostgreSQL desechable. | Datos personales. |

**Módulo único del MVP:** `api/permanencia/` con tres servicios: `radar`, `cobranza` y `becas`.

---

## Flujos que debe implementar el código

### 1. Radar (n8n 05, nocturno)

```text
POST /api/radar/ejecutar
  → lee v_riesgo_permanencia
  → crea o actualiza CASO_PERMANENCIA por familia
  → cierra como "retenido" los casos sin riesgo
  → escribe AUDITORIA (actor n8n)
  → devuelve { casos_creados, casos_actualizados, casos_cerrados }
```

### 2. Negociador (n8n 06, WhatsApp)

```text
POST /api/casos/:id/conversaciones
  → valida consentimiento (AUDITORIA)
  → abre CONVERSACION_COBRANZA
  → registra la oferta en NOTIFICACION
  → devuelve { conversacion_id, plantilla }

POST /api/conversaciones/:id/respuestas
  → recibe { intencion, monto?, fecha?, resumen_ia? }
  → crea 1 o 2 PROMESA_PAGO con reglas
  → pausa recordatorios mientras haya promesa pendiente
```

### 3. Cobros

```text
POST /api/promesas/:id/cumplir
  → confirma abono
  → si la suma de promesas cumplidas cubre la pensión: PENSION.estado = pagado

POST /api/promesas/:id/incumplir
  → 2 incumplidas en el caso: escalado_humano = true, caso a "en_gestion"

POST /api/pensiones/:id/pago
  → pago total confirmado por administración
```

### 4. Reporte y beca (n8n 07, bajo demanda)

```text
POST /api/casos/:id/reporte
  → reúne pagos, promesas, faltas y notas
  → calcula ingreso en riesgo vs. costo de beca
  → llama a n8n 07 para la narrativa
  → crea PROPUESTA_BECA (estado "propuesta")
  → devuelve el PDF

POST /api/propuestas/:id/aprobar
  → estado "aprobada" + aprobado_por
  → actualiza ESTUDIANTE.beca_porcentaje
  → recalcula PENSION futuras no pagadas
  → notifica a la familia
```

### 5. Dashboard

```text
GET  /api/casos?nivel=&estado=&con_mora=
GET  /api/casos/:id
GET  /api/dashboard/metricas
POST /api/casos/:id/cerrar
GET  /api/representantes/:codigo/consentimiento
POST /api/representantes/:codigo/consentimiento
```

---

## Contrato con n8n

n8n orquesta; la API decide y persiste. Los workflows llaman a estos endpoints:

| Workflow | Llama a | Cuándo |
| --- | --- | --- |
| `05-radar-permanencia` | `POST /api/radar/ejecutar` | Diario, 02:00 |
| `06-negociador-cobranza` | `GET /api/casos?con_mora=true`, `POST /api/casos/:id/conversaciones`, `POST /api/conversaciones/:id/respuestas` | Diario 09:00 y webhook de WhatsApp |
| `07-reporte-beca` | Webhook `POST /webhook/reporte-beca` (lo llama la API) | Bajo demanda |

La API interna se autentica con `INTERNAL_API_TOKEN` (header `Authorization: Bearer ...`). En producción, restringe el acceso a la red de n8n y rota el token.

---

## Convenciones

- **Python tipado** (FastAPI + Pydantic). Un solo backend.
- **Validación en el borde:** todo payload se valida con Pydantic antes de tocar la base.
- **Secretos solo en el servidor:** ninguna clave de WhatsApp o LLM en el cliente.
- **Capas:** `routers` → `services` → `repositories`. Routers sin SQL, repositorios sin reglas de negocio.
- **Base de datos con RLS** si se usa Supabase: el rol `familia` solo ve su familia; el rol `admin` ve el colegio.
- **Idempotencia:** un endpoint que n8n puede reintentar no debe duplicar promesas ni notificaciones.
- **Auditoría:** toda acción que mueva dinero o beca escribe en `AUDITORIA`.
- **Fechas en UTC** en la base; muestra en `America/Guayaquil`.
- **Moneda en centavos** o `numeric(10,2)`, nunca `float`.
- **Errores sin PII:** no loguees nombres, teléfonos ni contenido de conversaciones.
- **La IA no decide:** clasifica intención y redacta; el humano aprueba.

---

## Cómo empezar

1. `db/01_esquema.sql`: tablas, checks, índices y las 3 vistas (ver [`docs/modelo-datos.md`](../docs/modelo-datos.md)).
2. `scripts/cargar_dataset.py`: CSV → Postgres (204 representantes, 240 estudiantes, 2.400 pensiones, 18.480 asistencias, 10.080 notas).
3. `shared/`: tipos y helpers de auditoría.
4. `api/permanencia/`: schemas → repositories → services → routers.
5. `integrations/`: WhatsApp mock, LLM mock, PDF.
6. `api/__init__.py`: `MODULES = [permanencia]`.
7. Workflows n8n 05–07.
8. Tests.

Comandos previstos:

```bash
cd src
python -m venv .venv
.venv\Scripts\activate
pip install -r requirements.txt
uvicorn main:app --reload --port 8000
```

---

## Definition of done para la demo

- [ ] El radar genera casos priorizados por familia con puntaje y factores.
- [ ] Un caso alto abre conversación y ofrece las tres salidas.
- [ ] Una respuesta "fraccionar en 2" crea dos promesas y pausa recordatorios.
- [ ] Dos incumplimientos escalan el caso a secretaría.
- [ ] Se descarga el PDF con ingreso en riesgo vs. costo de beca.
- [ ] El director aprueba la beca y la pensión futura se recalcula.
- [ ] El dashboard muestra cartera, mora, casos por nivel y promesas.
- [ ] Cada acción deja fila en `AUDITORIA`.
- [ ] No hay secretos en el cliente ni datos reales en la demo.

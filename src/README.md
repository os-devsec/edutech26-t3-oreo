# `src/` · Código de la aplicación

> **Estado:** scaffold. Aquí se integra el código del portal de matrícula, el dashboard, la API, la IA y las integraciones. La estructura ya está separada por responsabilidad para que el equipo no mezcle capas.

---

## Mapa de módulos

```text
src/
├── main.py         # App FastAPI única: monta las APIs de todos los módulos
├── web/            # Portal de matrícula + dashboard administrativo (frontend)
├── api/            # Un paquete por servicio, solo su código (ver api/README.md)
├── ai/             # Validación de contratos + chatbot + prompts versionados
├── integrations/   # Pagos, WhatsApp, correo, storage
└── shared/         # Compartido por todas las APIs: config, BD, errores, seguridad
```

| Carpeta | Responsabilidad | No debe contener |
| --- | --- | --- |
| `web/` | Pantallas, componentes, formularios y estados de UI. | Lógica de cobro, claves secretas, llamadas directas a la pasarela. |
| `api/` | Casos de uso, endpoints, validación de entrada y autorización. | Componentes de UI, HTML, estilos. |
| `ai/` | Prompts, clientes de LLM, parseo de salida estructurada y evaluación. | Decisiones finales de aprobación; esas son humanas. |
| `integrations/` | Adaptadores de pagos, WhatsApp, SMTP, storage y base de datos. | Reglas de negocio del colegio. |
| `shared/` | Tipos, esquemas (Zod/JSON Schema), fechas, moneda y utilidades puras. | Secretos, acceso a red, estado global de UI. |

---

## Flujos que debe implementar el código

### 1. Matrícula

```text
POST /api/matriculas
  → valida datos del estudiante y representante
  → crea expediente en estado "borrador"
  → genera contrato PDF con los datos
  → guarda el PDF en storage
  → devuelve { matricula_id, contrato_url }
```

### 2. Firma y validación

```text
POST /api/contratos/:id/firmar
  → recibe el PDF firmado o la evidencia de firma
  → guarda el archivo firmado
  → dispara n8n (webhook "contrato-firmado")
  → estado "en_revision"

POST /api/contratos/:id/veredicto
  → recibe el JSON de la IA + revisión humana
  → estado "aprobado" | "observado"
  → notifica a la familia
```

### 3. Cobros

```text
POST /api/pagos/crear
  → crea intención de pago en la pasarela
  → devuelve link de pago

POST /api/pagos/webhook
  → valida secreto/HMAC
  → actualiza pensión: pagado | fallido
  → registra evento de auditoría
  → n8n envía confirmación o reintento
```

### 4. Dashboard

```text
GET /api/estudiantes/:codigo
  → datos del estudiante, representante, notas, asistencia y pensiones

GET /api/dashboard/metricas
  → cartera total, pagos del mes, mora, matrículas, contratos observados

POST /api/notificaciones
  → registra un envío (canal, plantilla, estado)
```

### 5. Chatbot

```text
POST /api/chat
  → recibe { representante_id, mensaje }
  → arma contexto con datos del estudiante
  → llama al LLM con el prompt de `ai/prompts/chat.md`
  → devuelve { respuesta, escalar: boolean }
```

---

## Contrato con n8n

n8n orquesta; la API decide y persiste. Los workflows llaman a estos endpoints:

| Workflow | Llama a | Cuándo |
| --- | --- | --- |
| `01-recordatorios-pago` | `GET /api/pensiones/por-vencer`, `POST /api/notificaciones` | Diario, 08:00 |
| `02-webhook-pagos` | `POST /api/pagos/confirmar`, `POST /api/pagos/fallido` | Webhook de la pasarela |
| `03-validacion-contrato-ia` | `POST /api/contratos/:id/veredicto` | Contrato firmado |
| `04-chatbot-padres` | `POST /api/chat/contexto`, `POST /api/chat` | Mensaje de WhatsApp |

La API interna se autentica con `INTERNAL_API_TOKEN` (header `Authorization: Bearer ...`). En producción, restringe el acceso a la red de n8n y rota el token.

---

## Convenciones sugeridas

- **TypeScript estricto** si se usa Node/Next.js; **Python tipado** si se usa FastAPI. No mezclar dos backends sin necesidad.
- **Validación en el borde:** todo payload se valida con Zod/Pydantic antes de tocar la base.
- **Secretos solo en el servidor:** ninguna clave de pasarela, WhatsApp o LLM en el cliente.
- **Base de datos con RLS** si se usa Supabase: el rol `familia` solo ve su estudiante; el rol `admin` ve el colegio.
- **Idempotencia en pagos:** el webhook puede llegar dos veces; usa `pago_id` como clave única.
- **Auditoría:** registra quién aprobó un contrato, qué dijo la IA y qué se envió a la familia.
- **Fechas en UTC** en la base; muestra en `America/Guayaquil`.
- **Moneda en centavos** o `numeric(10,2)`, nunca `float`.
- **Errores sin PII:** no loguees nombres, cédulas, teléfonos ni PDFs completos.
- **Prompts versionados:** ver [`ai/prompts/README.md`](ai/prompts/README.md).

---

## Cómo empezar

Cuando el stack esté decidido, coloca el `package.json` (o `pyproject.toml`) **dentro de `src/`** y sigue este orden:

1. `shared/`: tipos de `Estudiante`, `Representante`, `Pension`, `Contrato`, `Notificacion`.
2. `integrations/db`: conexión y migraciones iniciales.
3. `api/`: endpoints de matrícula y consulta.
4. `web/`: portal de matrícula y dashboard.
5. `integrations/pagos` + `api/pagos/webhook`.
6. `ai/`: validación de contrato y chatbot.
7. Conectar n8n con `APP_URL` y `INTERNAL_API_TOKEN`.

Comandos previstos (ajústalos al stack real):

```bash
cd src
npm install
npm run dev
```

---

## Definition of done para la demo

- [ ] Una familia completa la matrícula y firma el contrato.
- [ ] La IA devuelve un veredicto con motivos y un humano lo aprueba.
- [ ] Se genera un link de pago y el webhook actualiza la pensión.
- [ ] Se envía un mensaje de confirmación por WhatsApp (o mock en `DEMO_MODE`).
- [ ] El dashboard muestra al estudiante con notas, pagos y representante.
- [ ] El chatbot responde una pregunta frecuente y escala cuando no sabe.
- [ ] No hay secretos en el cliente ni datos reales en la demo.

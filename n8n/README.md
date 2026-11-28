# n8n · Workflows de automatización

Workflows exportados para el prototipo de **Colegio 360**. Se importan en n8n y se conectan a la API del colegio, la pasarela de pagos, WhatsApp y el proveedor de LLM.

> **Importante:** los JSON no incluyen credenciales. Cada workflow usa variables de entorno o credenciales que debes configurar en tu instancia de n8n. No pegues claves reales en los archivos.

---

## Workflows

| Archivo | Disparador | Qué hace |
| --- | --- | --- |
| [`01-recordatorios-pago.json`](01-recordatorios-pago.json) | Cron diario, 08:00 | Consulta pensiones por vencer, filtra las que vencen en ≤ 3 días y envía un recordatorio por WhatsApp. Registra el envío. |
| [`02-webhook-pagos.json`](02-webhook-pagos.json) | Webhook `POST /webhook/pago-webhook` | Valida el secreto, confirma o marca fallido el pago en la API y notifica a la familia. |
| [`03-validacion-contrato-ia.json`](03-validacion-contrato-ia.json) | Webhook `POST /webhook/contrato-firmado` | Envía la imagen del contrato firmado al LLM, parsea el veredicto JSON, guarda el resultado y notifica aprobación u observaciones. |
| [`04-chatbot-padres.json`](04-chatbot-padres.json) | Webhook `POST /webhook/chatbot` | Recibe un mensaje, consulta el contexto del estudiante, obtiene la respuesta del backend con IA y la envía por WhatsApp. |

---

## Contrato de datos esperado

La API del colegio debe respetar estos campos para que los workflows funcionen sin cambios:

| Endpoint | Método | Respuesta / body esperado |
| --- | --- | --- |
| `GET /api/pensiones/por-vencer` | GET | `{ "pensiones": [{ "pension_id", "estudiante_codigo", "nombre_estudiante", "nombre_representante", "telefono_representante", "mes", "valor", "fecha_vencimiento", "dias_para_vencimiento" }] }` |
| `POST /api/notificaciones` | POST | `{ "pension_id", "estudiante_codigo", "canal", "plantilla", "estado" }` |
| `POST /api/pagos/confirmar` | POST | `{ "pago_id", "estudiante_codigo", "monto", "fecha", "proveedor" }` |
| `POST /api/pagos/fallido` | POST | `{ "pago_id", "estudiante_codigo", "motivo" }` |
| `POST /api/contratos/:id/veredicto` | POST | `{ "valido", "observaciones", "confianza", "revisor", "modelo" }` |
| `POST /api/chat/contexto` | POST | `{ "contexto": { ... } }` |
| `POST /api/chat` | POST | `{ "respuesta", "escalar" }` |

El workflow 04 espera un payload normalizado `{ telefono, mensaje, representante_id }`. Si conectas el webhook crudo de WhatsApp, agrega un nodo **Code** antes de "Normalizar mensaje" para extraer `entry[0].changes[0].value.messages[0]` y el número del remitente.

---

## Importar

1. Levanta n8n (`npx n8n` o Docker; ver el README principal).
2. Abre `http://localhost:5678`.
3. **Workflows → Import from File** y selecciona cada JSON.
4. Revisa los nodos marcados con `⚠️` o con valores de ejemplo.
5. Configura las variables de entorno (sección siguiente).
6. Activa el workflow cuando las credenciales estén listas.

---

## Variables de entorno de n8n

Configúralas en el archivo `.env` de n8n o en **Settings → Variables** (según tu edición). No las pongas en los nodos.

| Variable | Uso |
| --- | --- |
| `APP_URL` | URL base de la API del colegio (ej. `http://localhost:3000`). |
| `INTERNAL_API_TOKEN` | Token para llamar a la API interna. |
| `N8N_WEBHOOK_SECRET` | Secreto compartido que valida los webhooks entrantes. |
| `PAYMENT_WEBHOOK_SECRET` | Secreto/HMAC de la pasarela de pagos (si se usa). |
| `WHATSAPP_API_URL` | `https://graph.facebook.com/v21.0` |
| `WHATSAPP_PHONE_NUMBER_ID` | ID del número de WhatsApp Business. |
| `WHATSAPP_ACCESS_TOKEN` | Token de acceso de Meta. |
| `OPENAI_API_KEY` | Clave del proveedor de LLM (solo para el workflow 03). |
| `OPENAI_VISION_MODEL` | Modelo multimodal para leer el contrato. |

> En n8n Cloud, usa **Variables** o credenciales; el acceso a `$env` puede estar restringido. En self-hosted, `$env` funciona si expones las variables al contenedor.

---

## Webhooks

| Workflow | Método | Ruta local | Ruta de producción |
| --- | --- | --- | --- |
| Pagos | POST | `http://localhost:5678/webhook/pago-webhook` | `https://n8n.tudominio.com/webhook/pago-webhook` |
| Contratos | POST | `http://localhost:5678/webhook/contrato-firmado` | `https://n8n.tudominio.com/webhook/contrato-firmado` |
| Chatbot | POST | `http://localhost:5678/webhook/chatbot` | `https://n8n.tudominio.com/webhook/chatbot` |

En producción, usa HTTPS, un dominio propio y restringe el acceso por IP o red privada cuando sea posible.

---

## Probar el webhook de pagos

```bash
curl -X POST http://localhost:5678/webhook/pago-webhook \
  -H "Content-Type: application/json" \
  -H "x-webhook-secret: $N8N_WEBHOOK_SECRET" \
  -d '{
    "pago_id": "PAG-2026-001",
    "estudiante_id": "EST-001",
    "monto": 185,
    "estado": "exitoso",
    "fecha": "2026-01-10"
  }'
```

Respuesta esperada: `{"ok": true}`.

## Probar el webhook de contrato

El workflow 03 espera una imagen en base64 (PNG o JPG) y los datos mínimos para comparar:

```bash
curl -X POST http://localhost:5678/webhook/contrato-firmado \
  -H "Content-Type: application/json" \
  -d '{
    "contrato_id": "CON-2026-001",
    "estudiante_codigo": "EST-001",
    "representante_codigo": "REP-001",
    "imagen_base64": "<BASE64_SIN_PREFIJO>"
  }'
```

> Para un PDF, conviértelo a imagen en el backend antes de llamar a n8n. Los modelos multimodales no leen PDFs de forma uniforme.

---

## Seguridad

- **No** incrustes claves en los nodos. Usa credenciales de n8n o variables de entorno.
- **Valida** el secreto del webhook. El workflow 02 usa un secreto compartido simple; en producción reemplázalo por HMAC SHA-256 del cuerpo crudo.
- **Idempotencia:** si el mismo `pago_id` llega dos veces, la API debe responder sin duplicar el pago.
- **Plantillas de WhatsApp:** los nombres (`recordatorio_pago`, `pago_exitoso`, etc.) son ejemplos. Debes crearlas y aprobarlas en Meta.
- **Datos:** usa solo el dataset sintético en la demo. No envíes datos reales de menores a un LLM sin base legal y acuerdo de tratamiento.
- **Logs:** no loguees tokens, teléfonos completos ni el contenido del contrato.

---

## Checklist de adaptación

- [ ] Reemplazar `APP_URL` por la URL real de la API.
- [ ] Configurar `INTERNAL_API_TOKEN` y `N8N_WEBHOOK_SECRET`.
- [ ] Crear las plantillas de WhatsApp y ajustar sus nombres/parámetros.
- [ ] Configurar la credencial del proveedor de LLM y el modelo multimodal.
- [ ] Ajustar la hora del cron (08:00 `America/Guayaquil`).
- [ ] Probar con `DEMO_MODE=true` antes de activar cobros reales.
- [ ] Revisar la licencia de n8n para el uso previsto (Sustainable Use License).

# n8n · Workflows de automatización

Workflows de **Modo Retención**. Orquestan el radar nocturno, la negociación por WhatsApp y el reporte de beca; la API decide y persiste.

> **Estado:** los workflows `01`–`04` de la versión anterior (recordatorios, webhook de pagos, validación de contrato y chatbot) se eliminaron. Los `05`–`07` están diseñados pero **aún no exportados** como JSON. Este README es su contrato.

> **Importante:** los JSON no deben incluir credenciales. Cada workflow usa variables de entorno o credenciales configuradas en tu instancia de n8n. No pegues claves reales en los archivos.

---

## Workflows

| Archivo (pendiente) | Disparador | Qué hace |
| --- | --- | --- |
| `05-radar-permanencia.json` | Cron diario, 02:00 `America/Guayaquil` | Llama a `POST /api/radar/ejecutar`. La API lee `v_riesgo_permanencia` y hace upsert de `CASO_PERMANENCIA`. |
| `06-negociador-cobranza.json` | Cron diario 09:00 **+** webhook `POST /webhook/whatsapp-cobranza` | Oferta las tres salidas, clasifica la respuesta con LLM y crea promesas en la API. |
| `07-reporte-beca.json` | Webhook `POST /webhook/reporte-beca` | Recibe el contexto del caso, redacta el diagnóstico con LLM y devuelve la propuesta a la API. |

---

## Contrato de datos

La API del colegio debe respetar estos campos para que los workflows funcionen sin cambios.

| Endpoint | Método | Body / respuesta esperada |
| --- | --- | --- |
| `/api/radar/ejecutar` | POST | `{ "casos_creados", "casos_actualizados", "casos_cerrados" }` |
| `/api/casos?con_mora=true&sin_conversacion=true` | GET | `{ "casos": [{ "caso_id", "representante_codigo", "nivel", "puntaje_riesgo", "monto_vencido", "telefono" }] }` |
| `/api/casos/:id/conversaciones` | POST | `{ "conversacion_id", "plantilla" }` |
| `/api/conversaciones/:id/respuestas` | POST | Body `{ "intencion", "monto", "fecha", "resumen_ia" }` → `{ "promesas": [...] }` |
| `/api/promesas/:id/cumplir` | POST | `{ "promesa_id", "estado" }` |
| `/api/promesas/:id/incumplir` | POST | `{ "promesa_id", "estado", "escalado" }` |
| `/api/notificaciones` | POST | `{ "representante_codigo", "caso_id", "canal", "plantilla", "estado" }` |
| `/webhook/reporte-beca` | POST | Recibe `{ caso, estudiantes, pensiones, promesas, asistencia, notas }` y devuelve `{ "narrativa", "porcentaje_sugerido", "meses", "ingreso_en_riesgo", "costo_beca" }` |

### Intenciones que clasifica el workflow 06

| `intencion` | Efecto en la API |
| --- | --- |
| `pagar_hoy` | Una promesa por el total, con fecha de hoy |
| `fraccionar_2` | Dos promesas por la mitad; fechas propuestas por la familia |
| `prorroga_5` | Una promesa por el total, a 5 días |
| `sin_acuerdo` | Cierra la conversación; el caso queda para gestión humana |

La API valida las reglas (máximo 2 promesas, suma ≤ deuda, prórroga ≤ 5 días) y rechaza lo que no cumpla.

---

## Variables de entorno de n8n

| Variable | Uso |
| --- | --- |
| `APP_URL` | URL base de la API (ej. `http://localhost:8000`). |
| `INTERNAL_API_TOKEN` | Token para llamar a la API interna. |
| `N8N_WEBHOOK_SECRET` | Secreto compartido que valida los webhooks entrantes. |
| `WHATSAPP_API_URL` | `https://graph.facebook.com/v21.0` |
| `WHATSAPP_PHONE_NUMBER_ID` | ID del número de WhatsApp Business. |
| `WHATSAPP_ACCESS_TOKEN` | Token de acceso de Meta. |
| `OPENAI_API_KEY` | Clave del proveedor de LLM (workflows 06 y 07). |
| `OPENAI_CHAT_MODEL` | Modelo para clasificar intención y redactar el reporte. |

En n8n Cloud, usa **Variables** o credenciales; el acceso a `$env` puede estar restringido. En self-hosted, `$env` funciona si expones las variables al contenedor.

---

## Webhooks

| Workflow | Método | Ruta local | Ruta de producción |
| --- | --- | --- | --- |
| Cobranza (respuestas) | POST | `http://localhost:5678/webhook/whatsapp-cobranza` | `https://n8n.tudominio.com/webhook/whatsapp-cobranza` |
| Reporte de beca | POST | `http://localhost:5678/webhook/reporte-beca` | `https://n8n.tudominio.com/webhook/reporte-beca` |

En producción, usa HTTPS, dominio propio y restringe el acceso por IP o red privada cuando sea posible.

---

## Importar (cuando existan los JSON)

1. Levanta n8n (`npx n8n` o Docker; ver el README principal).
2. Abre `http://localhost:5678`.
3. **Workflows → Import from File** y selecciona cada JSON de `05`–`07`.
4. Revisa los nodos marcados con `⚠️` o con valores de ejemplo.
5. Configura las variables de entorno (sección anterior).
6. Activa los workflows cuando las credenciales estén listas.

---

## Seguridad

- **No** incrustes claves en los nodos. Usa credenciales de n8n o variables de entorno.
- **Valida** el secreto del webhook. En producción, usa HMAC SHA-256 del cuerpo crudo.
- **Consentimiento:** el workflow 06 no envía nada si la API responde `sin_consentimiento`.
- **Plantillas de WhatsApp:** los nombres (`oferta_pago`, `promesa_registrada`, `pago_confirmado`) son ejemplos. Debes crearlas y aprobarlas en Meta.
- **Datos:** usa solo el dataset sintético en la demo. No envíes datos reales de menores a un LLM sin base legal y acuerdo de tratamiento.
- **Logs:** no loguees tokens, teléfonos completos ni el contenido de las conversaciones.
- **La IA no decide:** clasifica y redacta; la API aplica las reglas y el humano aprueba la beca.

---

## Checklist de adaptación

- [ ] Exportar los JSON `05`–`07` a esta carpeta.
- [ ] Reemplazar `APP_URL` por la URL real de la API.
- [ ] Configurar `INTERNAL_API_TOKEN` y `N8N_WEBHOOK_SECRET`.
- [ ] Crear las plantillas de WhatsApp y ajustar sus nombres/parámetros.
- [ ] Configurar la credencial del proveedor de LLM.
- [ ] Ajustar la zona horaria a `America/Guayaquil` (02:00 radar, 09:00 ofertas).
- [ ] Probar con `DEMO_MODE=true` antes de enviar mensajes reales.
- [ ] Revisar la licencia de n8n para el uso previsto (Sustainable Use License).

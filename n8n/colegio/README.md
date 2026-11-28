# n8n · Colegio 360 (cobranza por WhatsApp)

Workflows en producción (n8n 2.49.8 en Railway). El resto se archivó en n8n.

| Workflow | Disparador | Qué hace |
| --- | --- | --- |
| **06 · Chatbot WhatsApp** | Mensaje entrante de WaFloW | Lee texto, botón o audio (Gemini lo transcribe). Si elige **1 pagar hoy · 2 prórroga · 3 fraccionar**, llama `cobranza_registrar_opcion`. Si no, carga `ficha_familia(teléfono)` y responde con IA (Gemini) **solo con los datos de esa familia**. Si le hablaron por audio, responde con nota de voz (`#voice||`). |
| **08 · Reporte del radar (PDF)** | Webhook `POST /webhook/reporte-radar` (Header Auth `X-Webhook-Secret`), llamado por la API desde los botones del panel | Según `tipo` consulta los datos generales o los de un `representante_codigo`, arma el HTML, lo convierte a PDF con Gotenberg y lo devuelve en *Respond to Webhook*. Contrato en `src/docs/radar-permanencia.md` §6. |
| **07 · Cobranza programada** | Todos los días 08:00 (America/Guayaquil) + webhook `POST /webhook/cobranza-simular {"fecha":"2026-12-10"}` | Llama `cobranza_del_dia(fecha)`: día 5 recordatorio, día 10 mensaje con botones, 15 "vence hoy", 20 "oye, paga", 25 aviso final y escalamiento. Envía por WaFloW y marca la notificación con `cobranza_marcar_notificacion`. |

## Reglas (en Supabase, `supabase/colegio/05_cobranza_funciones.sql`)
- Vencimiento día 10. Máximo 2 promesas por pensión. Fraccionar = 50 % al 15 y 50 % al 20.
- Promesas vencidas se marcan cumplidas/incumplidas cada día; 2 incumplidas → escala a humano.
- Todo queda en `notificacion` y `auditoria`.

## Modo demo (nodo "Configuración" del 07)
- `MODO_DEMO = true` → solo la familia `REP-900`; `PERMITIDOS` → solo esos números reciben WhatsApp.
- `NOTAS_DE_VOZ = true` → usa `#voice||` (requiere la API key de ElevenLabs en el slot de WaFloW).

## Credenciales en n8n (no se guardan en el repo)
- **Supabase n8n_app** (Postgres): host `aws-0-us-east-2.pooler.supabase.com`, puerto 5432, base `postgres`, usuario `n8n_app.<ref>`, SSL require.
- **API WHATS** (WaFloW), **Google Gemini(PaLM) Api account**.

Para versionar los workflows: en n8n, menú `···` del workflow → **Download**, y guarda el JSON en esta carpeta.

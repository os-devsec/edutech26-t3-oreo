# n8n · Colegio 360 (cobranza por WhatsApp)

Workflows en producción (n8n 2.49.8 en Railway). El resto se archivó en n8n.

| Workflow | Disparador | Qué hace |
| --- | --- | --- |
| **06 · Chatbot WhatsApp** | Mensaje entrante de WaFloW | Lee texto, botón o audio (Gemini lo transcribe). Si elige **1 pagar hoy · 2 prórroga · 3 fraccionar**, llama `cobranza_registrar_opcion`. Si no, carga `ficha_familia(teléfono)` y responde con IA (Gemini) **solo con los datos de esa familia**. Si le hablaron por audio, responde con nota de voz (`#voice||`). |
| **08 · Reporte del radar (PDF)** | Webhook `POST /webhook/reporte-radar` (Header Auth `X-Webhook-Secret`), llamado por la API desde los botones del panel | Según `tipo` consulta los datos generales o los de un `representante_codigo`, arma el HTML, lo convierte a PDF con Gotenberg y lo devuelve en *Respond to Webhook*. Contrato en `src/docs/radar-permanencia.md` §6. |
| **07 · Cobranza programada** | Todos los días 08:00 (America/Guayaquil) + webhook `POST /webhook/cobranza-simular {"fecha":"2026-12-10"}` | Llama `cobranza_del_dia(fecha)`: día 5 recordatorio, día 10 mensaje con botones, 15 "vence hoy", 20 "oye, paga", 25 aviso final y escalamiento. Envía por WaFloW y marca la notificación con `cobranza_marcar_notificacion`. |

### Cambios del chatbot (SQL 08 y 09)
- **Paga lo que debes**: la familia puede responder 1/2/3 en cualquier momento, aunque no haya llegado la oferta del día 10. Se aplica a todo lo vencido (prórroga = hoy + 5 días; fraccionar = hoy + 5 y hoy + 10), respetando el máximo de 2 promesas por pensión.
- Cuando la familia pregunta por pagos y tiene deuda, el nodo **Formatear respuesta** envía después de la respuesta un mensaje con botones (`#btn`): Pagar hoy · Prórroga 5 días · Fraccionar en 2.
- La ficha ya **no incluye códigos** de estudiante ni de representante, y trae las **materias** de cada hijo con docente, horario, promedio y última nota (tablas `docente` y `horario` cargadas desde `data/docentes.csv` y `data/horarios.csv`).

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

## Reiniciar la demo
Para volver a dejar a la familia de prueba (Diego Ruiz, `REP-900`) como deudora (octubre y noviembre vencidos, $740.00, sin promesas ni conversaciones), ejecuta `supabase/colegio/10_reiniciar_demo.sql` en el SQL Editor de Supabase. La auditoría no se borra; se agrega un registro del reinicio.

## Actualización del 28 de noviembre (reportes, recordatorios y chat administrativo)

| Workflow | Disparador | Qué hace |
| --- | --- | --- |
| **08 · Reporte general de cobranza** | `POST /webhook/reporte-cobranza` | PDF institucional con `reporte_cobranza(mes)` y Gotenberg. |
| **09 · Reporte individual del representante** | `POST /webhook/reporte-representante {"codigo":"REP-006"}` | PDF con `reporte_representante(codigo)`. |
| **10 · Reportes PDF para la API** | `POST /webhook/reporte-radar {"tipo":"general"}` o `{"tipo":"individual","representante_codigo":"REP-006"}` | Es la URL de `N8N_REPORT_WEBHOOK_URL`. Llama al 08 o al 09 y devuelve el PDF. 401 sin secret, 422 solicitud inválida, 404 representante inexistente. |
| **11 · Chatbot administrativo** | `POST /webhook/chat-admin {"session_id","mensaje"}` | Pestaña "Asistente de datos". Claude consulta cobranza y familias y puede registrar un acuerdo o un pago tras confirmación. Responde `{reply, sugerencias, fuentes}`. |

Cambios en los flujos existentes:

- **06** usa Claude (`claude-sonnet-5-5`, credencial *Anthropic account*). Registra contactos nuevos en `contacto_nuevo` (nombre, correo, estudiantes y día de pago) y ofrece a las familias con deuda la opción 4, "Recordármelo otro día".
- **07** tiene una rama a las 17:00 (o `POST /webhook/cobranza-recordatorio {"fecha":"AAAA-MM-DD"}`) que envía: promesas que vencen hoy, recordatorios pedidos por la familia y recordatorios a contactos nuevos en su día de pago.

Autenticación de los webhooks 08–11: no usan credencial Header Auth. Cada flujo compara la huella SHA-256 del encabezado con la constante `HUELLA_SECRET` (`X-Webhook-Secret` = `N8N_WEBHOOK_SECRET`). El 11 acepta además `X-N8N-Token` (`VITE_N8N_CHAT_TOKEN`) con `HUELLA_TOKEN`. Si cambias un secret, recalcula la huella (`printf '%s' "$SECRET" | sha256sum`) y actualízala en los flujos.

Notas de voz: WaFloW entrega `#voice||` como texto literal cuando el mensaje sale del nodo de n8n (probado el 28-11). Los nodos de envío quitan ese prefijo; para reactivarlo, deja el campo *Message* en `{{ $json.mensaje }}`.

SQL nuevo en `supabase/colegio/`: `13_recordatorio_contactos_admin.sql`, `14_contacto_dia_pago.sql`, `15_recordatorio_programado.sql`.

## Órbita (actualización de marca)

Los flujos se renombraron en n8n con el prefijo `Órbita` y su módulo (Radar, Pacto, Fondo); los archivos conservan su número.

- **06 y 07 (Pacto):** mensajes oficiales de cobranza desde `cobranza_dialogo` (SQL 16). Aplazamiento y acuerdo en 2 cuotas se registran solo tras "CONFIRMO…"; CANCELAR no registra nada; SALIR da de baja el número (`baja_whatsapp`).
- **09 (Fondo):** informe individual con año lectivo, valores vencidos, saldo, acuerdos y una propuesta redactada por IA para aprobación humana.
- **12 (Radar) · Revisión de nuevos registros:** `POST /webhook/registros {"accion":"listar"|"aprobar"|"rechazar","telefono"}` con `X-N8N-Token`. Aprobar crea el representante (`admin_registros`, SQL 17); los estudiantes se matriculan aparte.

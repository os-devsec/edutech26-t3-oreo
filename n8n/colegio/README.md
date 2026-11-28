# n8n · Colegio 360 (cobranza por WhatsApp)

Workflows en producción (n8n 2.49.8 en Railway). El resto se archivó en n8n.

| Workflow | Disparador | Qué hace |
| --- | --- | --- |
| **06 · Chatbot WhatsApp** | Mensaje entrante de WaFloW | Lee texto, botón o audio (Gemini lo transcribe). Si elige **1 pagar hoy · 2 prórroga · 3 fraccionar**, llama `cobranza_registrar_opcion`. Si no, carga `ficha_familia(teléfono)` y responde con IA (Gemini) **solo con los datos de esa familia**. Si le hablaron por audio, responde con nota de voz (`#voice||`). |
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

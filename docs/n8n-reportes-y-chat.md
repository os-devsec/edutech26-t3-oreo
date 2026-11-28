# Integración con n8n: reportes PDF y asistente de datos

Este documento explica **cómo está cableado** el proyecto y qué debe configurarse en n8n.

---

## 1. Botones de reporte PDF (ya implementados)

### Flujo completo

```text
[Botón en el front]
  id/tipo: "general" | "individual" (+ REP-xxx)
        │
        ▼
POST /api/reportes   (API FastAPI = BFF, en EC2)
  { tipo, representante_codigo, solicitado_en }
        │  X-Webhook-Secret
        ▼
[Webhook de n8n]
  consulta Supabase → arma PDF → responde binario
        │  application/pdf + Content-Disposition: attachment
        ▼
API valida "%PDF", escribe auditoría y devuelve el PDF al navegador
        │
        ▼
front: response.blob() + <a download> → descarga en la máquina de quien presionó
```

### Dónde vive cada pieza

| Pieza | Archivo |
| --- | --- |
| Botones “Generar reporte general/individual” | `src/web/src/pages/RadarDashboard.tsx` |
| Llamada y descarga en el navegador | `src/web/src/api/reportes.ts` y `src/web/src/api/client.ts` (`api.download`) |
| Endpoint que recibe el clic | `src/api/reportes/router.py` → `POST /api/reportes` |
| Validación, payload a n8n y auditoría | `src/api/reportes/service.py` |
| Cliente HTTP del webhook | `src/integrations/n8n.py` |
| Variables de entorno | `src/shared/config.py` |

### “El id del botón”

Hoy el identificador que viaja a n8n es el campo **`tipo`**:

- `general` → botón “Generar reporte general” (resumen del radar).
- `individual` → botón “Generar reporte individual”, acompañado de `representante_codigo` (por ejemplo `REP-006`).

La API valida el formato `REP-\d{3,}`, verifica que la familia exista y añade `solicitado_en` con timezone `America/Guayaquil`. Payload real:

```json
{
  "tipo": "individual",
  "representante_codigo": "REP-006",
  "solicitado_en": "2026-11-28T10:31:00-05:00"
}
```

Si quieres un `button_id` literal (por ejemplo `btn-reporte-general`, `btn-reporte-individual`), agrégalo a `ReporteRequest` en `schemas.py` y reenvíalo en el dict `payload` de `service.py`; en n8n usa un nodo **Switch** sobre ese campo. No es necesario: `tipo` ya cumple el papel de id.

### Variables en la EC2 (`src/.env`)

```dotenv
N8N_REPORT_WEBHOOK_URL=https://n8n.tudominio.com/webhook/<id-reportes>
N8N_WEBHOOK_SECRET=<secreto-compartido>
N8N_REPORT_TIMEOUT_SECONDS=60
```

Sin la URL, el endpoint responde `503` con un mensaje explícito. Con `N8N_WEBHOOK_SECRET`, la API envía el header `X-Webhook-Secret`.

### Workflow de n8n para reportes

1. **Webhook** (POST). En “Response Mode” elige **Response Node** (necesario para responder el PDF).
2. **Edit Fields / Code** para leer `tipo` y `representante_codigo` del body.
3. **Switch** por `tipo`:
   - `general`: consulta agregada de `caso_permanencia` + `promesa_pago` (conteos por nivel, monto pendiente, familias prioritarias).
   - `individual`: filtra por `representante_codigo`, Une `representante`, `estudiante`, `pension`, `promesa_pago` y las vistas `v_tendencia_asistencia` / `v_tendencia_notas`.
4. **Supabase / Postgres node** con un rol de **solo lectura**. Ejemplo para el individual:

   ```sql
   SELECT r.codigo, r.nombres, c.nivel_riesgo, c.puntaje_riesgo, c.factores,
          c.cuotas_vencidas, c.monto_vencido
   FROM caso_permanencia c
   JOIN representante r ON r.codigo = c.representante_codigo
   WHERE c.representante_codigo = '{{ $json.representante_codigo }}'
   ORDER BY c.fecha_calculo DESC LIMIT 1;
   ```

5. **Generar PDF**: plantilla HTML + nodo de conversión (HTML/CSS a PDF, Puppeteer, pdf-lib o el proveedor que uses). Título, fecha, tabla de señales y desglose de puntaje.
6. **Respond to Webhook**:
   - Response Body: el binario del PDF (pestaña *Binary*).
   - Content-Type: `application/pdf`.
   - Header: `Content-Disposition: attachment; filename="reporte-REP-006-2026-11-28.pdf"`.

### Por qué descarga en la máquina del usuario

El navegador recibe la respuesta de **su propia API**, crea un `Blob`, genera una URL temporal y hace clic en un `<a download>` (`api.download`). El header `attachment` del PDF y el atributo `download` del link fuerzan la descarga local; no se guarda nada en S3. La API expone `Content-Disposition` vía CORS (`expose_headers` en `main.py`) para que el front pueda leer el nombre del archivo.

**No llames al webhook de n8n directamente desde el navegador** para reportes: obligaría a manejar `OPTIONS`/CORS en n8n y expondría el secreto en el bundle. El BFF evita ambos problemas.

### Errores que verá el usuario

| Código | Significado |
| --- | --- |
| `503` | Falta `N8N_REPORT_WEBHOOK_URL`. |
| `504` | n8n superó el timeout (`N8N_REPORT_TIMEOUT_SECONDS`). |
| `502` | n8n falló o no devolvió un PDF válido (la API exige que empiece con `%PDF`). |
| `404` | El `representante_codigo` no existe. |

El front muestra estos mensajes como toast y el botón deja de tener el spinner.

---

## 2. Asistente de datos (chat)

### Lo que ya existe en el front

- Pestaña **“Asistente de datos”** en `src/web/src/App.tsx`.
- Componente `src/web/src/components/ChatPanel.tsx`: burbujas, sugerencias, estado de carga, errores, botón de nueva conversación y autosscroll.
- Cliente `src/web/src/api/chat.ts`: modo demo, normalización de respuestas y timeout de 30 s.

### Variables del front (`src/web/.env`)

```dotenv
VITE_N8N_CHAT_WEBHOOK_URL=https://n8n.tudominio.com/webhook/<id-chat>
VITE_N8N_CHAT_TOKEN=            # opcional, modo demo; se envía como X-N8N-Token
```

- URL vacía → **modo demo**: respuestas locales y etiqueta `n8n · pendiente`. Ideal para probar la UI sin n8n.
- URL configurada → etiqueta `n8n · conectado`; cada mensaje dispara el webhook.

`VITE_*` se inyecta en el bundle: **no pongas ahí la service role key de Supabase ni secretos reales**. Para producción, configura `VITE_N8N_CHAT_WEBHOOK_URL` apuntando a un endpoint propio (`/api/chat`) y que la API añada el token en el servidor, igual que se hace con reportes.

### Payload que envía el front

```json
{
  "session_id": "7b1f...-uuid",
  "mensaje": "¿cuántas pensiones están vencidas?",
  "contexto": { "modulo": "cobranza-permanencia" }
}
```

### Respuesta que espera

```json
{
  "reply": "Hay 78 pensiones vencidas y 1.214 por vencer.",
  "sugerencias": ["¿Qué familias tienen más mora?", "Ver promesas pendientes"],
  "fuentes": ["pension", "caso_permanencia"]
}
```

`sugerencias` y `fuentes` son opcionales. También acepta `respuesta`, `message`, `mensaje`, `text` o `texto` en lugar de `reply`, texto plano, o un array con un objeto. El `session_id` se mantiene durante toda la conversación y cambia al pulsar “Nueva conversación”.

### Workflow de n8n para el chat

1. **Webhook** → POST, Response Mode **Response Node**. Si usas `VITE_N8N_CHAT_TOKEN`, configura en el nodo *Header Auth* el header `X-N8N-Token` con el mismo valor. Activa **Allow CORS** (o responde `OPTIONS` con `Access-Control-Allow-Origin`, `Access-Control-Allow-Headers: Content-Type, X-N8N-Token` y `Access-Control-Allow-Methods: POST, OPTIONS`), porque el navegador llama al webhook desde otro origen.
2. **Edit Fields** → extrae `{{ $json.body.mensaje }}` y `{{ $json.body.session_id }}`.
3. **AI Agent** con:
   - Chat Model (OpenAI, Gemini, Anthropic…).
   - Memory: *Window Buffer Memory* con `sessionKey = {{ $json.session_id }}`.
   - Tool de Supabase/Postgres en modo **solo lectura** (`SELECT`) sobre: `pension`, `promesa_pago`, `asistencia`, `nota`, `representante`, `estudiante`, `caso_permanencia`, `v_tendencia_asistencia`, `v_tendencia_notas`.
4. **System prompt** (ejemplo):

   ```text
   Eres el asistente de datos de Cobranza y Permanencia de un colegio.
   Responde en español, de forma breve y concreta. Solo puedes consultar tablas
   permitidas con SELECT. Nunca inventes cifras: si no hay datos, dilo.
   Cuando respondas, menciona qué tabla o vista usaste.
   Importante: la fecha de referencia de las señales escolares es la última
   registrada en la BD (v_tendencia_asistencia / v_tendencia_notas), no hoy.
   Devuelve únicamente JSON con:
   {"reply": string, "sugerencias": string[], "fuentes": string[]}
   ```

5. **Respond to Webhook** → JSON con el `output` del agente (o un **Code** node que normalize el string a JSON válido antes de responder).

### Verificación rápida

```bash
curl -X POST https://n8n.tudominio.com/webhook/<id-chat> \
  -H "Content-Type: application/json" \
  -H "X-N8N-Token: <token>" \
  -d '{"session_id":"prueba-1","mensaje":"¿cuántas pensiones están vencidas?"}'
```

Debe devolver un JSON con `reply`. Luego abre la pestaña “Asistente de datos” y prueba una sugerencia: la etiqueta debe decir `n8n · conectado`.

---

## 3. Seguridad y producción

- Las credenciales de Supabase (service role) viven **solo en n8n**, nunca en el front.
- Usa un usuario de BD con `SELECT` para el chat; el agente no debe poder hacer `INSERT/UPDATE/DELETE`.
- La demo no tiene login: agrega autenticación antes de exponer datos reales.
- El token del chat enviado como `X-N8N-Token` es solo una medida disuasoria en un bundle público; el BFF es la opción correcta.
- Limita el historial de memoria por `session_id` y aplica rate limiting en el webhook para evitar abuso.
- En AWS, los dominios del front (S3/CloudFront) deben estar en `CORS_ORIGINS` de la API; ver `docs/aws-deploy.md`.

# n8n · Workflows de Colegio 360

n8n orquesta todo lo programado y conversacional: el radar nocturno, los recordatorios y acuerdos de pago por WhatsApp, el chatbot de familias y los reportes PDF. Las reglas de negocio no viven aquí: están en funciones SQL de Supabase o en la API, y n8n solo las llama.

> Los JSON no incluyen credenciales. Al importarlos, n8n te pide asignar cada credencial en tu instancia.

---

## Workflows

| Archivo | Disparador | Qué hace | Estado |
| --- | --- | --- | --- |
| [`06_radar_permanencia_diario.json`](06_radar_permanencia_diario.json) | Todos los días, 05:00 | Llama a `POST /api/v1/radar/calculate` con el token interno. La API recalcula el puntaje de cada familia. | Listo |
| [`colegio/07_cobranza_programada.json`](colegio/07_cobranza_programada.json) | Todos los días, 08:00 + webhook `POST /webhook/cobranza-simular` | Llama a `cobranza_del_dia(fecha)`, envía los mensajes del día por WaFloW y marca cada notificación. | En producción |
| [`colegio/06_chatbot_whatsapp.json`](colegio/06_chatbot_whatsapp.json) | Mensaje entrante de WaFloW | Si la familia elige 1, 2 o 3, registra la promesa con `cobranza_registrar_opcion`. Si no, responde con Gemini usando solo `ficha_familia(teléfono)`. Entiende audios. | En producción |
| [`colegio/08_reporte_radar.json`](colegio/08_reporte_radar.json) | Webhook `POST /webhook/reporte-radar`, llamado por la API | Según `tipo` consulta los datos generales o los de un `representante_codigo`, arma el HTML, lo convierte a PDF con Gotenberg y lo devuelve. | Listo para importar |
| Asistente de datos del panel | Webhook de chat | Responde preguntas de administración sobre la cartera. | Por crear (guía en [`docs/n8n-reportes-y-chat.md`](../docs/n8n-reportes-y-chat.md)) |

> Hay dos workflows con número 06: el del radar (carpeta raíz) y el del chatbot (`colegio/`). Son independientes.

Diagramas de cada flujo: [`docs/flujos.md`](../docs/flujos.md). Detalle de la cobranza y del chatbot: [`colegio/README.md`](colegio/README.md).

---

## Cómo se conectan

```mermaid
flowchart LR
    subgraph n8n
        R["06 · Radar<br/>05:00"]
        C["07 · Cobranza<br/>08:00"]
        B["06 · Chatbot"]
        P["08 · Reporte PDF"]
    end
    API["API FastAPI"]
    DB[("Supabase<br/>rol n8n_app")]
    WA["WaFloW"]
    GEM["Gemini"]
    GOT["Gotenberg"]

    R -->|"POST /api/v1/radar/calculate"| API
    API -->|"POST webhook"| P
    C -->|"cobranza_del_dia()"| DB
    C --> WA
    WA --> B
    B -->|"cobranza_registrar_opcion()<br/>ficha_familia()"| DB
    B <--> GEM
    B --> WA
    P --> DB
    P --> GOT
```

---

## Credenciales y configuración

| Credencial / dato | Dónde se usa | Notas |
| --- | --- | --- |
| **Supabase n8n_app** (Postgres) | 06 Chatbot, 07, 08 | Host del pooler de Supabase, puerto 5432, base `postgres`, usuario `n8n_app.<ref>`, SSL require |
| **API WHATS** (WaFloW) | 06 Chatbot, 07 | Envío y recepción de WhatsApp |
| **Google Gemini** | 06 Chatbot | Asistente y transcripción de audio |
| **Header Auth** `X-Webhook-Secret` | 08 | Mismo valor que `N8N_WEBHOOK_SECRET` en la API |
| URL de la API + `INTERNAL_API_TOKEN` | 06 Radar | Edita la URL del nodo HTTP (hoy `http://api:8000`, el nombre del contenedor local) |
| URL de Gotenberg | 08 | Nodo *HTML a PDF (Gotenberg)*, por defecto `http://gotenberg:3000` |
| `MODO_DEMO`, `PERMITIDOS`, `NOTAS_DE_VOZ` | 07 | Nodo *Configuración*: limita la demo a la familia `REP-900` y a números permitidos |

En n8n Cloud o con `N8N_BLOCK_ENV_ACCESS_IN_NODE=true`, `$env` no está disponible: usa credenciales o edita el valor en el nodo.

---

## Importar

1. Abre n8n y ve a **Workflows → Import from File**.
2. Importa cada JSON de la tabla.
3. Asigna las credenciales de la sección anterior en los nodos que lo pidan.
4. Ajusta las URLs (API en el 06 Radar y Gotenberg en el 08).
5. Prueba la cobranza con `POST /webhook/cobranza-simular {"fecha": "2026-12-10"}` y `MODO_DEMO = true` antes de activar el envío real.
6. Activa los workflows. Zona horaria: `America/Guayaquil`.

Para versionar cambios: en n8n, menú `···` del workflow → **Download**, y guarda el JSON en esta carpeta.

---

## Seguridad

- **No** incrustes claves en los nodos. Usa credenciales de n8n.
- **Permisos mínimos:** el rol `n8n_app` solo escribe en las tablas de cobranza y seguimiento, y RLS está activo en todas las tablas.
- **El webhook del reporte** exige `X-Webhook-Secret`; solo la API lo conoce. El navegador nunca llama a n8n para reportes.
- **La IA no decide:** el chatbot conversa; las promesas, montos y fechas los crea la función SQL con sus reglas.
- **Datos:** usa solo el dataset sintético en la demo. No envíes datos reales de menores a un LLM sin base legal y acuerdo de tratamiento.
- **Logs:** no registres tokens, teléfonos completos ni el contenido de las conversaciones.
- Revisa la licencia de n8n para el uso previsto (Sustainable Use License).

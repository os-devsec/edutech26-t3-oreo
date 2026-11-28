# Flujos · Colegio 360 Modo Retención

Diagramas de cómo funciona la solución de punta a punta. Todos están en Mermaid, así que GitHub los muestra sin herramientas extra.

| # | Flujo | Disparador | Dónde vive |
| --- | --- | --- | --- |
| 1 | [Arquitectura](#1-arquitectura) | — | Todo el repositorio |
| 2 | [Radar nocturno](#2-radar-nocturno) | Todos los días, 05:00 | `n8n/06_radar_permanencia_diario.json` → `POST /api/v1/radar/calculate` |
| 3 | [Cobranza programada](#3-cobranza-programada-por-whatsapp) | Todos los días, 08:00 | `n8n/colegio/07_cobranza_programada.json` → `cobranza_del_dia()` |
| 4 | [Chatbot de WhatsApp](#4-chatbot-de-whatsapp-para-familias) | Mensaje de la familia | `n8n/colegio/06_chatbot_whatsapp.json` |
| 5 | [Ciclo de una promesa](#5-ciclo-de-vida-de-una-promesa-de-pago) | Opción elegida por la familia | `cobranza_registrar_opcion()` + panel |
| 6 | [Seguimiento en el panel](#6-seguimiento-en-el-panel) | Administración | `src/web` + `/api/cobranza`, `/api/v1/radar` |
| 7 | [Reporte PDF](#7-reporte-pdf-en-un-clic) | Botón del panel | `POST /api/reportes` → `n8n/colegio/08_reporte_radar.json` |
| 8 | [Asistente de datos](#8-asistente-de-datos-del-panel) | Pregunta en el panel | `src/web/src/components/ChatPanel.tsx` → webhook de n8n |

---

## 1. Arquitectura

```mermaid
flowchart TB
    subgraph Personas
        ADM["Administración y cobranza"]
        FAM["Familias"]
    end

    subgraph Frontend["Panel web · React + TypeScript (S3 + CloudFront)"]
        T1["Pestaña Promesas"]
        T2["Pestaña Radar<br/>+ botones de reporte"]
        T3["Pestaña Asistente de datos"]
    end

    subgraph API["API FastAPI · EC2 (src/main.py)"]
        A1["/api/cobranza"]
        A2["/api/v1/radar"]
        A3["/api/reportes"]
        A4["/api/pensiones<br/>/api/notificaciones"]
        AUD["shared/audit.py"]
    end

    subgraph N8N["n8n · Railway"]
        N1["06 · Radar diario"]
        N2["07 · Cobranza programada"]
        N3["06 · Chatbot WhatsApp"]
        N4["08 · Reporte PDF"]
        N5["Asistente de datos<br/>(por configurar)"]
    end

    DB[("Supabase · PostgreSQL<br/>tablas · vistas · funciones")]
    WA["WaFloW · WhatsApp"]
    GEM["Google Gemini"]
    GOT["Gotenberg"]

    ADM --> T1 & T2 & T3
    T1 --> A1
    T2 --> A2
    T2 -->|"clic en reporte"| A3
    T3 -.->|"webhook"| N5
    A1 & A2 & A3 & A4 --> DB
    AUD --> DB
    A3 -->|"X-Webhook-Secret"| N4
    N1 -->|"Bearer INTERNAL_API_TOKEN"| A2
    N2 -->|"rol n8n_app"| DB
    N2 --> WA
    WA <--> FAM
    WA --> N3
    N3 --> DB
    N3 <--> GEM
    N3 --> WA
    N4 --> DB
    N4 --> GOT
```

**Principios del diseño**

- **La base es la fuente de verdad.** Las reglas de cobranza viven en funciones SQL (`supabase/colegio/05_cobranza_funciones.sql`); n8n solo las llama.
- **n8n orquesta, la API sirve al panel.** El panel nunca llama a la base directo ni recibe secretos.
- **Permisos mínimos.** n8n entra con el rol `n8n_app` (RLS activo); la clave pública de Supabase no ve nada.
- **Todo queda auditado** en `auditoria` con actor (`usuario`, `n8n` o `ia`), acción y detalle.

---

## 2. Radar nocturno

```mermaid
sequenceDiagram
    participant C as n8n · 06 Radar (05:00)
    participant API as API · /api/v1/radar/calculate
    participant DB as Supabase

    C->>API: POST (Bearer INTERNAL_API_TOKEN)
    API->>DB: Lee pension, v_tendencia_asistencia, v_tendencia_notas, estudiante
    API->>API: Puntaje 0–100 por familia (máximo entre hermanos)
    API->>DB: Crea o actualiza caso_permanencia (nivel + factores)
    API->>DB: auditoria
    API-->>C: Casos creados / actualizados
```

```mermaid
flowchart LR
    P["Pensiones<br/>meses en mora y pagos tardíos<br/>máx. 50 pts"] --> S(("Puntaje<br/>0–100"))
    A["Asistencia<br/>aumento de faltas<br/>máx. 30 pts"] --> S
    N["Notas<br/>caída entre parciales<br/>máx. 20 pts"] --> S
    S --> H{"Nivel"}
    H -->|"≥ 60"| AL["Alto · prioritaria"]
    H -->|"30 – 59"| ME["Medio · seguimiento"]
    H -->|"< 30"| BA["Bajo · estable"]
```

El puntaje prioriza conversaciones de apoyo; no es una predicción ni una sanción. Fórmula exacta: [`src/docs/radar-permanencia.md`](../src/docs/radar-permanencia.md).

---

## 3. Cobranza programada por WhatsApp

```mermaid
sequenceDiagram
    participant C as n8n · 07 Cobranza (08:00)
    participant DB as Supabase
    participant W as WaFloW
    actor F as Familia

    C->>DB: SELECT * FROM cobranza_del_dia(hoy)
    Note over DB: 1. Marca promesas vencidas como cumplidas o incumplidas<br/>2. Escala familias con 2 incumplidas<br/>3. Arma los mensajes del día y los registra en notificacion
    DB-->>C: Mensajes (teléfono, texto, ¿voz?)
    loop Por cada familia
        C->>W: Enviar mensaje
        W->>F: WhatsApp
        C->>DB: cobranza_marcar_notificacion(id, enviado)
    end
```

```mermaid
flowchart TD
    D5["Día 5 · Recordatorio<br/>«tu pensión vence el 10»"] --> D10{"Día 10<br/>¿pensión pagada?"}
    D10 -->|"sí"| FIN["Sin mensajes"]
    D10 -->|"no"| OF["Mensaje con 3 botones<br/>1 · pagar hoy<br/>2 · prórroga al 15<br/>3 · 50 % al 15 + 50 % al 20"]
    OF --> D15["Día 15 · «hoy vence tu compromiso»"]
    D15 --> D20["Día 20 · «recuerda pagar»<br/>+ vence la 2.ª cuota"]
    D20 --> D25["Día 25 · Aviso final"]
    D25 --> ESC["Escalado a secretaría<br/>(conversación escalada)"]
```

- Para probar otra fecha en la demo: `POST /webhook/cobranza-simular {"fecha": "2026-12-10"}`.
- Con `MODO_DEMO = true` en el nodo *Configuración*, solo se escribe a la familia `REP-900`.

---

## 4. Chatbot de WhatsApp para familias

```mermaid
flowchart TD
    IN["Mensaje entrante (WaFloW)"] --> EX["Extraer texto, botón o audio"]
    EX --> AU{"¿Es audio?"}
    AU -->|"sí"| TR["Gemini transcribe"] --> OP
    AU -->|"no"| OP{"¿Eligió 1, 2 o 3?"}
    OP -->|"sí"| REG["cobranza_registrar_opcion()<br/>crea promesa(s) de pago"]
    REG --> RES["Mensaje de confirmación<br/>con montos y fechas"]
    OP -->|"no"| FI["ficha_familia(teléfono)<br/>solo los datos de esa familia"]
    FI --> AG["Asistente Gemini<br/>+ memoria de la conversación"]
    AG --> OUT["Respuesta por WhatsApp<br/>(texto o nota de voz)"]
    RES --> OUT
```

- La IA solo conversa: **no** crea promesas, montos ni fechas. Las opciones 1–3 las registra la función SQL con sus reglas.
- `ficha_familia` limita el contexto del asistente al teléfono que escribió; no puede ver otras familias.

---

## 5. Ciclo de vida de una promesa de pago

```mermaid
stateDiagram-v2
    [*] --> pendiente: la familia elige 1, 2 o 3
    pendiente --> cumplida: el abono cubre el monto o la pensión se pagó
    pendiente --> incumplida: pasó la fecha sin cubrir el monto
    cumplida --> [*]
    incumplida --> escalada: 2 incumplidas en la familia
    escalada --> [*]: secretaría gestiona en persona
```

- Máximo 2 promesas por pensión.
- `escalada` corresponde a `conversacion_cobranza.escalado_humano = true` y `estado = 'escalada'`.

| Opción de la familia | Promesas que se crean |
| --- | --- |
| 1 · Pagar hoy | Una, por el total, con fecha de hoy |
| 2 · Prórroga | Una, por el total, hasta el día 15 |
| 3 · Fraccionar | Dos: 50 % hasta el 15 y 50 % hasta el 20 |

Administración puede registrar abonos o corregir una promesa desde el panel; cada cambio queda en `auditoria` (`editar_promesa`).

---

## 6. Seguimiento en el panel

```mermaid
flowchart LR
    subgraph Panel["Panel web"]
        RD["Radar<br/>familias por nivel,<br/>filtros y búsqueda"]
        DT["Ver señales<br/>factores, estudiantes<br/>e historial"]
        PR["Promesas<br/>libro con filtros<br/>y resumen"]
        ED["Editar promesa<br/>abono, fecha, estado"]
    end

    RD --> DT
    DT -->|"Ver promesas de esta familia"| PR
    DT -->|"Cambiar seguimiento<br/>abierto · en gestión · cerrado"| AUD[("auditoria")]
    PR --> ED
    ED --> AUD
    DT -->|"Generar reporte individual"| PDF["PDF de la familia"]
    RD -->|"Generar reporte general"| PDF2["PDF general"]
```

---

## 7. Reporte PDF en un clic

```mermaid
sequenceDiagram
    actor A as Administración
    participant W as Panel web
    participant API as API · POST /api/reportes
    participant N as n8n · 08 Reporte
    participant DB as Supabase
    participant G as Gotenberg

    A->>W: Clic en "Generar reporte general / individual"
    W->>API: {tipo, representante_codigo?}
    alt familia inexistente o cuerpo inválido
        API-->>W: 404 / 422
    else válido
        API->>N: POST webhook + X-Webhook-Secret
        alt tipo = general
            N->>DB: KPIs, casos por nivel, 15 familias prioritarias
        else tipo = individual
            N->>DB: Caso, deuda, estudiantes, pensiones y promesas<br/>de ese representante_codigo
        end
        DB-->>N: datos (jsonb)
        N->>N: Arma el HTML
        N->>G: HTML → PDF
        G-->>N: PDF
        N-->>API: 200 application/pdf
        API->>DB: auditoria · reporte_generado
        API-->>W: PDF + Content-Disposition: attachment
        W-->>A: Descarga en su computadora
    end
    Note over API,W: Si n8n falla → 502 · si tarda > 60 s → 504 · sin configurar → 503
```

| Reporte | Contenido |
| --- | --- |
| **General** | Casos abiertos, familias por nivel, tasa de permanencia, monto recuperado en promesas y las 15 familias con mayor puntaje |
| **Individual** | Puntaje y nivel, monto vencido, meses vencidos, pagos tardíos, estudiantes y becas, señales del radar, pensiones y promesas de pago. No incluye el teléfono |

Contrato y puesta en marcha: [`src/docs/radar-permanencia.md`](../src/docs/radar-permanencia.md#6-reportes-pdf-n8n).

---

## 8. Asistente de datos del panel

```mermaid
sequenceDiagram
    actor A as Administración
    participant W as Panel · Asistente de datos
    participant N as n8n · webhook de chat
    participant DB as Supabase (solo lectura)

    A->>W: "¿Cuántas pensiones están vencidas?"
    alt VITE_N8N_CHAT_WEBHOOK_URL vacío
        W-->>A: Respuesta local (modo demo)
    else configurado
        W->>N: {session_id, mensaje, contexto}
        N->>DB: SELECT sobre tablas permitidas
        DB-->>N: Filas
        N-->>W: {reply, sugerencias, fuentes}
        W-->>A: Respuesta con las tablas consultadas
    end
```

El panel ya está listo; el workflow de n8n para esta pestaña todavía no está en el repositorio. Guía para crearlo: [`docs/n8n-reportes-y-chat.md`](n8n-reportes-y-chat.md#2-asistente-de-datos-chat).

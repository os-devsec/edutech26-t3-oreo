# Colegio 360 · Modo Retención

> **Seguimiento de pensiones, cobranza por WhatsApp y reportes en un clic.** Para colegios pequeños que hoy cobran con Excel, llamadas y papel, y que no se enteran de que una familia está por irse hasta que ya se fue.

![Hackathon EduTech 2026](https://img.shields.io/badge/Hackathon-EduTech%202026-C7F464?style=flat-square)
![Equipo](https://img.shields.io/badge/Equipo-3%20%C2%B7%20Oreo-4FD1C5?style=flat-square)
![Licencia](https://img.shields.io/badge/Licencia-MIT-blue?style=flat-square)
![Datos](https://img.shields.io/badge/Datos-100%25%20sint%C3%A9ticos-orange?style=flat-square)

**Colegio 360** es la solución del equipo **Oreo (Team 3)** para el Hackathon EduTech 2026. Une en un solo panel el estado de pago de cada familia, una cobranza automática y amable por WhatsApp, un radar que avisa qué familias necesitan atención y reportes PDF listos para dirección. Todo el prototipo usa el dataset sintético de la organización.

---

## Índice

- [El problema](#el-problema)
- [Qué hace Colegio 360](#qué-hace-colegio-360)
- [Ahorro de tiempo para administración y cobranza](#ahorro-de-tiempo-para-administración-y-cobranza)
- [Qué incluye y qué no](#qué-incluye-y-qué-no)
- [Arquitectura](#arquitectura)
- [Flujos principales](#flujos-principales)
- [Modelo de datos](#modelo-de-datos)
- [Cómo correrlo](#cómo-correrlo)
- [Estructura del repositorio](#estructura-del-repositorio)
- [Documentación](#documentación)
- [Datos](#datos)
- [Estado del proyecto](#estado-del-proyecto)
- [Equipo](#equipo)
- [Licencia](#licencia)

---

## El problema

En los colegios pequeños y medianos de la Sierra ecuatoriana, cobrar las pensiones es trabajo manual:

- **Seguimiento a ciegas.** El estado de pago vive en hojas de cálculo. Saber quién debe, cuánto y desde cuándo exige revisar familia por familia.
- **Cobranza uno a uno.** Secretaría llama o escribe a cada representante, anota promesas en papel y no tiene forma fácil de saber si se cumplieron.
- **Reportes que toman horas.** Cuando dirección pide un resumen de cartera o el caso de una familia, alguien tiene que juntar pagos, faltas y notas a mano.
- **Señales que nadie cruza.** La familia que se atrasa en pagos suele ser la misma cuyo hijo empezó a faltar o a bajar notas. Esas señales están en sistemas distintos y la alerta llega tarde.

En el dataset del hackathon (240 estudiantes, 204 familias, año lectivo 2025-2026):

| Señal | Dato |
| --- | ---: |
| Pensiones del año | 2.400 |
| Pensiones vencidas al corte | 74 |
| Monto en mora | **USD 12.108** |
| Familias en mora | **56 de 204 (27 %)** |
| Pagos después del día 10 | 83 de 1.126 (7,4 %) |

**Job to be done de administración y cobranza:** *"Quiero saber en todo momento quién debe y por qué, que los recordatorios y acuerdos de pago ocurran solos, y tener el reporte listo cuando me lo piden, sin perseguir cuotas una por una."*

## Qué hace Colegio 360

| # | Módulo | Qué resuelve | Cómo funciona |
| --- | --- | --- | --- |
| 1 | **Seguimiento de pagos y promesas** | Ver en un solo lugar qué se debe, qué se prometió pagar y qué se cumplió | Panel web con el libro de promesas: filtros por estado, familia y fechas, registro de abonos y edición con auditoría |
| 2 | **Cobranza automática por WhatsApp** | Dejar de escribir y llamar a cada familia | n8n envía el recordatorio del mes y, si no se pagó, ofrece **pagar hoy, prórroga o fraccionar en dos**. La respuesta de la familia crea la promesa de pago sin intervención humana |
| 3 | **Asistente por WhatsApp para familias** | Responder dudas de pago sin ocupar a secretaría | Chatbot con IA (Gemini) que responde solo con los datos de esa familia y entiende texto, botones y notas de voz |
| 4 | **Radar de permanencia** | Detectar a tiempo las familias que necesitan una conversación | Cada noche cruza mora, asistencia, notas y hermanos y calcula un puntaje 0–100 por familia, con los factores que lo explican |
| 5 | **Reportes PDF en un clic** | Entregar a dirección el estado general o el caso de una familia sin armarlo a mano | Botones **Generar reporte general** e **individual** en el panel. n8n consulta la base, arma el PDF y se descarga en la computadora de quien hizo clic |
| 6 | **Asistente de datos (panel)** | Hacer preguntas sobre la cartera en lenguaje natural | Pestaña de chat en el panel conectada a un webhook de n8n (funciona en modo demo mientras no se configure) |

### Reglas que no se negocian

- La IA **conversa y resume**; no decide. El puntaje del radar es una fórmula auditable, no una predicción.
- Máximo **2 promesas por pensión**. Dos promesas incumplidas **escalan a una persona**.
- Toda acción automática o manual deja una fila en `auditoria`.
- El navegador nunca recibe secretos: los tokens viven en la API y en n8n.
- Los datos de la demo son sintéticos. Nunca datos reales de menores.

## Ahorro de tiempo para administración y cobranza

| Tarea | Antes | Con Colegio 360 |
| --- | --- | --- |
| Saber quién debe y cuánto | Revisar la hoja de cálculo familia por familia | Panel con la cartera y el radar ordenados por prioridad |
| Recordar el pago del mes | Llamadas y mensajes manuales | Recordatorio automático por WhatsApp los días 5, 10, 15, 20 y 25 |
| Negociar un acuerdo | Conversación uno a uno y nota en papel | La familia elige una opción por WhatsApp y la promesa queda registrada |
| Verificar si se cumplió la promesa | Revisar a mano en la fecha | Se marca cumplida o incumplida automáticamente cada día |
| Decidir a quién llamar en persona | Intuición o cuando ya es tarde | Solo los casos escalados (2 incumplidas o aviso final) llegan a secretaría |
| Responder "¿cuánto debo?" | Secretaría busca y contesta | El chatbot responde con los datos de esa familia |
| Preparar un reporte para dirección | Juntar pagos, faltas y notas a mano | PDF general o por familia en un clic |
| Justificar una decisión | Memoria de quien la tomó | Historial en `auditoria` con actor, fecha y detalle |

> El equipo todavía no midió el tiempo real ahorrado en un colegio. La tabla describe qué tareas pasan de manuales a automáticas en el prototipo.

## Qué incluye y qué no

**Incluye (implementado en este repositorio):**

- Esquema PostgreSQL/Supabase con tablas, vistas y funciones de cobranza (`supabase/colegio/`).
- API FastAPI única (`src/main.py`) con los módulos de cobranza, pensiones, notificaciones, radar de permanencia y reportes.
- Panel web React + TypeScript (`src/web/`) con tres pestañas: **Promesas**, **Radar de permanencia** y **Asistente de datos**.
- Workflows de n8n: radar diario, cobranza programada, chatbot de WhatsApp y reporte PDF (`n8n/`).
- Guía de despliegue en AWS (`docs/aws-deploy.md`).

**No incluye:**

- **Cobro con tarjeta o pasarela de pagos.** Los pagos se registran en el colegio (secretaría o transferencia); el sistema no mueve dinero.
- **Matrícula digital ni contratos.** La solución trabaja solo con pensiones.
- **Becas automáticas.** La tabla `propuesta_beca` existe, pero ningún flujo propone ni aplica becas todavía.
- **Predicción de deserción con machine learning.** El dataset no tiene etiqueta de retiro; el radar es un puntaje explicable por reglas.
- **Inicio de sesión y roles.** El panel de la demo está abierto a propósito; es lo primero que hay que agregar antes de usar datos reales.

## Arquitectura

```mermaid
flowchart TB
    ADM["Administración y cobranza"]
    FAM["Familias"]

    WEB["Panel web<br/>Promesas · Radar · Reportes · Asistente"]
    WA["WhatsApp · WaFloW"]

    API["API FastAPI<br/>cobranza · radar · reportes"]
    N8N["n8n<br/>radar diario · cobranza · chatbot · reporte PDF"]

    DB[("Supabase · PostgreSQL<br/>pensiones, casos, promesas, auditoría")]
    EXT["Gemini (chatbot) · Gotenberg (PDF)"]

    ADM --> WEB
    FAM <--> WA
    WEB --> API
    WA <--> N8N
    API <-->|"radar y reportes"| N8N
    API --> DB
    N8N --> DB
    N8N --> EXT
```

El diagrama detallado, con cada módulo de la API y cada workflow, está en [`docs/flujos.md`](docs/flujos.md#1-arquitectura).

| Componente | Responsabilidad |
| --- | --- |
| **Panel web** (`src/web`) | Pantallas para administración: libro de promesas, radar por familia, botones de reporte y chat de datos. No guarda secretos. |
| **API FastAPI** (`src`) | Lectura y edición para el panel, cálculo del radar, generación de reportes vía n8n y auditoría. Una sola app monta todos los módulos. |
| **Supabase / PostgreSQL** | Fuente de verdad: pensiones, casos, conversaciones, promesas, notificaciones y auditoría. Las reglas de cobranza viven en funciones SQL (`05_cobranza_funciones.sql`). |
| **n8n** | Orquesta lo programado y lo conversacional: radar diario, recordatorios, chatbot y PDF. Entra a la base con el rol `n8n_app` de permisos mínimos. |
| **WaFloW (WhatsApp)** | Canal con las familias: mensajes, botones y notas de voz. |
| **Gemini** | Responde preguntas de la familia en el chatbot y transcribe audios. No decide promesas ni montos. |
| **Gotenberg** | Convierte el HTML del reporte en PDF. |

## Flujos principales

### Un mes de cobranza

```mermaid
flowchart LR
    D5["Día 5<br/>Recordatorio:<br/>vence el 10"] --> D10{"Día 10<br/>¿Pagó?"}
    D10 -->|"sí"| OK["Pensión pagada"]
    D10 -->|"no"| OF["Oferta por WhatsApp<br/>1 · pagar hoy<br/>2 · prórroga al 15<br/>3 · 50 % al 15 + 50 % al 20"]
    OF --> PR["Promesa(s) de pago<br/>registradas"]
    PR --> D15["Día 15<br/>Vence hoy tu compromiso"]
    D15 --> D20["Día 20<br/>Recuerda pagar<br/>(2.ª cuota)"]
    D20 --> D25["Día 25<br/>Aviso final"]
    D25 --> ESC["Escala a secretaría"]
    PR -.->|"2 incumplidas"| ESC
```

Cada día, antes de enviar mensajes, la función `cobranza_del_dia` marca como **cumplidas** o **incumplidas** las promesas vencidas y escala las familias con dos incumplidas.

### Reporte PDF en un clic

```mermaid
sequenceDiagram
    actor A as Administración
    participant W as Panel web
    participant API as API FastAPI
    participant N as n8n · 08
    participant DB as Supabase
    participant G as Gotenberg

    A->>W: Clic en "Generar reporte"
    W->>API: POST /api/reportes {tipo, representante_codigo?}
    API->>API: Valida y verifica que la familia exista
    API->>N: POST webhook + X-Webhook-Secret
    N->>DB: Consulta general o de la familia
    DB-->>N: datos (jsonb)
    N->>G: HTML del reporte
    G-->>N: PDF
    N-->>API: application/pdf
    API->>DB: auditoria · reporte_generado
    API-->>W: PDF (attachment)
    W-->>A: Se descarga el archivo
```

Los diagramas de todos los flujos (radar nocturno, cobranza, chatbot, promesas, reportes y asistente de datos) están en [`docs/flujos.md`](docs/flujos.md).

## Modelo de datos

```mermaid
erDiagram
    REPRESENTANTE ||--o{ ESTUDIANTE : "responde por"
    ESTUDIANTE ||--o{ PENSION : tiene
    ESTUDIANTE ||--o{ ASISTENCIA : registra
    ESTUDIANTE ||--o{ NOTA : obtiene
    REPRESENTANTE ||--o{ CASO_PERMANENCIA : "un caso por familia"
    CASO_PERMANENCIA ||--o{ CONVERSACION_COBRANZA : contiene
    CONVERSACION_COBRANZA ||--o{ PROMESA_PAGO : genera
    PENSION ||--o{ PROMESA_PAGO : cubre
    REPRESENTANTE ||--o{ NOTIFICACION : recibe
    CASO_PERMANENCIA ||--o{ PROPUESTA_BECA : "propone (futuro)"
```

La familia (representante) es la unidad de decisión: los casos, la cobranza y los reportes se agrupan por familia, no por cuota. ERD completo, columnas, restricciones, vistas, funciones y catálogo de auditoría: [`docs/modelo-datos.md`](docs/modelo-datos.md).

## Cómo correrlo

### Requisitos

- Python 3.11+ y Node.js 20+
- Un proyecto de Supabase (o PostgreSQL 14+)
- n8n (self-hosted o Railway) para los workflows
- Opcional para la demo completa: cuenta de WaFloW (WhatsApp), API key de Gemini y un contenedor Gotenberg

### 1. Base de datos

En el SQL Editor de Supabase, ejecuta en orden los scripts de [`supabase/colegio/`](supabase/colegio), desde el `03`:

| Script | Qué hace |
| --- | --- |
| `03_permanencia.sql` | Modelo de Modo Retención: tablas, vistas del radar y seguridad (rol `n8n_app`, RLS). **Reemplaza** el esquema anterior de `01`/`02` |
| `04_carga_permanencia.sql` | Carga los CSV del dataset desde el repositorio público |
| `05_cobranza_funciones.sql` | Reglas de la cobranza por WhatsApp |
| `06_ficha_familia_y_seguridad.sql` | Ficha familiar para el chatbot |
| `07_familia_demo.sql` | Familia de demostración (`REP-900`); cambia el teléfono por el que recibirá los mensajes |

`01_esquema.sql` y `02_carga_datos.sql` son el esquema de la versión anterior (con matrícula y pasarela); se conservan como referencia.

Luego aplica la migración de la API y, si quieres, los casos de demo:

```bash
cd src
python -m shared.db.migrate
python -m shared.db.seed_demo
```

### 2. API

```bash
cd src
python -m venv .venv
.venv\Scripts\activate        # Linux/macOS: source .venv/bin/activate
pip install -r requirements.txt
cp .env.example .env          # completa DATABASE_URL, INTERNAL_API_TOKEN y N8N_*
uvicorn main:app --reload --port 8000
```

Documentación interactiva en <http://localhost:8000/docs>. Salud: `/health`; base lista: `/ready`.

### 3. Panel web

```bash
cd src/web
npm install
npm run dev
```

Abre <http://localhost:5173>. `VITE_API_URL` apunta a la API (por defecto `http://localhost:8000`).

### 4. n8n

Importa los workflows de [`n8n/`](n8n) y configura las credenciales (Supabase `n8n_app`, WaFloW, Gemini y el Header Auth del reporte). Pasos y variables en [`n8n/README.md`](n8n/README.md).

### Despliegue

Guía paso a paso para EC2 (API), S3 + CloudFront (panel) y n8n: [`docs/aws-deploy.md`](docs/aws-deploy.md).

## Estructura del repositorio

```text
.
├── README.md                 # este documento
├── PRIOR_WORK.md             # trabajo previo y de terceros
├── AI_USAGE.md               # uso de IA en el desarrollo y en el producto
├── compose.radar.yml         # API + panel (+ n8n opcional) en contenedores
├── docs/
│   ├── flujos.md             # diagramas de todos los flujos
│   ├── modelo-datos.md       # ERD, reglas, vistas y auditoría
│   ├── n8n-reportes-y-chat.md# cableado de reportes PDF y asistente de datos
│   └── aws-deploy.md         # despliegue
├── supabase/colegio/         # scripts SQL en orden de ejecución
├── n8n/                      # workflows exportados y su guía
├── data/                     # dataset sintético, sin modificar
└── src/
    ├── main.py               # app FastAPI única
    ├── api/                  # cobranza, pensiones, notificaciones, radar_permanencia, reportes
    ├── integrations/         # cliente de webhooks de n8n
    ├── shared/               # config, BD, modelos, seguridad, auditoría y migraciones
    ├── docs/                 # contratos técnicos (radar y cobranza)
    ├── tests/
    └── web/                  # panel React + TypeScript
```

## Documentación

| Documento | Para qué sirve |
| --- | --- |
| [`docs/flujos.md`](docs/flujos.md) | Diagramas de arquitectura y de cada flujo |
| [`docs/modelo-datos.md`](docs/modelo-datos.md) | Modelo de datos, reglas y auditoría |
| [`n8n/README.md`](n8n/README.md) | Workflows, credenciales y cómo importarlos |
| [`docs/n8n-reportes-y-chat.md`](docs/n8n-reportes-y-chat.md) | Detalle técnico de los botones de reporte y del asistente de datos |
| [`src/API.md`](src/API.md) | Endpoints de la API |
| [`src/docs/radar-permanencia.md`](src/docs/radar-permanencia.md) | Fórmula del radar y contrato del reporte PDF |
| [`src/docs/n8n-cobranza.md`](src/docs/n8n-cobranza.md) | Contrato inicial de cobranza y promesas (las reglas vigentes están en `supabase/colegio/05_cobranza_funciones.sql`) |
| [`docs/aws-deploy.md`](docs/aws-deploy.md) | Despliegue en AWS |

## Datos

**Todos los datos son sintéticos.** Fueron generados con una semilla fija por la organización del Hackathon EduTech 2026 y no corresponden a personas reales. Licencia del dataset: **CC0 / dominio público**.

- Origen, diccionario y advertencias: [`data/README.md`](data/README.md)
- ZIP original sin modificar: `data/_source/dataset-ficticio-colegio.zip`
- No se deben subir datos reales de estudiantes, representantes ni menores de edad al repositorio.

## Estado del proyecto

| Entregable | Estado |
| --- | --- |
| Esquema Supabase, vistas y funciones de cobranza | ✅ Listo |
| API FastAPI (cobranza, pensiones, notificaciones, radar, reportes) | ✅ Listo |
| Panel web: promesas, radar y asistente de datos | ✅ Listo |
| Workflow 06 · Radar diario | ✅ Listo |
| Workflows 06 · Chatbot y 07 · Cobranza programada | ✅ En producción (n8n en Railway) |
| Workflow 08 · Reporte PDF | ✅ Listo para importar (requiere Gotenberg) |
| Workflow del asistente de datos del panel | ⏳ Por configurar (el panel funciona en modo demo) |
| Becas y fondo de permanencia | ⏳ Fuera del alcance actual |
| Login y roles | ⏳ Pendiente antes de usar datos reales |
| Diagrama de arquitectura (`docs/arquitectura.png`) y pitch (`docs/pitch.pdf`) | ⏳ Corresponden a la versión anterior; el diagrama vigente está en este README |

## Equipo

**Equipo 3 · Oreo**

| Integrante | Rol | GitHub |
| --- | --- | --- |
| _Completar_ | Producto / liderazgo | _@usuario_ |
| _Completar_ | Frontend / UX | _@usuario_ |
| _Completar_ | Backend / automatización | _@usuario_ |
| _Completar_ | Datos / IA | _@usuario_ |

> Reemplaza esta tabla con los nombres, roles y usuarios reales antes de la entrega.

## Licencia

Este proyecto está bajo la licencia **MIT**. Ver [`LICENSE`](LICENSE).

El dataset sintético se distribuye bajo **CC0** según lo indicado por la organización. Las marcas y servicios de terceros (n8n, WhatsApp, WaFloW, Supabase, Google Gemini, Gotenberg) pertenecen a sus respectivos dueños.

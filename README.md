# Colegio 360 · `edutech26-t3-oreo`

> Operación escolar automatizada de punta a punta: matrícula digital, contratos con validación por IA, cobro de pensiones, mensajería con familias y dashboard administrativo.

![Hackathon EduTech 2026](https://img.shields.io/badge/Hackathon-EduTech%202026-C7F464?style=flat-square)
![Equipo](https://img.shields.io/badge/Equipo-3%20%C2%B7%20Oreo-4FD1C5?style=flat-square)
![Licencia](https://img.shields.io/badge/Licencia-MIT-blue?style=flat-square)
![Datos](https://img.shields.io/badge/Datos-100%25%20sint%C3%A9ticos-orange?style=flat-square)

**Colegio 360** es el nombre de trabajo de la solución del equipo **Oreo (Team 3)** para el Hackathon EduTech 2026. El prototipo usa exclusivamente el dataset sintético provisto por la organización.

---

## Índice

- [Problema](#problema)
- [Usuario](#usuario)
- [Solución](#solución)
- [Arquitectura](#arquitectura)
- [Cómo correrlo](#cómo-correrlo)
- [Estructura del repositorio](#estructura-del-repositorio)
- [Datos](#datos)
- [Estado del proyecto](#estado-del-proyecto)
- [Equipo](#equipo)
- [Licencia](#licencia)

---

## Problema

Los colegios pequeños y medianos de la Sierra ecuatoriana operan su parte administrativa con una mezcla de Excel, WhatsApp y papel. Eso genera cuatro dolores concretos:

1. **Cobranza manual y reactiva.** Conciliar cientos de pensiones al mes, detectar mora y perseguir pagos uno por uno consume el tiempo del personal administrativo. En el dataset hay **2.400 registros de pensión** para solo **240 estudiantes** en un año lectivo.
2. **Matrícula con papeleo disperso.** Los representantes envían documentos por WhatsApp o correo; secretaría los reenvía, los archiva y transcribe. Los contratos llegan incompletos, sin firma o con datos que no coinciden.
3. **Comunicación tardía y repetitiva.** Las familias no saben con certeza cuándo vence la pensión, si el pago se registró o cómo va el estudiante. El personal responde las mismas preguntas decenas de veces.
4. **Datos sin una vista única.** Notas, asistencia, pensiones y datos del representante viven en archivos separados. Cuando un estudiante necesita apoyo, nadie ve el panorama completo a tiempo.

**Costo del statu quo:** horas administrativas perdidas, mora que se descubre tarde, contratos observados y familias que se enteran de los problemas cuando ya escalaron.

## Usuario

| Prioridad | Usuario | Necesidad principal |
| --- | --- | --- |
| **Primario** | Personal administrativo y financiero del colegio (secretaría, cobranzas, bienestar) | Automatizar cobros y matrícula, y tener una vista única para hacer seguimiento sin saltar entre archivos. |
| **Secundario** | Representantes / padres de familia | Matricularse en línea, firmar el contrato sin imprimir, pagar y recibir información clara y oportuna. |
| **Terciario** | Dirección del colegio | Ver indicadores de cartera, matrícula y riesgo estudiantil para tomar decisiones. |

**Job to be done:** *"Quiero que la operación administrativa del colegio se cobre, se documente y se comunique sola, para dedicar el tiempo a los estudiantes y no al papeleo."*

> El colegio del dataset tiene 240 estudiantes de 8vo EGB a 3ro BGU, dos paralelos por curso, año lectivo 2025-2026 (régimen Sierra). Es un tamaño realista para el usuario objetivo: una administración pequeña, no un departamento de TI.

## Solución

Colegio 360 cubre el ciclo administrativo completo con seis módulos conectados por **n8n**:

| # | Módulo | Qué hace | Automatización |
| --- | --- | --- | --- |
| 1 | **Matrícula digital** | Formulario público, carga de documentos y generación del contrato en PDF con los datos del estudiante y del representante. | Validación de campos y creación del expediente. |
| 2 | **Firma y validación con IA** | El representante firma electrónicamente; una IA multimodal revisa que el PDF esté firmado, que los datos coincidan y que no falten páginas. | Clasificación `válido / observado` con motivos; un humano aprueba el caso final. |
| 3 | **Cobros automáticos** | Link de pago por pensión, webhook de la pasarela, conciliación del pago y reintentos. | Recordatorios T-5 y T-1, confirmación inmediata, alerta de mora. |
| 4 | **Mensajería con familias** | WhatsApp y correo para recordatorios, confirmaciones, pagos fallidos y observaciones de contrato. | Plantillas aprobadas y registro de cada envío. |
| 5 | **Chatbot de padres** | Responde preguntas frecuentes con el contexto del estudiante: estado de pensión, notas, horarios, contacto. | Escalamiento a un humano cuando no está seguro. |
| 6 | **Dashboard administrativo** | Vista por estudiante y por familia: notas, asistencia, pensiones, contrato, representante y botón de contacto. | Alertas de cartera y de estudiantes que requieren seguimiento. |

### Flujo principal

```text
Familia se matricula en el portal
        │
        ▼
Sube documentos ──► Se genera el contrato PDF
        │
        ▼
Firma electrónica ──► IA valida firma y datos ──► Administración aprueba
        │
        ▼
n8n activa el plan de cobros y mensajes
        │
        ├──► Recordatorio T-5 / T-1 por WhatsApp o correo
        ├──► Pago en pasarela ──► webhook ──► conciliación
        ├──► Confirmación o aviso de pago fallido
        └──► Dashboard actualizado + alertas de mora
```

## Arquitectura

![Diagrama de arquitectura](docs/arquitectura.png)

**Componentes:**

- **Portal web y dashboard:** experiencia para familias y personal administrativo.
- **n8n:** orquestador de recordatorios, webhooks de pago, validación de contratos y mensajería. Los workflows exportados están en [`n8n/`](n8n/).
- **PostgreSQL / Supabase:** estudiantes, representantes, pensiones, contratos, notificaciones y auditoría. Storage para PDFs firmados y documentos.
- **Pasarela de pagos:** cobro y webhook de confirmación (proveedor local a definir: Payphone, Kushki o Datafast).
- **WhatsApp Cloud API + SMTP:** entrega de mensajes y correos.
- **IA / LLM:** validación del contrato firmado y chatbot de padres. Las claves viven en el backend, nunca en el navegador.

**Decisiones de diseño:**

- n8n concentra la automatización para que el equipo pueda iterar sin recompilar la app.
- La IA **no aprueba sola**: emite un veredicto con motivos y el personal confirma. Un falso positivo en un contrato tiene consecuencias legales.
- Los webhooks se validan con secreto compartido; en producción se reemplaza por HMAC con el cuerpo crudo.
- Todo dato del prototipo es sintético. No se cargan datos reales de menores.

## Radar de Permanencia

El MVP de seguimiento familiar usa una API FastAPI independiente, un panel React
con TypeScript y las tablas escolares existentes de PostgreSQL. La guía de
configuración, fórmula inicial y comandos está en
[`src/api/radar_permanencia/README.md`](src/api/radar_permanencia/README.md).

## Cómo correrlo

### Requisitos

- Node.js 20+ (para n8n y la app web)
- Docker (opcional, recomendado para n8n) o `npx n8n`
- Python 3.11+ (opcional, para verificar los CSV)
- Cuentas o credenciales de: n8n, PostgreSQL/Supabase, WhatsApp Cloud API, pasarela de pagos y un proveedor de LLM

### 1. Clonar y configurar variables

```bash
git clone <URL-DEL-REPO>
cd edutech26-t3-oreo
cp .env.example .env
```

En Windows PowerShell:

```powershell
Copy-Item .env.example .env
```

Completa `.env` con tus credenciales. **Nunca** subas `.env` al repositorio.

### 2. Verificar el dataset

Los CSV ya están en [`data/`](data/). Para confirmar que están completos:

```bash
python - <<'PY'
import csv
from pathlib import Path

for path in sorted(Path("data").glob("*.csv")):
    with path.open(encoding="utf-8") as f:
        rows = sum(1 for _ in f) - 1
    print(f"{path.name:20} {rows:>6} filas")
PY
```

En PowerShell:

```powershell
Get-ChildItem data\*.csv | ForEach-Object {
  $rows = (Get-Content $_.FullName | Measure-Object -Line).Lines - 1
  "{0,-20} {1,6} filas" -f $_.Name, $rows
}
```

Salida esperada: 240 estudiantes, 18.480 asistencias, 10.080 notas, 2.400 pensiones, 420 bloques de horario y 14 docentes.

### 3. Levantar n8n e importar los workflows

Con Docker:

```bash
docker run -it --rm \
  --name n8n \
  -p 5678:5678 \
  -v n8n_data:/home/node/.n8n \
  -e N8N_ENCRYPTION_KEY="$N8N_ENCRYPTION_KEY" \
  docker.n8n.io/n8nio/n8n
```

O sin Docker:

```bash
npx n8n
```

Abre `http://localhost:5678`, ve a **Workflows → Import from File** e importa los JSON de [`n8n/`](n8n/). Luego configura las variables de entorno de n8n (`APP_URL`, `INTERNAL_API_TOKEN`, `WHATSAPP_*`, `OPENAI_*`). El detalle está en [`n8n/README.md`](n8n/README.md).

### 4. Probar un webhook de pago

Con n8n corriendo y el workflow `02 · Webhook de pagos` activo:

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

La respuesta esperada es `{"ok": true}` y el flujo dispara la confirmación por WhatsApp y el registro en el backend.

> En PowerShell, usa `$env:N8N_WEBHOOK_SECRET` en lugar de `$N8N_WEBHOOK_SECRET`.

### 5. App web

El código de la aplicación se integra en [`src/`](src/). La estructura de módulos y las convenciones están descritas en [`src/README.md`](src/README.md). Cuando el `package.json` esté disponible:

```bash
cd src
npm install
npm run dev
```

> **Estado actual:** el repositorio deja listos el dataset, la documentación, el diagrama, el pitch y los workflows de n8n. La app web es el siguiente entregable; `src/` ya tiene la separación de módulos para incorporarla.

## Estructura del repositorio

```text
.
├── README.md            # problema, usuario, solución, cómo correrlo, equipo
├── PRIOR_WORK.md        # todo lo que no se escribió en el evento
├── AI_USAGE.md          # herramientas de IA y para qué se usaron
├── LICENSE              # MIT
├── .env.example         # variables necesarias, sin valores reales
├── .gitignore
├── docs/
│   ├── arquitectura.png # diagrama de la solución
│   └── pitch.pdf        # presentación del Show and Tell
├── n8n/
│   ├── README.md
│   ├── 01-recordatorios-pago.json
│   ├── 02-webhook-pagos.json
│   ├── 03-validacion-contrato-ia.json
│   └── 04-chatbot-padres.json
├── data/
│   ├── README.md        # origen y confirmación de datos sintéticos
│   ├── README-original.md
│   ├── estudiantes.csv
│   ├── asistencia.csv
│   ├── notas.csv
│   ├── pensiones.csv
│   ├── horarios.csv
│   ├── docentes.csv
│   └── _source/         # ZIP original provisto por la organización
└── src/
    ├── README.md        # mapa de módulos y convenciones
    ├── web/             # portal de matrícula + dashboard
    ├── api/             # endpoints y webhooks
    ├── ai/              # validación de contratos + chatbot
    │   └── prompts/     # prompts versionados
    ├── integrations/    # pagos, WhatsApp, correo, storage
    └── shared/          # tipos, validaciones y utilidades
```

## Datos

**Todos los datos son sintéticos.** Fueron generados con una semilla fija por la organización del Hackathon EduTech 2026 y no corresponden a personas reales. Licencia del dataset: **CC0 / dominio público**.

- Origen, diccionario y advertencias: [`data/README.md`](data/README.md)
- ZIP original sin modificar: `data/_source/dataset-ficticio-colegio.zip`
- No se deben subir datos reales de estudiantes, representantes ni menores de edad al repositorio.

## Estado del proyecto

| Entregable | Estado |
| --- | --- |
| Dataset sintético ordenado en `data/` | ✅ Listo |
| Documentación (README, prior work, AI usage) | ✅ Listo |
| Diagrama de arquitectura | ✅ Listo |
| Pitch del Show and Tell | ✅ Listo |
| Workflows de n8n exportados | ✅ Listos para importar |
| App web (matrícula + dashboard) | 🟡 Pendiente de integrar en `src/` |
| Integración real con pasarela y WhatsApp | ⏳ Requiere credenciales |
| Validación de contratos con IA en producción | ⏳ Requiere revisión humana y pruebas |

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

El dataset sintético se distribuye bajo **CC0** según lo indicado por la organización del hackathon. Las marcas y servicios de terceros (n8n, WhatsApp, Supabase, proveedores de pago y LLM) pertenecen a sus respectivos dueños.

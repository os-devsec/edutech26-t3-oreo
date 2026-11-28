# Front de cobranza y permanencia · Colegio 360

Panel en Vite + React + TypeScript para gestionar promesas de pago y revisar el radar de permanencia **en la misma pantalla**. Consume la API FastAPI de `src/` (todos los servicios montados en `main.py`).

## Requisitos

- Node.js 20+
- API corriendo en `http://localhost:8000` (o la URL que configures)

## Desarrollo

```bash
cd src/web
npm install
cp .env.example .env
npm run dev
```

Abre `http://localhost:5173`.

`VITE_API_URL` define la base de la API. Por defecto usa `http://localhost:8000`.

> Si la página se ve sin estilos (texto plano, sin tarjetas ni colores), el dev server quedó con el CSS sin procesar de una configuración anterior. Detén `npm run dev`, borra `node_modules/.vite` y vuelve a iniciarlo. El build de producción (`npm run build`) no tiene este problema.

## Build de producción

```bash
npm run build
```

El resultado queda en `dist/`. Es un sitio estático: súbelo a un bucket S3 con hosting estático (o CloudFront).

```bash
aws s3 sync dist/ s3://<bucket>/ --delete
```

Antes de publicar, crea `.env.production` con la URL pública de la API:

```bash
VITE_API_URL=https://api.tudominio.com
```

Vite inyecta esa variable en tiempo de build, así que vuelve a compilar si cambia.

## Asistente de datos (chat con n8n)

La tercera pestaña envía cada mensaje a un webhook de n8n. Copia `.env.example` y completa:

```env
VITE_N8N_CHAT_WEBHOOK_URL=https://n8n.tudominio.com/webhook/<id>
# opcional, solo para la demo:
VITE_N8N_CHAT_TOKEN=
```

Si la URL está vacía, el panel funciona en **modo demo** con respuestas locales y la etiqueta `n8n · pendiente`. Cuando la URL está configurada, la etiqueta cambia a `n8n · conectado` y el front envía:

```json
{
  "session_id": "<uuid>",
  "mensaje": "¿cuántas pensiones están vencidas?",
  "contexto": { "modulo": "cobranza-permanencia" }
}
```

El webhook debe responder JSON con `reply` (obligatorio) y, opcionalmente, `sugerencias` y `fuentes` (arrays de strings). El contrato completo está en `docs/n8n-reportes-y-chat.md`.

> `VITE_*` se inyecta en el bundle: **no pongas secretos reales ahí**. Para producción, apunta el front a un endpoint propio (BFF) que añada el token en el servidor.

## Estructura TypeScript

```text
src/
├── App.tsx                 # página única: pestañas y salto radar → promesas
├── main.tsx                # QueryClientProvider + entrada React
├── api/                    # clientes tipados de promesas, radar y chat
├── hooks/                  # useQuery/useMutation por módulo
├── components/             # tabla, filtros, KPIs, chat, diálogos y estados
├── pages/RadarDashboard.tsx# panel del radar dentro de la misma página
└── types.ts                # contratos compartidos con la API
```

## CORS

La API permite todos los orígenes en la demo (`CORS_ORIGINS=*`). En producción restringe el valor al dominio del front:

```env
CORS_ORIGINS=https://cobranza.tudominio.com
```

## Qué incluye

- **Libro de promesas:** KPIs, búsqueda, filtros por estado y vencidas, tabla responsive con representante, estudiante, pensión, compromiso, abono y saldo.
- **Edición:** monto, fecha de compromiso, estado, monto abonado y fecha de abono, con validaciones y auditoría.
- **Radar de permanencia:** resumen de la última corrida, filtros por nivel/estado/búsqueda, puntaje y factores por familia, seguimiento editable y detalle con auditoría.
- **Integración:** desde cada familia del radar se abre el listado de promesas filtrado por `caso_id`, sin salir de la página.
- **Asistente de datos:** pestaña de chat que dispara un webhook de n8n (IA + Supabase) con modo demo incluido.
- Avisos de éxito/error y estados de carga/vacío en ambos módulos.

## Seguridad

Este front no tiene autenticación por decisión de la demo. Cualquiera con la URL puede leer y editar promesas y cambiar el seguimiento del radar. Antes de usarlo fuera del hackathon, agrega login (Cognito, Auth0 o el proveedor que uses) y protege los endpoints de escritura. El cálculo del radar (`POST /api/v1/radar/calculate`) ya exige token interno.

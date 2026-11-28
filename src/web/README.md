# Front de cobranza · Colegio 360

Panel en Vite + React + TypeScript para revisar promesas de pago, ver al representante asociado y editar cada acuerdo. Consume la API FastAPI de `src/`.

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

## CORS

La API permite todos los orígenes en la demo (`CORS_ORIGINS=*`). En producción restringe el valor al dominio del front:

```env
CORS_ORIGINS=https://cobranza.tudominio.com
```

## Qué incluye

- KPIs de promesas: pendientes, cumplidas, incumplidas, escaladas y saldo por cobrar.
- Búsqueda por representante, estudiante o código.
- Filtros por estado y por promesas vencidas.
- Tabla responsive (tarjetas en móvil) con representante, estudiante, pensión, compromiso, estado, abono y saldo.
- Edición de monto, fecha de compromiso, estado, monto abonado y fecha de abono.
- Atajo para registrar el pago total.
- Validaciones alineadas con la API y avisos de éxito/error.

## Seguridad

Este front no tiene autenticación por decisión de la demo. Cualquiera con la URL puede leer y editar promesas. Antes de usarlo fuera del hackathon, agrega login (Cognito, Auth0 o el proveedor que uses) y protege los endpoints de escritura.

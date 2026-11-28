# Contrato del radar de permanencia

El radar consulta **todos los estudiantes con representante** de Supabase, agrupa a los hermanos por `representante_codigo` y publica un caso por familia en `caso_permanencia`. La lectura y el seguimiento los hace el mismo front de cobranza; el cálculo lo dispara el workflow nocturno de n8n.

## 1. Señales que lee

| Señal | Origen en Supabase | Métrica por estudiante |
| --- | --- | --- |
| Pensiones | `pension` | Cuotas con `estado = 'vencido'`: `meses_mora` (meses distintos), `cuotas_vencidas` y `monto_vencido`. Los pagos tardíos son `fecha_pago > fecha_vencimiento` dentro de los 90 días previos al **último `fecha_pago` cargado**. |
| Asistencia | `v_tendencia_asistencia` | `tendencia_faltas`: porcentaje de `ausente` del último mes con datos menos el del mes anterior. La vista ancla `mes_referencia` a `date_trunc('month', max(asistencia.fecha))`, así que la señal no se pierde aunque el dataset no llegue a la fecha actual. |
| Notas | `v_tendencia_notas` | `caida`: promedio del parcial anterior menos el promedio del último parcial. |
| Hermanos | `estudiante` + `representante` | Se incluyen todos los estudiantes con `representante_codigo` válido; no se filtra por una fecha relativa a hoy. |

La API enriquece cada caso con datos vigentes de la BD: nombre/teléfono/correo del representante y código, nombre, curso, paralelo y estado de cada estudiante. `summary` expone `fecha_datos` (`MAX(asistencia.fecha)`) para que el panel indique hasta cuándo llegan las señales escolares.

> El dataset de asistencia va de `2025-09-01` a `2025-12-19`. Por eso las ventanas relativas a `today()` devolvían cero faltas: se usan las vistas ancladas al último dato, no a la fecha de ejecución.

## 2. Puntaje por familia

Cada factor se calcula por estudiante y se toma el **máximo entre hermanos** para no penalizar a una familia solo por tener más hijos.

```text
puntaje_pensiones  = min(50, meses_mora * 10 + pagos_tardios_90_dias * 2)
puntaje_asistencia = min(30, max(0, tendencia_faltas * 1.5))
puntaje_notas      = min(20, max(0, caida * 4))

puntaje_riesgo = min(100, pensiones + asistencia + notas)

nivel = "alto"  si puntaje_riesgo >= 60
        "medio" si puntaje_riesgo >= 30
        "bajo"  en caso contrario
```

El JSON `factores` de `caso_permanencia` guarda:

```json
{
  "modelo": "mvp-1",
  "puntaje_pensiones": 22,
  "puntaje_asistencia": 30,
  "puntaje_notas": 1.52,
  "meses_mora": 2,
  "cuotas_vencidas": 2,
  "monto_vencido": 370.0,
  "pagos_tardios_90_dias": 1,
  "cambio_faltas_puntos_porcentuales": 22.2,
  "descenso_promedio": 0.38
}
```

Los casos sembrados para la demo conservan su `origen` en `factores`. Las versiones anteriores del contrato se normalizan en la lectura para que el front siempre reciba las claves nuevas.

## 3. Cómo publicar el cálculo

1. **Recomendada:** n8n llama a `POST /api/v1/radar/calculate` con el token interno. La API calcula, crea o actualiza el caso vigente de cada familia y deja auditoría. Es la ruta que usa el workflow `06_radar_permanencia_diario.json`. Sin parámetros, recalcula todas las familias.
2. Si el workflow ya calcula el puntaje, puede escribir directo en Supabase respetando el JSON de `factores` y el `nivel` de la sección anterior. La API solo consume `caso_permanencia`.

Para sembrar los casos faltantes **sin sobrescribir los 6 de demo** se ejecuta una sola vez:

```http
POST /api/v1/radar/calculate?solo_nuevos=true
Authorization: Bearer <INTERNAL_API_TOKEN>
```

Con `solo_nuevos=true` las familias que ya tienen caso se dejan intactas y solo se insertan las ausentes. La respuesta incluye `familias_calculadas`, `casos_creados`, `casos_existentes` y `solo_nuevos`. Sobre el dataset actual eso produce 205 familias: 6 casos demo conservados y 199 nuevos. El workflow nocturno sigue sin el parámetro y recalcula todo.

La actualización es idempotente por `representante_codigo`: se conserva el caso más reciente y se registra el cambio de puntaje/nivel en `auditoria`.

## 4. Endpoints que consume el panel

```http
GET /api/v1/radar/summary
GET /api/v1/radar/cases?nivel=alto&estado=abierto&q=REP-006
GET /api/v1/radar/cases/11
PATCH /api/v1/radar/cases/11/status
Content-Type: application/json

{ "estado": "en_gestion", "detalle": "Llamada de seguimiento programada" }
```

`summary` devuelve `fecha_calculo` y `fecha_datos`. Cada caso devuelve `representante`, `estudiantes_detalle`, `estudiantes`, `cursos`, `promesas_pendientes`, `factores` y, en el detalle, `auditoria`.

Las rutas de lectura y `PATCH` no piden token en la demo. `POST /calculate` sí requiere `Authorization: Bearer <INTERNAL_API_TOKEN>`.

## 5. Integración con promesas

Las promesas se enlazan por `caso_id`. El front expone un botón **Ver promesas** en cada familia del radar que navega a la pestaña de cobranza con:

```http
GET /api/cobranza/promesas?caso_id=11
```

Así el administrativo ve el motivo del riesgo y los acuerdos de pago de la misma familia sin cambiar de sitio. El conteo `promesas_pendientes` del radar y la edición de promesas usan la misma base de datos, por lo que se reflejan al recargar la consulta.

## 6. Reportes PDF (n8n)

El panel tiene dos botones:

- **Generar reporte general**, en la vista general del radar.
- **Generar reporte individual**, dentro de **Ver señales** de cada familia. Envía el `representante_codigo` de esa familia.

### Flujo

```text
Botón ──POST /api/reportes {tipo, representante_codigo?}──▶ API FastAPI
API: valida, verifica que la familia exista ──POST + X-Webhook-Secret──▶ n8n (workflow 08)
n8n: Webhook (Header Auth) → Validar solicitud → ¿Individual?
       ├─ sí → Postgres "Datos de la familia" (filtra por representante_codigo)
       └─ no → Postgres "Datos generales"
     → Armar HTML → Gotenberg (HTML a PDF) → Respond to Webhook (binario)
API ◀── application/pdf ── n8n
Navegador ◀── PDF + Content-Disposition: attachment ── API → se descarga
```

El navegador nunca habla con n8n: el secreto del webhook vive solo en el servidor de la API.

### Contrato API → n8n

`POST {N8N_REPORT_WEBHOOK_URL}` con header `X-Webhook-Secret: {N8N_WEBHOOK_SECRET}`:

```json
{ "tipo": "individual", "representante_codigo": "REP-006", "solicitado_en": "2026-11-28T11:05:00-05:00" }
{ "tipo": "general", "representante_codigo": null, "solicitado_en": "2026-11-28T11:05:00-05:00" }
```

Respuesta esperada de n8n: `200`, `Content-Type: application/pdf`, cuerpo binario que empiece con `%PDF`, y opcionalmente `Content-Disposition: attachment; filename="reporte-REP-006-2026-11-28.pdf"`. Si n8n responde otro código, tarda más de `N8N_REPORT_TIMEOUT_SECONDS` o no devuelve un PDF, la API responde `502`/`504` y el panel muestra el error.

### Qué consulta n8n

Las consultas están en `n8n/colegio/08_reporte_radar.json` (nodos Postgres, credencial **Supabase n8n_app**) y devuelven una sola columna `datos` (jsonb):

| Tipo | Fuentes | Contenido |
| --- | --- | --- |
| `general` | `v_dashboard_kpis`, `v_dashboard_casos`, `caso_permanencia`, `asistencia` | KPIs, casos por nivel y las 15 familias con mayor puntaje |
| `individual` (`$1 = representante_codigo`) | `representante`, `v_dashboard_casos`, `v_pagos_familia`, `estudiante`, `pension`, `promesa_pago` | Caso vigente y señales, deuda, estudiantes con sus pensiones y promesas de pago. El teléfono no se incluye. |

### Puesta en marcha

1. Levanta **Gotenberg** (`gotenberg/gotenberg:8`) junto a n8n, por ejemplo como otro servicio en Railway, y ajusta la URL del nodo *HTML a PDF (Gotenberg)* (por defecto `http://gotenberg:3000`).
2. En n8n, importa `n8n/colegio/08_reporte_radar.json`, crea una credencial **Header Auth** con Name `X-Webhook-Secret` y Value igual a `N8N_WEBHOOK_SECRET`, asígnala al nodo Webhook, revisa la credencial Postgres y activa el workflow.
3. En la API, define `N8N_REPORT_WEBHOOK_URL` (URL de producción del webhook `reporte-radar`) y `N8N_WEBHOOK_SECRET`.

> El reporte individual contiene datos de la familia y el panel todavía no tiene inicio de sesión: cualquiera con acceso al panel puede descargarlo. El puntaje prioriza conversaciones de apoyo; no es una predicción ni una sanción, y toda decisión requiere revisión humana.

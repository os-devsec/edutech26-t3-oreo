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

## 6. Disparadores de reportes (n8n · pendiente)

El panel muestra dos botones **visibles, deshabilitados y etiquetados `n8n · pendiente`**:

- **Generar reporte general**, en la vista general del radar.
- **Generar reporte individual**, dentro de **Ver señales** de cada familia.

Todavía no hay endpoint ni webhook: son solo marcadores de posición para los flujos de n8n. Cuando se conecten, el contrato previsto es:

```json
// general
{ "fecha_calculo": "2026-11-28", "fecha_datos": "2025-12-19", "total_familias": 205,
  "riesgo_alto": 2, "riesgo_medio": 203, "riesgo_bajo": 0 }

// individual
{ "caso_id": 11, "representante_codigo": "REP-006", "puntaje_riesgo": 81.58,
  "nivel": "alto", "factores": {}, "estudiantes_detalle": [], "promesas_pendientes": 1 }
```

n8n podrá leer los datos directamente de Supabase o consumir los endpoints de lectura de la API; no se agregó ninguna ruta nueva al backend para estos botones.

> El puntaje prioriza conversaciones de apoyo. No es una predicción ni una sanción; toda decisión requiere revisión humana.

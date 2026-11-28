# Contrato del radar de permanencia

El radar agrupa a los hermanos por `representante_codigo` y publica un caso por familia en `caso_permanencia`. La lectura y el seguimiento los hace el mismo front de cobranza; el cálculo lo dispara el workflow nocturno de n8n.

## 1. Señales que lee

| Señal | Origen | Métrica por estudiante |
| --- | --- | --- |
| Pensiones | `pension` | Meses vencidos (`estado <> 'pagado'` y `fecha_vencimiento < corte`) y pagos tardíos en los últimos 90 días (`fecha_pago > fecha_vencimiento`) |
| Asistencia | `asistencia` | Cambio porcentual de faltas entre los últimos 30 días y los 30 días anteriores; estados `falta_justificada` y `falta_injustificada` |
| Notas | `nota` | Descenso entre el promedio del último parcial y el parcial anterior, agrupado por `anio_lectivo`, `quimestre` y `parcial` |
| Hermanos | `estudiante` | Todos los estudiantes `activo` con el mismo `representante_codigo` |

## 2. Puntaje por familia

Cada factor se calcula por estudiante y se toma el **máximo entre hermanos** para no penalizar a una familia solo por tener más hijos.

```text
puntaje_pensiones  = min(50, meses_mora * 10 + pagos_tardios_90_dias * 2)
puntaje_asistencia = min(30, max(0, cambio_faltas_puntos_porcentuales * 1.5))
puntaje_notas      = min(20, descenso_promedio * 4)

puntaje_riesgo = min(100, pensiones + asistencia + notas)

nivel = "alto"  si puntaje_riesgo >= 60
        "medio" si puntaje_riesgo >= 30
        "bajo"  en caso contrario
```

El JSON `factores` de `caso_permanencia` guarda:

```json
{
  "modelo": "mvp-1",
  "puntaje_pensiones": 44.5,
  "puntaje_asistencia": 16.08,
  "puntaje_notas": 20,
  "meses_mora": 1,
  "pagos_tardios_90_dias": 2,
  "cambio_faltas_puntos_porcentuales": 6.7,
  "descenso_promedio": 0.83
}
```

## 3. Cómo publicar el cálculo

Hay dos formas compatibles con el front:

1. **Recomendada:** n8n llama a `POST /api/v1/radar/calculate` con el token interno. La API calcula, crea o actualiza el caso vigente de cada familia y deja auditoría. Es la ruta que usa el workflow `06_radar_permanencia_diario.json`.
2. Si el workflow ya calcula el puntaje, puede escribir directo en Supabase respetando el JSON de `factores` y el `nivel` de la sección anterior. La API solo consume `caso_permanencia`.

En ambos casos la actualización es idempotente por `representante_codigo`: se conserva el caso más reciente y se registra el cambio de puntaje/nivel en `auditoria`.

## 4. Endpoints que consume el panel

```http
GET /api/v1/radar/summary
GET /api/v1/radar/cases?nivel=alto&estado=abierto&q=REP-006
GET /api/v1/radar/cases/11
PATCH /api/v1/radar/cases/11/status
Content-Type: application/json

{ "estado": "en_gestion", "detalle": "Llamada de seguimiento programada" }
```

Las rutas de lectura y `PATCH` no piden token en la demo. `POST /calculate` sí requiere `Authorization: Bearer <INTERNAL_API_TOKEN>`.

## 5. Integración con promesas

Las promesas se enlazan por `caso_id`. El front expone un botón **Ver promesas** en cada familia del radar que navega a la pestaña de cobranza con:

```http
GET /api/cobranza/promesas?caso_id=11
```

Así el administrativo ve el motivo del riesgo y los acuerdos de pago de la misma familia sin cambiar de sitio. El conteo `promesas_pendientes` del radar y la edición de promesas usan la misma base de datos, por lo que se reflejan al recargar la consulta.

> El puntaje prioriza conversaciones de apoyo. No es una predicción ni una sanción; toda decisión requiere revisión humana.

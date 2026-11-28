# Contrato de cobranza para n8n

n8n escribe directamente en Supabase. Este documento deja las consultas y reglas mínimas para que el workflow de cobranza sea consistente con la API y el front.

> **Versión implementada:** las reglas que corren hoy están en las funciones de `supabase/colegio/05_cobranza_funciones.sql` (`cobranza_del_dia`, `cobranza_registrar_opcion`) y difieren de este contrato inicial en las fechas: la prórroga vence el **día 15** y el fraccionamiento es **50 % al 15 y 50 % al 20**, con mensajes los días 5, 10, 15, 20 y 25. Este documento se conserva como referencia de las consultas; para el comportamiento real, manda el SQL. Resumen y diagramas en [`docs/flujos.md`](../../docs/flujos.md#3-cobranza-programada-por-whatsapp).

## 1. Reglas

- Una conversación de cobranza se abre por una pensión vencida y un caso de permanencia.
- La oferta tiene tres opciones:
  - `pago_hoy`: una promesa por el valor total, con fecha de compromiso hoy.
  - `fraccionar_2`: dos promesas por la mitad. La primera vence a los 5 días; la segunda a los 15 días.
  - `prorroga_5`: una promesa por el valor total, con fecha de compromiso a 5 días.
- La pensión original no se modifica al crear promesas.
- Los recordatorios se pausan mientras exista una promesa `pendiente` para la pensión.
- Cada noche:
  - Si el abono cubre el monto y la fecha de abono es menor o igual a la fecha de compromiso: `cumplida`.
  - Si la fecha de compromiso ya pasó y no se cubrió: `incumplida`.
  - Con 2 incumplidas en el mismo caso: `conversacion_cobranza.escalado_humano = true` y `caso_permanencia.estado = 'en_gestion'`.
  - Si la suma de abonos cubre el valor de la pensión: `pension.estado = 'pagado'` y `pension.fecha_pago = max(fecha_abono)`.

## 2. Pensiones vencidas para abrir cobranza

```sql
SELECT DISTINCT ON (e.representante_codigo)
    e.representante_codigo,
    r.nombre AS representante_nombre,
    r.telefono,
    p.id AS pension_id,
    p.mes,
    p.valor,
    p.fecha_vencimiento,
    e.codigo AS estudiante_codigo,
    e.nombre AS estudiante_nombre
FROM pension p
JOIN estudiante e ON e.codigo = p.estudiante_codigo
JOIN representante r ON r.codigo = e.representante_codigo
WHERE p.estado = 'vencido'
  AND e.estado = 'activo'
  AND NOT EXISTS (
      SELECT 1
      FROM promesa_pago pr
      WHERE pr.pension_id = p.id
        AND pr.estado = 'pendiente'
  )
ORDER BY e.representante_codigo, p.fecha_vencimiento DESC;
```

## 3. Abrir conversación y notificación

Primero se busca o crea un caso abierto para el representante:

```sql
SELECT id
FROM caso_permanencia
WHERE representante_codigo = $1
  AND estado IN ('abierto', 'en_gestion')
ORDER BY fecha_calculo DESC, id DESC
LIMIT 1;
```

Si no existe, se crea uno mínimo:

```sql
INSERT INTO caso_permanencia
    (representante_codigo, fecha_calculo, puntaje_riesgo, nivel, factores, estado)
VALUES ($1, CURRENT_DATE, 0, 'bajo', '{"origen": "cobranza"}', 'abierto')
RETURNING id;
```

Luego se crea la conversación con la pensión asociada:

```sql
INSERT INTO conversacion_cobranza
    (caso_id, pension_id, canal, estado, resumen_ia, escalado_humano)
VALUES ($1, $2, 'whatsapp', 'iniciada', 'Oferta de cobranza enviada', false)
RETURNING id;
```

Y la notificación de la oferta:

```sql
INSERT INTO notificacion
    (representante_codigo, caso_id, pension_id, canal, plantilla, estado, enviado_en)
VALUES ($1, $2, $3, 'whatsapp', 'oferta_cobranza', 'enviado', now())
RETURNING id;
```

La oferta que se envía por WhatsApp tiene tres opciones: pagar hoy, fraccionar en 2 o prórroga de 5 días.

## 4. Crear promesas según la respuesta

La respuesta de la familia llega por el webhook de WhatsApp. n8n identifica la conversación más reciente del representante con una pensión asociada:

```sql
SELECT cc.id, cc.pension_id
FROM conversacion_cobranza cc
JOIN caso_permanencia c ON c.id = cc.caso_id
WHERE c.representante_codigo = $1
  AND cc.estado = 'iniciada'
  AND cc.pension_id IS NOT NULL
ORDER BY cc.inicio DESC
LIMIT 1;
```

Antes de insertar, verifica que no existan promesas para esa conversación y pensión:

```sql
SELECT COUNT(*)
FROM promesa_pago
WHERE conversacion_id = $1
  AND pension_id = $2;
```

Si ya existen, no dupliques: responde con las promesas existentes.

### Opción `pago_hoy`

```sql
INSERT INTO promesa_pago
    (conversacion_id, pension_id, monto, fecha_compromiso, estado, monto_abonado)
VALUES ($1, $2, $3, CURRENT_DATE, 'pendiente', 0);
```

### Opción `prorroga_5`

```sql
INSERT INTO promesa_pago
    (conversacion_id, pension_id, monto, fecha_compromiso, estado, monto_abonado)
VALUES ($1, $2, $3, CURRENT_DATE + 5, 'pendiente', 0);
```

### Opción `fraccionar_2`

```sql
WITH valores AS (
    SELECT
        $3::numeric AS total,
        round($3::numeric / 2, 2) AS primera
)
INSERT INTO promesa_pago
    (conversacion_id, pension_id, monto, fecha_compromiso, estado, monto_abonado)
SELECT $1, $2, primera, CURRENT_DATE + 5, 'pendiente', 0 FROM valores
UNION ALL
SELECT $1, $2, total - primera, CURRENT_DATE + 15, 'pendiente', 0 FROM valores;
```

Después de crear las promesas, actualiza la conversación:

```sql
UPDATE conversacion_cobranza
SET estado = 'acordada'
WHERE id = $1;
```

## 5. Conciliación nocturna

Ejecutar después de la medianoche de `America/Guayaquil`.

### Marcar cumplidas e incumplidas

```sql
UPDATE promesa_pago p
SET estado = CASE
        WHEN p.monto_abonado >= p.monto
             AND p.fecha_abono <= p.fecha_compromiso THEN 'cumplida'
        WHEN p.fecha_compromiso < CURRENT_DATE THEN 'incumplida'
        ELSE p.estado
    END,
    actualizado_en = now()
WHERE p.estado = 'pendiente'
  AND p.fecha_compromiso <= CURRENT_DATE;
```

### Escalar casos con 2 incumplidas

```sql
WITH escalados AS (
    SELECT cc.caso_id, MAX(cc.id) AS conversacion_id
    FROM promesa_pago p
    JOIN conversacion_cobranza cc ON cc.id = p.conversacion_id
    WHERE p.estado = 'incumplida'
    GROUP BY cc.caso_id
    HAVING COUNT(*) >= 2
)
UPDATE caso_permanencia c
SET estado = 'en_gestion'
FROM escalados e
WHERE c.id = e.caso_id
  AND c.estado <> 'en_gestion';

WITH escalados AS (
    SELECT MAX(cc.id) AS conversacion_id
    FROM promesa_pago p
    JOIN conversacion_cobranza cc ON cc.id = p.conversacion_id
    WHERE p.estado = 'incumplida'
    GROUP BY cc.caso_id
    HAVING COUNT(*) >= 2
)
UPDATE conversacion_cobranza cc
SET escalado_humano = true
FROM escalados e
WHERE cc.id = e.conversacion_id;
```

### Marcar pensiones pagadas

```sql
UPDATE pension pe
SET estado = 'pagado',
    fecha_pago = abonos.ultima_fecha
FROM (
    SELECT
        p.pension_id,
        MAX(p.fecha_abono) AS ultima_fecha,
        SUM(p.monto_abonado) AS total_abonado
    FROM promesa_pago p
    WHERE p.estado = 'cumplida'
    GROUP BY p.pension_id
) abonos
WHERE pe.id = abonos.pension_id
  AND pe.estado <> 'pagado'
  AND abonos.total_abonado >= pe.valor;
```

## 6. Recordatorios

El workflow de recordatorios puede seguir llamando a:

```http
GET /api/pensiones/por-vencer?dias=7
Authorization: Bearer <INTERNAL_API_TOKEN>
```

La API ya excluye las pensiones con promesa `pendiente`, por lo que no hace falta duplicar ese filtro en n8n.

Para registrar el envío:

```http
POST /api/notificaciones
Authorization: Bearer <INTERNAL_API_TOKEN>
Content-Type: application/json

{
  "pension_id": 123,
  "estudiante_codigo": "EST-001",
  "canal": "whatsapp",
  "plantilla": "recordatorio_pago",
  "estado": "enviado"
}
```

## 7. Auditoría

n8n puede registrar sus acciones en `AUDITORIA`:

```sql
INSERT INTO auditoria (actor, accion, entidad, entidad_id, detalle)
VALUES (
    'n8n',
    'conciliacion_nocturna',
    'promesa_pago',
    'batch',
    '{"revisadas": 12, "cumplidas": 7, "incumplidas": 5}'
);
```

## 8. Radar de permanencia

El workflow nocturno `06_radar_permanencia_diario.json` dispara el cálculo en la misma API, sin servicio separado:

```http
POST /api/v1/radar/calculate
Authorization: Bearer <INTERNAL_API_TOKEN>
Content-Type: application/json
```

La API lee pensiones vencidas, pagos tardíos, faltas, notas y hermanos, y crea o actualiza `caso_permanencia` con `puntaje_riesgo`, `nivel` y los tres factores. El detalle de la fórmula y los endpoints de lectura están en [`docs/radar-permanencia.md`](radar-permanencia.md).

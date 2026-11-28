CREATE OR REPLACE FUNCTION reporte_cobranza(p_mes text DEFAULT NULL)
RETURNS jsonb LANGUAGE sql STABLE SET search_path = public AS $$
WITH parametros AS (
    SELECT CASE WHEN p_mes ~ '^[0-9]{4}-[0-9]{2}$' THEN p_mes
                ELSE to_char(now() AT TIME ZONE 'America/Guayaquil', 'YYYY-MM') END AS mes,
           now() AT TIME ZONE 'America/Guayaquil' AS generado
), totales AS (
    SELECT round(coalesce(sum(p.valor), 0), 2) AS facturado,
           round(coalesce(sum(p.valor) FILTER (WHERE p.estado = 'pagado'), 0), 2) AS pagado,
           round(coalesce(sum(p.valor) FILTER (WHERE p.estado IN ('por_vencer', 'vencido')), 0), 2) AS pendiente,
           count(*) FILTER (WHERE p.estado IN ('por_vencer', 'vencido')) AS obligaciones
      FROM pension p CROSS JOIN parametros pa
     WHERE p.mes = pa.mes
), deudores AS (
    SELECT r.nombre AS representante, count(DISTINCT e.codigo) AS estudiantes,
           count(*) AS cuotas, round(coalesce(sum(p.valor), 0), 2) AS monto
      FROM representante r
      JOIN estudiante e ON e.representante_codigo = r.codigo
      JOIN pension p ON p.estudiante_codigo = e.codigo
     WHERE p.estado IN ('vencido', 'por_vencer')
       AND p.fecha_vencimiento <= (now() AT TIME ZONE 'America/Guayaquil')::date
     GROUP BY r.codigo, r.nombre
     ORDER BY monto DESC, r.nombre, r.codigo
     LIMIT 5
), promesas AS (
    SELECT count(*) FILTER (WHERE estado = 'cumplida') AS cumplidas_cantidad,
           round(coalesce(sum(monto) FILTER (WHERE estado = 'cumplida'), 0), 2) AS cumplidas_monto,
           count(*) FILTER (WHERE estado = 'pendiente') AS pendientes_cantidad,
           round(coalesce(sum(monto) FILTER (WHERE estado = 'pendiente'), 0), 2) AS pendientes_monto,
           count(*) FILTER (WHERE estado = 'incumplida') AS vencidas_cantidad,
           round(coalesce(sum(monto) FILTER (WHERE estado = 'incumplida'), 0), 2) AS vencidas_monto
      FROM promesa_pago
)
SELECT jsonb_build_object(
    'mes', pa.mes,
    'generado_en', pa.generado::text,
    'total_facturado', t.facturado,
    'total_pagado', t.pagado,
    'total_pendiente', t.pendiente,
    'numero_obligaciones', t.obligaciones,
    'top_deudores', coalesce((SELECT jsonb_agg(jsonb_build_object(
        'representante', d.representante, 'estudiantes', d.estudiantes,
        'cuotas', d.cuotas, 'monto', d.monto) ORDER BY d.monto DESC, d.representante)
        FROM deudores d), '[]'::jsonb),
    'promesas', jsonb_build_object(
        'cumplidas', jsonb_build_object('cantidad', pr.cumplidas_cantidad, 'monto', pr.cumplidas_monto),
        'pendientes', jsonb_build_object('cantidad', pr.pendientes_cantidad, 'monto', pr.pendientes_monto),
        'vencidas', jsonb_build_object('cantidad', pr.vencidas_cantidad, 'monto', pr.vencidas_monto))
)
FROM parametros pa CROSS JOIN totales t CROSS JOIN promesas pr;
$$;

REVOKE ALL ON FUNCTION reporte_cobranza(text) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION reporte_cobranza(text) TO n8n_app;
COMMENT ON FUNCTION reporte_cobranza(text) IS 'Genera un reporte de cobranza mensual y un resumen institucional de deudas y promesas.';

-- SELECT reporte_cobranza('2026-11');

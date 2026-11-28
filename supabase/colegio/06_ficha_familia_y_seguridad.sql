-- =============================================
-- Ficha de la familia para el chatbot de WhatsApp + seguridad de vistas
-- Ejecutar después de 05_cobranza_funciones.sql
-- =============================================

-- Seguridad: la vista del equipo v_promesas_detalle no debe verse con la clave pública
ALTER VIEW v_promesas_detalle SET (security_invoker = true);
REVOKE ALL ON v_promesas_detalle FROM anon, authenticated;
GRANT SELECT ON v_promesas_detalle TO n8n_app;

-- Ficha de la familia que escribe por WhatsApp (identificada por su teléfono).
-- Solo devuelve datos de ESA familia; no incluye puntaje de riesgo ni datos internos.
CREATE OR REPLACE FUNCTION ficha_familia(p_telefono text)
RETURNS jsonb LANGUAGE sql STABLE SET search_path = public AS $$
WITH rep AS (
    SELECT r.* FROM representante r
     WHERE right(regexp_replace(r.telefono, '\D', '', 'g'), 9) = right(regexp_replace(coalesce(p_telefono, ''), '\D', '', 'g'), 9)
       AND length(regexp_replace(coalesce(p_telefono, ''), '\D', '', 'g')) >= 9
     LIMIT 1
), hijos AS (
    SELECT e.*,
           (SELECT jsonb_build_object(
                     'promedio_general', round(avg(n.nota), 2),
                     'materias_bajo_7', count(DISTINCT n.materia) FILTER (WHERE n.nota < 7),
                     'por_materia', (SELECT jsonb_object_agg(materia, prom) FROM (
                         SELECT n2.materia, round(avg(n2.nota), 2) AS prom FROM nota n2
                          WHERE n2.estudiante_codigo = e.codigo GROUP BY n2.materia) m),
                     'ultimo_parcial', (SELECT format('Q%s P%s: %s', t.quimestre_ultimo, t.parcial_ultimo, t.promedio_ultimo)
                                          FROM v_tendencia_notas t WHERE t.estudiante_codigo = e.codigo))
              FROM nota n WHERE n.estudiante_codigo = e.codigo) AS notas,
           (SELECT jsonb_build_object(
                     'dias_registrados', count(*),
                     'presente', count(*) FILTER (WHERE a.estado = 'presente'),
                     'atrasos', count(*) FILTER (WHERE a.estado = 'atrasado'),
                     'faltas_justificadas', count(*) FILTER (WHERE a.estado = 'justificado'),
                     'faltas_sin_justificar', count(*) FILTER (WHERE a.estado = 'ausente'),
                     'pct_asistencia', round(100.0 * count(*) FILTER (WHERE a.estado IN ('presente', 'atrasado')) / NULLIF(count(*), 0), 1))
              FROM asistencia a WHERE a.estudiante_codigo = e.codigo) AS asistencia,
           (SELECT jsonb_agg(jsonb_build_object('mes', p.mes, 'valor', p.valor, 'estado', p.estado,
                                                'vence', p.fecha_vencimiento, 'pagado_el', p.fecha_pago) ORDER BY p.mes)
              FROM pension p WHERE p.estudiante_codigo = e.codigo) AS pensiones
      FROM estudiante e JOIN rep ON rep.codigo = e.representante_codigo
)
SELECT CASE WHEN NOT EXISTS (SELECT 1 FROM rep) THEN NULL ELSE jsonb_build_object(
    'fecha_de_hoy', to_char(now() AT TIME ZONE 'America/Guayaquil', 'YYYY-MM-DD'),
    'representante', (SELECT jsonb_build_object('codigo', codigo, 'nombre', nombre, 'telefono', telefono, 'correo', correo) FROM rep),
    'hijos', (SELECT jsonb_agg(jsonb_build_object(
                  'codigo', h.codigo, 'nombre', h.nombre, 'curso', h.curso || ' ' || coalesce(h.paralelo, ''),
                  'beca_porcentaje', h.beca_porcentaje, 'estado', h.estado,
                  'notas', h.notas, 'asistencia', h.asistencia, 'pensiones', h.pensiones) ORDER BY h.codigo) FROM hijos h),
    'deuda', (SELECT jsonb_build_object(
                  'total_vencido', coalesce(sum(p.valor) FILTER (WHERE p.estado = 'vencido'), 0),
                  'cuotas_vencidas', count(*) FILTER (WHERE p.estado = 'vencido'),
                  'meses_vencidos', (SELECT jsonb_agg(DISTINCT p2.mes) FROM pension p2 JOIN hijos h2 ON h2.codigo = p2.estudiante_codigo WHERE p2.estado = 'vencido'),
                  'proximo_vencimiento', min(p.fecha_vencimiento) FILTER (WHERE p.estado = 'por_vencer'),
                  'monto_proximo_vencimiento', (SELECT sum(p3.valor) FROM pension p3 JOIN hijos h3 ON h3.codigo = p3.estudiante_codigo
                                                 WHERE p3.estado = 'por_vencer' AND p3.fecha_vencimiento =
                                                       (SELECT min(p4.fecha_vencimiento) FROM pension p4 JOIN hijos h4 ON h4.codigo = p4.estudiante_codigo WHERE p4.estado = 'por_vencer')))
                FROM pension p JOIN hijos h ON h.codigo = p.estudiante_codigo),
    'promesas_de_pago', (SELECT jsonb_agg(jsonb_build_object('estudiante', e.nombre, 'mes', p.mes, 'monto', pr.monto,
                                                              'fecha_compromiso', pr.fecha_compromiso, 'estado', pr.estado,
                                                              'abonado', pr.monto_abonado) ORDER BY pr.fecha_compromiso)
                           FROM promesa_pago pr JOIN pension p ON p.id = pr.pension_id
                           JOIN hijos e ON e.codigo = p.estudiante_codigo),
    'oferta_de_pago_abierta', EXISTS (SELECT 1 FROM conversacion_cobranza cc JOIN caso_permanencia c ON c.id = cc.caso_id
                                      JOIN rep ON rep.codigo = c.representante_codigo WHERE cc.estado = 'esperando_opcion')
) END;
$$;

REVOKE ALL ON FUNCTION ficha_familia(text) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION ficha_familia(text) TO n8n_app;

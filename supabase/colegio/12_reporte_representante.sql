-- Completa los datos de estudiantes a partir del mismo CSV de la carga inicial.
CREATE EXTENSION IF NOT EXISTS http WITH SCHEMA extensions;
BEGIN;
ALTER TABLE estudiante ADD COLUMN IF NOT EXISTS necesidad_educativa text;
ALTER TABLE estudiante ADD COLUMN IF NOT EXISTS nombre text;
DO $$
DECLARE
    respuesta record;
    filas integer;
BEGIN
    SELECT * INTO respuesta FROM extensions.http_get('https://raw.githubusercontent.com/os-devsec/edutech26-t3-oreo/main/data/estudiantes.csv');
    IF respuesta.status <> 200 OR respuesta.content IS NULL THEN
        RAISE EXCEPTION 'No se pudo descargar el CSV de estudiantes: estado %', respuesta.status;
    END IF;
    WITH lineas AS (
        SELECT string_to_array(rtrim(linea, E'\r'), ',') AS c
          FROM regexp_split_to_table(respuesta.content, E'\n') WITH ORDINALITY AS l(linea, n)
         WHERE n > 1 AND btrim(linea, E' \r') <> ''
    )
    UPDATE estudiante e
       SET necesidad_educativa = coalesce(nullif(btrim(l.c[7]), ''), 'ninguna'),
           nombre = coalesce(e.nombre, nullif(btrim(l.c[2]), ''))
      FROM lineas l WHERE e.codigo = l.c[1];
    GET DIAGNOSTICS filas = ROW_COUNT;
    IF filas = 0 THEN RAISE EXCEPTION 'El CSV no coincide con ningún estudiante'; END IF;
END $$;
UPDATE estudiante SET necesidad_educativa = 'ninguna' WHERE necesidad_educativa IS NULL;

CREATE OR REPLACE FUNCTION reporte_representante(p_codigo text)
RETURNS jsonb LANGUAGE sql STABLE SET search_path = public AS $$
WITH rep AS (
    SELECT * FROM representante WHERE codigo = upper(btrim(p_codigo))
), hijos AS (
    SELECT e.* FROM estudiante e JOIN rep r ON r.codigo = e.representante_codigo
)
SELECT jsonb_build_object(
 'representante', jsonb_build_object('codigo', r.codigo, 'nombre', r.nombre, 'telefono', r.telefono, 'correo', r.correo),
 'resumen', jsonb_build_object(
   'total_pagado', (SELECT round(coalesce(sum(p.valor), 0), 2) FROM pension p JOIN hijos h ON h.codigo=p.estudiante_codigo WHERE p.estado='pagado'),
   'total_pendiente', (SELECT round(coalesce(sum(p.valor), 0), 2) FROM pension p JOIN hijos h ON h.codigo=p.estudiante_codigo WHERE p.estado IN ('por_vencer','vencido')),
   'total_vencido', (SELECT round(coalesce(sum(p.valor), 0), 2) FROM pension p JOIN hijos h ON h.codigo=p.estudiante_codigo WHERE p.estado IN ('por_vencer','vencido') AND p.fecha_vencimiento <= (now() AT TIME ZONE 'America/Guayaquil')::date),
   'cuotas_pendientes', (SELECT count(*) FROM pension p JOIN hijos h ON h.codigo=p.estudiante_codigo WHERE p.estado IN ('por_vencer','vencido')),
   'estudiantes', (SELECT count(*) FROM hijos)),
 'estudiantes', coalesce((SELECT jsonb_agg(jsonb_build_object(
   'codigo', h.codigo, 'nombre', h.nombre, 'curso', h.curso, 'paralelo', h.paralelo,
   'beca_porcentaje', h.beca_porcentaje, 'estado', h.estado, 'necesidad_educativa', coalesce(h.necesidad_educativa, 'ninguna'),
   'notas', jsonb_build_object(
      'promedio_general', (SELECT round(avg(n.nota), 2) FROM nota n WHERE n.estudiante_codigo=h.codigo),
      'por_materia', coalesce((SELECT jsonb_agg(jsonb_build_object('materia', m.materia, 'docente', m.docente, 'promedio', m.promedio, 'ultima_nota', m.ultima_nota) ORDER BY m.materia)
        FROM (SELECT n.materia, round(avg(n.nota), 2) AS promedio,
                     (SELECT n2.nota FROM nota n2 WHERE n2.estudiante_codigo=h.codigo AND n2.materia=n.materia ORDER BY n2.anio_lectivo DESC, n2.quimestre DESC, n2.parcial DESC LIMIT 1) AS ultima_nota,
                     (SELECT max(d.nombre) FROM horario ho LEFT JOIN docente d ON d.codigo=ho.docente_codigo WHERE ho.curso=h.curso AND ho.paralelo=h.paralelo AND ho.materia=n.materia) AS docente
                FROM nota n WHERE n.estudiante_codigo=h.codigo GROUP BY n.materia) m), '[]'::jsonb),
      'materias_bajo_7', (SELECT count(*) FROM (SELECT n.materia FROM nota n WHERE n.estudiante_codigo=h.codigo GROUP BY n.materia HAVING avg(n.nota)<7) b)),
   'asistencia', (SELECT jsonb_build_object('dias_registrados', count(*), 'presente', count(*) FILTER (WHERE a.estado='presente'), 'atrasos', count(*) FILTER (WHERE a.estado='atrasado'), 'faltas_justificadas', count(*) FILTER (WHERE a.estado='justificado'), 'faltas_sin_justificar', count(*) FILTER (WHERE a.estado='ausente'), 'pct_asistencia', round(100.0*count(*) FILTER (WHERE a.estado IN ('presente','atrasado'))/nullif(count(*),0),2)) FROM asistencia a WHERE a.estudiante_codigo=h.codigo),
   'pagos', coalesce((SELECT jsonb_agg(jsonb_build_object('mes',p.mes,'valor',round(p.valor,2),'fecha_pago',p.fecha_pago) ORDER BY p.mes) FROM pension p WHERE p.estudiante_codigo=h.codigo AND p.estado='pagado'), '[]'::jsonb),
   'pagos_faltantes', coalesce((SELECT jsonb_agg(jsonb_build_object('mes',p.mes,'valor',round(p.valor,2),'fecha_vencimiento',p.fecha_vencimiento,'estado',p.estado) ORDER BY p.mes) FROM pension p WHERE p.estudiante_codigo=h.codigo AND p.estado IN ('por_vencer','vencido')), '[]'::jsonb)
 ) ORDER BY h.codigo) FROM hijos h), '[]'::jsonb),
 'promesas', coalesce((SELECT jsonb_agg(jsonb_build_object('estudiante',h.nombre,'mes',p.mes,'monto',round(pr.monto,2),'fecha_compromiso',pr.fecha_compromiso,'estado',pr.estado) ORDER BY pr.fecha_compromiso,pr.id) FROM promesa_pago pr JOIN pension p ON p.id=pr.pension_id JOIN hijos h ON h.codigo=p.estudiante_codigo), '[]'::jsonb)
) FROM rep r;
$$;
REVOKE ALL ON FUNCTION reporte_representante(text) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION reporte_representante(text) TO n8n_app;
COMMENT ON FUNCTION reporte_representante(text) IS 'Genera el reporte individual de un representante y sus estudiantes.';
COMMIT;

-- =============================================
-- Materias por curso (docente + horario), ficha sin códigos internos
-- y opciones de pago 1-2-3 en cualquier momento ("paga lo que debes").
-- Ejecutar después de 07_familia_demo.sql; luego 09_carga_docentes_horarios.sql
-- =============================================

-- Docentes y horarios (materias de cada curso/paralelo)
CREATE TABLE IF NOT EXISTS docente (
    codigo VARCHAR(10) PRIMARY KEY,
    nombre VARCHAR(120) NOT NULL,
    materia_principal VARCHAR(60) NOT NULL
);
CREATE TABLE IF NOT EXISTS horario (
    id BIGSERIAL PRIMARY KEY,
    curso VARCHAR(50) NOT NULL,
    paralelo CHAR(1) NOT NULL,
    dia VARCHAR(10) NOT NULL CHECK (dia IN ('lunes','martes','miercoles','jueves','viernes')),
    hora_inicio TIME NOT NULL,
    hora_fin TIME NOT NULL,
    materia VARCHAR(100) NOT NULL,
    docente_codigo VARCHAR(10) REFERENCES docente(codigo),
    CHECK (hora_fin > hora_inicio),
    UNIQUE (curso, paralelo, dia, hora_inicio)
);
CREATE INDEX IF NOT EXISTS idx_horario_curso ON horario(curso, paralelo);
CREATE INDEX IF NOT EXISTS idx_horario_docente ON horario(docente_codigo);
ALTER TABLE docente ENABLE ROW LEVEL SECURITY;
ALTER TABLE horario ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON docente, horario FROM anon, authenticated;
GRANT SELECT ON docente, horario TO n8n_app;
DROP POLICY IF EXISTS n8n_lectura ON docente;
DROP POLICY IF EXISTS n8n_lectura ON horario;
CREATE POLICY n8n_lectura ON docente FOR SELECT TO n8n_app USING (true);
CREATE POLICY n8n_lectura ON horario FOR SELECT TO n8n_app USING (true);

-- Ficha de la familia: sin códigos internos y con materias (docente y horario)
CREATE OR REPLACE FUNCTION ficha_familia(p_telefono text)
RETURNS jsonb LANGUAGE sql STABLE SET search_path = public AS $$
WITH rep AS (
    SELECT r.* FROM representante r
     WHERE right(regexp_replace(r.telefono, '\D', '', 'g'), 9) = right(regexp_replace(coalesce(p_telefono, ''), '\D', '', 'g'), 9)
       AND length(regexp_replace(coalesce(p_telefono, ''), '\D', '', 'g')) >= 9
     LIMIT 1
), hijos AS (
    SELECT e.*,
           (SELECT jsonb_agg(jsonb_build_object(
                       'materia', m.materia,
                       'docente', m.docente,
                       'horario', m.horario,
                       'promedio', (SELECT round(avg(n.nota), 2) FROM nota n WHERE n.estudiante_codigo = e.codigo AND n.materia = m.materia),
                       'ultima_nota', (SELECT n.nota FROM nota n WHERE n.estudiante_codigo = e.codigo AND n.materia = m.materia
                                        ORDER BY n.anio_lectivo DESC, n.quimestre DESC, n.parcial DESC LIMIT 1)) ORDER BY m.materia)
              FROM (SELECT h.materia,
                           max(d.nombre) AS docente,
                           string_agg(h.dia || ' ' || to_char(h.hora_inicio, 'HH24:MI') || '-' || to_char(h.hora_fin, 'HH24:MI'), ', '
                                      ORDER BY array_position(ARRAY['lunes','martes','miercoles','jueves','viernes'], h.dia::text), h.hora_inicio) AS horario
                      FROM horario h LEFT JOIN docente d ON d.codigo = h.docente_codigo
                     WHERE h.curso = e.curso AND h.paralelo = e.paralelo
                     GROUP BY h.materia) m) AS materias,
           (SELECT jsonb_build_object(
                     'promedio_general', round(avg(n.nota), 2),
                     'materias_bajo_7', count(DISTINCT n.materia) FILTER (WHERE n.nota < 7),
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
    'representante', (SELECT jsonb_build_object('nombre', nombre, 'telefono', telefono, 'correo', correo) FROM rep),
    'hijos', (SELECT jsonb_agg(jsonb_build_object(
                  'nombre', h.nombre, 'curso', h.curso || ' ' || coalesce(h.paralelo, ''),
                  'beca_porcentaje', h.beca_porcentaje, 'estado', h.estado,
                  'materias', h.materias, 'notas', h.notas, 'asistencia', h.asistencia, 'pensiones', h.pensiones) ORDER BY h.codigo) FROM hijos h),
    'deuda', (SELECT jsonb_build_object(
                  'total_vencido', coalesce(sum(p.valor) FILTER (WHERE p.estado <> 'pagado' AND p.fecha_vencimiento <= (now() AT TIME ZONE 'America/Guayaquil')::date), 0),
                  'cuotas_vencidas', count(*) FILTER (WHERE p.estado <> 'pagado' AND p.fecha_vencimiento <= (now() AT TIME ZONE 'America/Guayaquil')::date),
                  'meses_vencidos', (SELECT jsonb_agg(DISTINCT p2.mes) FROM pension p2 JOIN hijos h2 ON h2.codigo = p2.estudiante_codigo
                                      WHERE p2.estado <> 'pagado' AND p2.fecha_vencimiento <= (now() AT TIME ZONE 'America/Guayaquil')::date),
                  'proximo_vencimiento', min(p.fecha_vencimiento) FILTER (WHERE p.estado = 'por_vencer' AND p.fecha_vencimiento > (now() AT TIME ZONE 'America/Guayaquil')::date),
                  'monto_proximo_vencimiento', (SELECT sum(p3.valor) FROM pension p3 JOIN hijos h3 ON h3.codigo = p3.estudiante_codigo
                                                 WHERE p3.estado = 'por_vencer' AND p3.fecha_vencimiento =
                                                       (SELECT min(p4.fecha_vencimiento) FROM pension p4 JOIN hijos h4 ON h4.codigo = p4.estudiante_codigo
                                                         WHERE p4.estado = 'por_vencer' AND p4.fecha_vencimiento > (now() AT TIME ZONE 'America/Guayaquil')::date)),
                  'como_pagar', 'Puede responder 1 (pagar hoy), 2 (prórroga de 5 días) o 3 (fraccionar en 2 pagos) para ponerse al día.')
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

-- Opciones 1-2-3 en cualquier momento: si no hay oferta abierta, se crea una "a demanda"
-- sobre todo lo vencido (fecha de vencimiento <= hoy). Prórroga = hoy + 5; fraccionar = hoy + 5 y hoy + 10.
CREATE OR REPLACE FUNCTION cobranza_registrar_opcion(p_telefono text, p_opcion int, p_fecha date DEFAULT CURRENT_DATE)
RETURNS TABLE (ok boolean, texto text, representante_codigo varchar)
LANGUAGE plpgsql SET search_path = public AS $$
DECLARE
    v_rep    representante%ROWTYPE;
    v_conv   conversacion_cobranza%ROWTYPE;
    v_caso   bigint;
    v_demanda boolean := FALSE;
    v_mes    text;
    v_meses  text;
    v_d1     date;
    v_d2     date;
    v_total  numeric := 0;
    v_mitad  numeric := 0;
    v_pen    record;
    v_hechas int := 0;
    v_saltadas int := 0;
    v_nuevas int := 1;
BEGIN
    v_nuevas := CASE WHEN p_opcion = 3 THEN 2 ELSE 1 END;

    SELECT * INTO v_rep FROM representante r
     WHERE right(regexp_replace(r.telefono, '\D', '', 'g'), 9) = right(regexp_replace(p_telefono, '\D', '', 'g'), 9)
     LIMIT 1;
    IF NOT FOUND THEN
        RETURN QUERY SELECT FALSE, 'No encontramos tu número en el colegio. Comunícate con la secretaría para ayudarte.'::text, NULL::varchar;
        RETURN;
    END IF;

    SELECT cc.* INTO v_conv FROM conversacion_cobranza cc
      JOIN caso_permanencia c ON c.id = cc.caso_id
     WHERE c.representante_codigo = v_rep.codigo AND cc.estado = 'esperando_opcion'
     ORDER BY cc.inicio DESC LIMIT 1;

    IF FOUND THEN
        SELECT p.mes INTO v_mes FROM pension p WHERE p.id = v_conv.pension_id;
        v_d1 := GREATEST(to_date(v_mes || '-15', 'YYYY-MM-DD'), p_fecha + 5);
        v_d2 := GREATEST(to_date(v_mes || '-20', 'YYYY-MM-DD'), p_fecha + 10);
    ELSE
        -- Pago a demanda sobre lo vencido
        IF NOT EXISTS (SELECT 1 FROM pension p JOIN estudiante e ON e.codigo = p.estudiante_codigo
                        WHERE e.representante_codigo = v_rep.codigo AND p.estado <> 'pagado' AND p.fecha_vencimiento <= p_fecha) THEN
            RETURN QUERY SELECT FALSE, format('Hola %s, no tienes pensiones vencidas por ahora. ¡Gracias por estar al día!', v_rep.nombre), v_rep.codigo;
            RETURN;
        END IF;
        v_demanda := TRUE;
        v_caso := (SELECT c.id FROM caso_permanencia c WHERE c.representante_codigo = v_rep.codigo AND c.estado IN ('abierto', 'en_gestion') ORDER BY c.id DESC LIMIT 1);
        IF v_caso IS NULL THEN
            INSERT INTO caso_permanencia (representante_codigo, puntaje_riesgo, nivel, factores, estado)
            SELECT vr.representante_codigo, vr.puntaje_riesgo, vr.nivel, vr.factores, 'abierto'
              FROM v_riesgo_permanencia vr WHERE vr.representante_codigo = v_rep.codigo
            RETURNING id INTO v_caso;
        END IF;
        INSERT INTO conversacion_cobranza (caso_id, canal, estado, resumen_ia, pension_id)
        SELECT v_caso, 'whatsapp', 'esperando_opcion', 'Pago a demanda por WhatsApp', min(p.id)
          FROM pension p JOIN estudiante e ON e.codigo = p.estudiante_codigo
         WHERE e.representante_codigo = v_rep.codigo AND p.estado <> 'pagado' AND p.fecha_vencimiento <= p_fecha
        RETURNING * INTO v_conv;
        v_d1 := p_fecha + 5;
        v_d2 := p_fecha + 10;
    END IF;

    FOR v_pen IN
        SELECT p.id, p.valor, p.mes,
               (SELECT count(*) FROM promesa_pago pr WHERE pr.pension_id = p.id) AS promesas
          FROM pension p JOIN estudiante e ON e.codigo = p.estudiante_codigo
         WHERE e.representante_codigo = v_rep.codigo AND p.estado <> 'pagado'
           AND ((NOT v_demanda AND p.mes = v_mes) OR (v_demanda AND p.fecha_vencimiento <= p_fecha))
         ORDER BY p.mes
    LOOP
        IF v_pen.promesas + v_nuevas > 2 THEN
            v_saltadas := v_saltadas + 1;
            CONTINUE;
        END IF;
        IF p_opcion = 1 THEN
            INSERT INTO promesa_pago (conversacion_id, pension_id, monto, fecha_compromiso) VALUES (v_conv.id, v_pen.id, v_pen.valor, p_fecha);
        ELSIF p_opcion = 2 THEN
            INSERT INTO promesa_pago (conversacion_id, pension_id, monto, fecha_compromiso) VALUES (v_conv.id, v_pen.id, v_pen.valor, v_d1);
        ELSE
            INSERT INTO promesa_pago (conversacion_id, pension_id, monto, fecha_compromiso)
            VALUES (v_conv.id, v_pen.id, round(v_pen.valor / 2, 2), v_d1),
                   (v_conv.id, v_pen.id, v_pen.valor - round(v_pen.valor / 2, 2), v_d2);
            v_mitad := v_mitad + round(v_pen.valor / 2, 2);
        END IF;
        v_total  := v_total + v_pen.valor;
        v_hechas := v_hechas + 1;
        v_meses  := CASE WHEN v_meses IS NULL THEN nombre_mes(v_pen.mes)
                         WHEN position(nombre_mes(v_pen.mes) IN v_meses) > 0 THEN v_meses
                         ELSE v_meses || ' y ' || nombre_mes(v_pen.mes) END;
    END LOOP;

    IF v_hechas = 0 THEN
        UPDATE conversacion_cobranza SET escalado_humano = TRUE, estado = 'escalada' WHERE id = v_conv.id;
        RETURN QUERY SELECT FALSE, format('Hola %s, ya registraste el máximo de 2 promesas para estas pensiones. Una persona de la secretaría te contactará para ayudarte.', v_rep.nombre), v_rep.codigo;
        RETURN;
    END IF;

    UPDATE conversacion_cobranza
       SET estado = 'acordada',
           resumen_ia = format('Opción %s elegida por WhatsApp el %s%s', p_opcion, p_fecha, CASE WHEN v_demanda THEN ' (pago a demanda)' ELSE '' END)
     WHERE id = v_conv.id;

    INSERT INTO auditoria (actor, accion, entidad, entidad_id, detalle)
    VALUES ('n8n', 'registrar_promesa', 'conversacion_cobranza', v_conv.id::text,
            jsonb_build_object('representante', v_rep.codigo, 'opcion', p_opcion,
                               'regla', CASE p_opcion WHEN 1 THEN 'pagar_hoy' WHEN 2 THEN 'prorroga_5_dias' ELSE 'fraccionar_2_pagos' END,
                               'a_demanda', v_demanda, 'total', v_total, 'pensiones', v_hechas,
                               'omitidas_por_limite', v_saltadas, 'limite_promesas_por_pension', 2, 'fecha', p_fecha));

    RETURN QUERY SELECT TRUE,
        CASE p_opcion
          WHEN 1 THEN format('✅ Listo, %s. Registramos tu compromiso de pagar hoy $%s (pensión de %s). Puedes pagar en secretaría o por transferencia. ¡Gracias!',
                             v_rep.nombre, to_char(v_total, 'FM999990.00'), v_meses)
          WHEN 2 THEN format('✅ Prórroga registrada, %s: tienes hasta el %s de %s para pagar $%s (pensión de %s).',
                             v_rep.nombre, extract(day FROM v_d1), nombre_mes(to_char(v_d1, 'YYYY-MM')), to_char(v_total, 'FM999990.00'), v_meses)
          ELSE format('✅ Pago fraccionado registrado, %s: $%s hasta el %s de %s y $%s hasta el %s de %s (pensión de %s).', v_rep.nombre,
                      to_char(v_mitad, 'FM999990.00'), extract(day FROM v_d1), nombre_mes(to_char(v_d1, 'YYYY-MM')),
                      to_char(v_total - v_mitad, 'FM999990.00'), extract(day FROM v_d2), nombre_mes(to_char(v_d2, 'YYYY-MM')), v_meses)
        END,
        v_rep.codigo;
END $$;
REVOKE ALL ON FUNCTION cobranza_registrar_opcion(text, int, date) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION cobranza_registrar_opcion(text, int, date) TO n8n_app;

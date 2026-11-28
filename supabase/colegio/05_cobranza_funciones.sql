-- =============================================
-- COBRANZA POR WHATSAPP · reglas del mes (n8n solo llama estas funciones)
--   día 5  → recordatorio (vence el 10)
--   día 10 → si no pagó: 1 pagar hoy · 2 prórroga al 15 · 3 fraccionar 50 % al 15 + 50 % al 20
--   día 15 → aviso "hoy vence tu compromiso"
--   día 20 → "oye, recuerda pagar" (+ 2.ª cuota vence hoy)
--   día 25 → aviso final y escalamiento a humano
--   siempre → promesas vencidas se marcan cumplidas/incumplidas; 2 incumplidas → escala
-- Máximo 2 promesas por pensión. Todo queda en notificacion y auditoria.
-- =============================================

-- Teléfono local (0987392750) → WhatsApp internacional (+593987392750)
CREATE OR REPLACE FUNCTION telefono_whatsapp(p_telefono text)
RETURNS text LANGUAGE sql IMMUTABLE SET search_path = public AS $$
    SELECT CASE
             WHEN d LIKE '593%' THEN '+' || d
             WHEN d LIKE '0%'   THEN '+593' || substr(d, 2)
             ELSE '+' || d
           END
      FROM (SELECT regexp_replace(coalesce(p_telefono, ''), '\D', '', 'g') AS d) x;
$$;

CREATE OR REPLACE FUNCTION nombre_mes(p_mes text)
RETURNS text LANGUAGE sql IMMUTABLE SET search_path = public AS $$
    SELECT (ARRAY['enero','febrero','marzo','abril','mayo','junio','julio','agosto',
                  'septiembre','octubre','noviembre','diciembre'])[substr(p_mes, 6, 2)::int];
$$;

-- -------------------------------------------------------------
-- Mensajes del día: aplica las reglas de la fecha, registra cada mensaje en
-- notificacion (estado 'pendiente') y devuelve qué enviar y a quién.
-- p_solo_representante: en modo demo limita todo a una familia (ej. 'REP-900').
-- -------------------------------------------------------------
CREATE OR REPLACE FUNCTION cobranza_del_dia(p_fecha date, p_solo_representante text DEFAULT NULL)
RETURNS TABLE (notificacion_id bigint, representante_codigo varchar, nombre varchar,
               telefono_whatsapp text, tipo text, texto text, voz boolean)
LANGUAGE plpgsql SET search_path = public AS $$
DECLARE
    v_dia   int  := extract(day FROM p_fecha);
    v_mes   text := to_char(p_fecha, 'YYYY-MM');
    v_mesn  text := nombre_mes(to_char(p_fecha, 'YYYY-MM'));
    f       record;
    v_caso  bigint;
    v_tipo  text;
    v_texto text;
    v_voz   boolean;
    v_id    bigint;
BEGIN
    -- 1) Promesas vencidas → cumplida / incumplida (todos los días)
    UPDATE promesa_pago pr
       SET estado        = CASE WHEN pe.estado = 'pagado' OR pr.monto_abonado >= pr.monto
                                THEN 'cumplida' ELSE 'incumplida' END,
           monto_abonado = CASE WHEN pe.estado = 'pagado' THEN pr.monto ELSE pr.monto_abonado END,
           fecha_abono   = COALESCE(pr.fecha_abono, pe.fecha_pago),
           actualizado_en = now()
      FROM pension pe, estudiante e
     WHERE pe.id = pr.pension_id AND e.codigo = pe.estudiante_codigo
       AND pr.estado = 'pendiente' AND pr.fecha_compromiso < p_fecha
       AND (p_solo_representante IS NULL OR e.representante_codigo = p_solo_representante);

    -- 2) Dos promesas incumplidas en la familia → escala a humano
    UPDATE conversacion_cobranza cc
       SET escalado_humano = TRUE, estado = 'escalada'
      FROM caso_permanencia c
     WHERE c.id = cc.caso_id AND cc.escalado_humano = FALSE
       AND (p_solo_representante IS NULL OR c.representante_codigo = p_solo_representante)
       AND (SELECT count(*) FROM promesa_pago p2
              JOIN conversacion_cobranza c2 ON c2.id = p2.conversacion_id
              JOIN caso_permanencia k2 ON k2.id = c2.caso_id
             WHERE k2.representante_codigo = c.representante_codigo AND p2.estado = 'incumplida') >= 2;

    IF v_dia NOT IN (5, 10, 15, 20, 25) THEN
        RETURN;
    END IF;

    -- 3) Familias a contactar hoy
    FOR f IN
        SELECT r.codigo, r.nombre, r.telefono,
               string_agg(e.nombre, ' y ' ORDER BY e.codigo)  AS hijos,
               sum(p.valor)                                   AS total,
               min(p.id)                                      AS pension_id,
               (SELECT COALESCE(sum(pr.monto), 0) FROM promesa_pago pr
                  JOIN pension p3 ON p3.id = pr.pension_id JOIN estudiante e3 ON e3.codigo = p3.estudiante_codigo
                 WHERE e3.representante_codigo = r.codigo AND p3.mes = v_mes AND p3.estado <> 'pagado'
                   AND pr.estado = 'pendiente' AND pr.fecha_compromiso = p_fecha) AS vence_hoy
          FROM pension p
          JOIN estudiante e    ON e.codigo = p.estudiante_codigo
          JOIN representante r ON r.codigo = e.representante_codigo
         WHERE p.mes = v_mes AND p.estado <> 'pagado' AND e.estado = 'activo'
           AND (p_solo_representante IS NULL OR r.codigo = p_solo_representante)
         GROUP BY r.codigo, r.nombre, r.telefono
    LOOP
        v_caso := (SELECT c.id FROM caso_permanencia c
                    WHERE c.representante_codigo = f.codigo AND c.estado IN ('abierto', 'en_gestion')
                    ORDER BY c.id DESC LIMIT 1);
        v_tipo := NULL;

        IF v_dia = 5 THEN
            v_tipo  := 'recordatorio_5';
            v_voz   := TRUE;
            v_texto := format('Hola %s 👋 Te recordamos que la pensión de %s de %s, por $%s, vence este 10 de %s. Si ya pagaste, ignora este mensaje. ¡Gracias!',
                              f.nombre, v_mesn, f.hijos, to_char(f.total, 'FM999990.00'), v_mesn);

        ELSIF v_dia = 10 THEN
            IF v_caso IS NULL THEN
                INSERT INTO caso_permanencia (representante_codigo, puntaje_riesgo, nivel, factores, estado)
                SELECT vr.representante_codigo, vr.puntaje_riesgo, vr.nivel, vr.factores, 'abierto'
                  FROM v_riesgo_permanencia vr WHERE vr.representante_codigo = f.codigo
                RETURNING id INTO v_caso;
            END IF;
            IF NOT EXISTS (SELECT 1 FROM conversacion_cobranza cc
                            WHERE cc.caso_id = v_caso AND cc.pension_id = f.pension_id) THEN
                INSERT INTO conversacion_cobranza (caso_id, canal, estado, resumen_ia, pension_id)
                VALUES (v_caso, 'whatsapp', 'esperando_opcion', 'Oferta del día 10 · ' || v_mes, f.pension_id);
            END IF;
            v_tipo  := 'opciones_10';
            v_voz   := FALSE;
            v_texto := format(E'Hola %s, hoy vence la pensión de %s de %s: $%s.\nResponde con el número de la opción que prefieras:\n1️⃣ Pagar hoy\n2️⃣ Prórroga de 5 días (hasta el 15)\n3️⃣ Fraccionar en 2 pagos (50%% hasta el 15 y 50%% hasta el 20)',
                              f.nombre, v_mesn, f.hijos, to_char(f.total, 'FM999990.00'));

        ELSIF v_dia = 15 AND f.vence_hoy > 0 THEN
            v_tipo  := 'promesa_vence_hoy';
            v_voz   := TRUE;
            v_texto := format('Hola %s, hoy vence tu compromiso de pago de $%s por la pensión de %s. Si ya pagaste, ¡gracias! Si necesitas ayuda, escríbenos.',
                              f.nombre, to_char(f.vence_hoy, 'FM999990.00'), v_mesn);

        ELSIF v_dia = 20 THEN
            v_tipo  := 'recordatorio_20';
            v_voz   := TRUE;
            v_texto := format('Hola %s, aún tienes pendiente $%s de la pensión de %s de %s.%s Por favor, realiza tu pago para mantener todo al día.',
                              f.nombre, to_char(f.total, 'FM999990.00'), v_mesn, f.hijos,
                              CASE WHEN f.vence_hoy > 0 THEN format(' Hoy vence tu segunda cuota de $%s.', to_char(f.vence_hoy, 'FM999990.00')) ELSE '' END);

        ELSIF v_dia = 25 THEN
            UPDATE conversacion_cobranza cc SET escalado_humano = TRUE, estado = 'escalada'
             WHERE cc.caso_id = v_caso AND cc.escalado_humano = FALSE;
            UPDATE caso_permanencia c SET estado = 'en_gestion' WHERE c.id = v_caso AND c.estado = 'abierto';
            v_tipo  := 'aviso_final_25';
            v_voz   := TRUE;
            v_texto := format('Hola %s, este es el último aviso: la pensión de %s de %s ($%s) sigue pendiente. Una persona de la secretaría se comunicará contigo para ayudarte a encontrar una solución.',
                              f.nombre, v_mesn, f.hijos, to_char(f.total, 'FM999990.00'));
        END IF;

        IF v_tipo IS NOT NULL THEN
            INSERT INTO notificacion (representante_codigo, caso_id, canal, plantilla, estado, pension_id)
            VALUES (f.codigo, v_caso, 'whatsapp', v_tipo, 'pendiente', f.pension_id)
            RETURNING id INTO v_id;

            notificacion_id   := v_id;
            representante_codigo := f.codigo;
            nombre            := f.nombre;
            telefono_whatsapp := telefono_whatsapp(f.telefono);
            tipo              := v_tipo;
            texto             := v_texto;
            voz               := v_voz;
            RETURN NEXT;
        END IF;
    END LOOP;
END $$;

-- -------------------------------------------------------------
-- La familia responde 1, 2 o 3 por WhatsApp → crea las promesas
-- -------------------------------------------------------------
CREATE OR REPLACE FUNCTION cobranza_registrar_opcion(p_telefono text, p_opcion int, p_fecha date DEFAULT CURRENT_DATE)
RETURNS TABLE (ok boolean, texto text, representante_codigo varchar)
LANGUAGE plpgsql SET search_path = public AS $$
DECLARE
    v_rep    representante%ROWTYPE;
    v_conv   conversacion_cobranza%ROWTYPE;
    v_mes    text;
    v_mesn   text;
    v_d15    date;
    v_d20    date;
    v_total  numeric := 0;
    v_mitad  numeric := 0;
    v_pen    record;
    v_hechas int := 0;
    v_saltadas int := 0;
    v_nuevas int := 1;
BEGIN
    v_nuevas := CASE WHEN p_opcion = 3 THEN 2 ELSE 1 END;   -- promesas que crea la opción

    SELECT * INTO v_rep FROM representante r
     WHERE right(regexp_replace(r.telefono, '\D', '', 'g'), 9) = right(regexp_replace(p_telefono, '\D', '', 'g'), 9)
     LIMIT 1;
    IF NOT FOUND THEN
        RETURN QUERY SELECT FALSE, 'No encontramos tu número en el colegio. Escríbenos el código del estudiante (EST-###) para ayudarte.'::text, NULL::varchar;
        RETURN;
    END IF;

    SELECT cc.* INTO v_conv FROM conversacion_cobranza cc
      JOIN caso_permanencia c ON c.id = cc.caso_id
     WHERE c.representante_codigo = v_rep.codigo AND cc.estado = 'esperando_opcion'
     ORDER BY cc.inicio DESC LIMIT 1;
    IF NOT FOUND THEN
        RETURN QUERY SELECT FALSE, format('Hola %s, ahora no tienes una oferta de pago abierta. Si necesitas ayuda, escribe "asesoría".', v_rep.nombre), v_rep.codigo;
        RETURN;
    END IF;

    SELECT p.mes INTO v_mes FROM pension p WHERE p.id = v_conv.pension_id;
    v_mesn := nombre_mes(v_mes);
    v_d15  := GREATEST(to_date(v_mes || '-15', 'YYYY-MM-DD'), p_fecha);
    v_d20  := GREATEST(to_date(v_mes || '-20', 'YYYY-MM-DD'), p_fecha + 5);

    FOR v_pen IN
        SELECT p.id, p.valor,
               (SELECT count(*) FROM promesa_pago pr WHERE pr.pension_id = p.id) AS promesas
          FROM pension p JOIN estudiante e ON e.codigo = p.estudiante_codigo
         WHERE e.representante_codigo = v_rep.codigo AND p.mes = v_mes AND p.estado <> 'pagado'
    LOOP
        -- Máximo 2 promesas por pensión
        IF v_pen.promesas + v_nuevas > 2 THEN
            v_saltadas := v_saltadas + 1;
            CONTINUE;
        END IF;
        IF p_opcion = 1 THEN
            INSERT INTO promesa_pago (conversacion_id, pension_id, monto, fecha_compromiso)
            VALUES (v_conv.id, v_pen.id, v_pen.valor, p_fecha);
        ELSIF p_opcion = 2 THEN
            INSERT INTO promesa_pago (conversacion_id, pension_id, monto, fecha_compromiso)
            VALUES (v_conv.id, v_pen.id, v_pen.valor, v_d15);
        ELSE
            INSERT INTO promesa_pago (conversacion_id, pension_id, monto, fecha_compromiso)
            VALUES (v_conv.id, v_pen.id, round(v_pen.valor / 2, 2), v_d15),
                   (v_conv.id, v_pen.id, v_pen.valor - round(v_pen.valor / 2, 2), v_d20);
            v_mitad := v_mitad + round(v_pen.valor / 2, 2);
        END IF;
        v_total  := v_total + v_pen.valor;
        v_hechas := v_hechas + 1;
    END LOOP;

    IF v_hechas = 0 THEN
        UPDATE conversacion_cobranza SET escalado_humano = TRUE, estado = 'escalada' WHERE id = v_conv.id;
        RETURN QUERY SELECT FALSE, format('Hola %s, ya registraste el máximo de 2 promesas para esta pensión. Una persona de la secretaría te contactará para ayudarte.', v_rep.nombre), v_rep.codigo;
        RETURN;
    END IF;

    UPDATE conversacion_cobranza
       SET estado = 'acordada',
           resumen_ia = format('Opción %s elegida por WhatsApp el %s', p_opcion, p_fecha)
     WHERE id = v_conv.id;

    INSERT INTO auditoria (actor, accion, entidad, entidad_id, detalle)
    VALUES ('n8n', 'registrar_promesa', 'conversacion_cobranza', v_conv.id::text,
            jsonb_build_object('representante', v_rep.codigo, 'opcion', p_opcion,
                               'regla', CASE p_opcion WHEN 1 THEN 'pagar_hoy' WHEN 2 THEN 'prorroga_5_dias' ELSE 'fraccionar_2_pagos' END,
                               'total', v_total, 'pensiones', v_hechas, 'omitidas_por_limite', v_saltadas,
                               'limite_promesas_por_pension', 2, 'fecha', p_fecha));

    RETURN QUERY SELECT TRUE,
        CASE p_opcion
          WHEN 1 THEN format('✅ Listo, %s. Registramos tu compromiso de pagar hoy $%s de la pensión de %s. Puedes pagar en secretaría o por transferencia. ¡Gracias!', v_rep.nombre, to_char(v_total, 'FM999990.00'), v_mesn)
          WHEN 2 THEN format('✅ Prórroga registrada, %s: tienes hasta el %s de %s para pagar $%s.', v_rep.nombre, extract(day FROM v_d15), v_mesn, to_char(v_total, 'FM999990.00'))
          ELSE format('✅ Pago fraccionado registrado, %s: $%s hasta el %s de %s y $%s hasta el %s de %s.', v_rep.nombre,
                      to_char(v_mitad, 'FM999990.00'), extract(day FROM v_d15), v_mesn,
                      to_char(v_total - v_mitad, 'FM999990.00'), extract(day FROM v_d20), v_mesn)
        END,
        v_rep.codigo;
END $$;

-- Marca una notificación como enviada o fallida (la llama n8n después de enviar)
CREATE OR REPLACE FUNCTION cobranza_marcar_notificacion(p_id bigint, p_enviado boolean)
RETURNS void LANGUAGE sql SET search_path = public AS $$
    UPDATE notificacion
       SET estado = CASE WHEN p_enviado THEN 'enviado' ELSE 'fallido' END,
           enviado_en = CASE WHEN p_enviado THEN now() END
     WHERE id = p_id;
$$;

-- Seguridad: solo n8n_app puede ejecutarlas (nada por la API pública)
REVOKE ALL ON FUNCTION telefono_whatsapp(text), nombre_mes(text),
                       cobranza_del_dia(date, text), cobranza_registrar_opcion(text, int, date),
                       cobranza_marcar_notificacion(bigint, boolean)
    FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION telefono_whatsapp(text), nombre_mes(text),
                          cobranza_del_dia(date, text), cobranza_registrar_opcion(text, int, date),
                          cobranza_marcar_notificacion(bigint, boolean)
    TO n8n_app;

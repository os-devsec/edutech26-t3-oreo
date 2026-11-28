-- =============================================
-- Reinicia la familia de prueba REP-900 (Diego Ruiz) como DEUDORA
-- para repetir la demo desde cero. Se puede ejecutar las veces que haga falta.
--   · Septiembre pagada, octubre y noviembre vencidas ($740.00), diciembre en adelante por vencer
--   · Sin promesas, conversaciones ni notificaciones previas
--   · Caso de permanencia abierto con el puntaje recalculado
-- La auditoría NO se borra (trazabilidad): se agrega un registro del reinicio.
-- =============================================
BEGIN;

DELETE FROM promesa_pago pr
 USING pension p, estudiante e
 WHERE pr.pension_id = p.id AND p.estudiante_codigo = e.codigo AND e.representante_codigo = 'REP-900';

DELETE FROM notificacion WHERE representante_codigo = 'REP-900';

DELETE FROM conversacion_cobranza cc
 USING caso_permanencia c
 WHERE cc.caso_id = c.id AND c.representante_codigo = 'REP-900';

UPDATE pension p
   SET estado = CASE WHEN p.mes = '2026-09' THEN 'pagado'
                     WHEN p.mes IN ('2026-10', '2026-11') THEN 'vencido'
                     ELSE 'por_vencer' END,
       fecha_pago = CASE WHEN p.mes = '2026-09' THEN DATE '2026-09-16' END
  FROM estudiante e
 WHERE e.codigo = p.estudiante_codigo AND e.representante_codigo = 'REP-900';

-- Un solo caso abierto, con el riesgo actual
DELETE FROM caso_permanencia c
 WHERE c.representante_codigo = 'REP-900'
   AND c.id <> (SELECT min(id) FROM caso_permanencia WHERE representante_codigo = 'REP-900');
UPDATE caso_permanencia c
   SET estado = 'abierto', puntaje_riesgo = v.puntaje_riesgo, nivel = v.nivel, factores = v.factores
  FROM v_riesgo_permanencia v
 WHERE v.representante_codigo = c.representante_codigo AND c.representante_codigo = 'REP-900';
INSERT INTO caso_permanencia (representante_codigo, puntaje_riesgo, nivel, factores, estado)
SELECT representante_codigo, puntaje_riesgo, nivel, factores, 'abierto'
  FROM v_riesgo_permanencia
 WHERE representante_codigo = 'REP-900'
   AND NOT EXISTS (SELECT 1 FROM caso_permanencia WHERE representante_codigo = 'REP-900');

INSERT INTO auditoria (actor, accion, entidad, entidad_id, detalle)
VALUES ('usuario', 'reiniciar_familia_demo', 'representante', 'REP-900',
        '{"motivo": "volver a dejar a la familia de prueba como deudora para la demo"}');

COMMIT;

-- Verificación: debe decir 740.00 vencido, 4 cuotas, 0 promesas, 0 conversaciones
SELECT ficha_familia('0987392750') -> 'deuda' ->> 'total_vencido' AS total_vencido,
       ficha_familia('0987392750') -> 'deuda' ->> 'cuotas_vencidas' AS cuotas_vencidas,
       (SELECT count(*) FROM promesa_pago pr JOIN pension p ON p.id = pr.pension_id
          JOIN estudiante e ON e.codigo = p.estudiante_codigo WHERE e.representante_codigo = 'REP-900') AS promesas,
       (SELECT count(*) FROM conversacion_cobranza cc JOIN caso_permanencia c ON c.id = cc.caso_id
         WHERE c.representante_codigo = 'REP-900') AS conversaciones,
       (SELECT estado FROM caso_permanencia WHERE representante_codigo = 'REP-900') AS caso;

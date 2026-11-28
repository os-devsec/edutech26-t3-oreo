-- =============================================
-- Familia de prueba para la demo de cobranza por WhatsApp (REP-900)
-- Datos ficticios salvo el teléfono, que es el del sujeto de pruebas
-- (cámbialo por el número que recibirá los mensajes en la demo).
-- =============================================
BEGIN;

INSERT INTO representante (codigo, nombre, telefono, correo)
VALUES ('REP-900', 'Diego Ruiz', '0987392750', 'diego.ruiz@ejemplo.test');

INSERT INTO estudiante (codigo, representante_codigo, curso, paralelo, beca_porcentaje, estado, fecha_ingreso, nombre)
VALUES ('EST-900', 'REP-900', '9no EGB', 'A', 0, 'activo', '2024-09-01', 'Mateo Ruiz'),
       ('EST-901', 'REP-900', '1ro BGU', 'B', 0, 'activo', '2023-09-01', 'Valentina Ruiz');

-- Pensiones 2026-2027: septiembre pagada tarde, octubre y noviembre vencidas, diciembre en adelante por vencer
INSERT INTO pension (estudiante_codigo, mes, valor, fecha_vencimiento, estado, fecha_pago)
SELECT e.codigo, to_char(x.mes_ini, 'YYYY-MM'), 185.00, x.mes_ini + 9,
       CASE WHEN x.mes_ini = DATE '2026-09-01' THEN 'pagado'
            WHEN x.mes_ini IN (DATE '2026-10-01', DATE '2026-11-01') THEN 'vencido'
            ELSE 'por_vencer' END,
       CASE WHEN x.mes_ini = DATE '2026-09-01' THEN DATE '2026-09-16' END
  FROM (VALUES ('EST-900'), ('EST-901')) AS e(codigo)
 CROSS JOIN generate_series(DATE '2026-09-01', DATE '2027-06-01', INTERVAL '1 month') AS g(ts)
 CROSS JOIN LATERAL (SELECT g.ts::date AS mes_ini) AS x;

-- Asistencia en los días lectivos del dataset: Mateo falta cada vez más; Valentina asiste normal
INSERT INTO asistencia (estudiante_codigo, fecha, estado)
SELECT 'EST-900', d.fecha,
       CASE WHEN d.fecha >= DATE '2025-12-01' AND d.n % 3 = 0 THEN 'ausente'
            WHEN d.fecha <  DATE '2025-12-01' AND d.n % 9 = 0 THEN 'ausente'
            WHEN d.n % 7 = 0 THEN 'atrasado'
            ELSE 'presente' END
  FROM (SELECT f.fecha, ROW_NUMBER() OVER (ORDER BY f.fecha) AS n
          FROM (SELECT DISTINCT fecha FROM asistencia WHERE fecha >= DATE '2025-09-01' AND estudiante_codigo LIKE 'EST-0%') f) d
UNION ALL
SELECT 'EST-901', d.fecha,
       CASE WHEN d.n % 25 = 0 THEN 'justificado' ELSE 'presente' END
  FROM (SELECT f.fecha, ROW_NUMBER() OVER (ORDER BY f.fecha) AS n
          FROM (SELECT DISTINCT fecha FROM asistencia WHERE fecha >= DATE '2025-09-01' AND estudiante_codigo LIKE 'EST-0%') f) d;

-- Notas 2025-2026: Mateo cae del 7,8 al 5,9; Valentina estable en ~8,6
INSERT INTO nota (estudiante_codigo, anio_lectivo, quimestre, parcial, materia, nota)
SELECT 'EST-900', '2025-2026', q.q, p.p, m.mat,
       GREATEST(0, LEAST(10, ROUND((7.9 - ((q.q - 1) * 3 + p.p - 1) * 0.38 + ((ascii(m.mat) % 5) - 2) * 0.15)::numeric, 2)))
  FROM (SELECT DISTINCT materia AS mat FROM nota) m, generate_series(1, 2) AS q(q), generate_series(1, 3) AS p(p)
UNION ALL
SELECT 'EST-901', '2025-2026', q.q, p.p, m.mat,
       ROUND((8.6 + ((ascii(m.mat) % 5) - 2) * 0.2)::numeric, 2)
  FROM (SELECT DISTINCT materia AS mat FROM nota) m, generate_series(1, 2) AS q(q), generate_series(1, 3) AS p(p);

INSERT INTO caso_permanencia (representante_codigo, puntaje_riesgo, nivel, factores, estado)
SELECT representante_codigo, puntaje_riesgo, nivel, factores, 'abierto'
  FROM v_riesgo_permanencia WHERE representante_codigo = 'REP-900';

INSERT INTO auditoria (actor, accion, entidad, entidad_id, detalle)
VALUES ('usuario', 'crear_familia_demo', 'representante', 'REP-900',
        '{"motivo": "sujeto de pruebas para la demo de cobranza por WhatsApp"}');

COMMIT;

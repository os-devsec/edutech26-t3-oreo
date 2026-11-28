-- =====================================================================
-- Carga de los CSV del colegio ficticio + datos sintéticos adicionales
-- [Versión Supabase] El SQL Editor de Supabase no admite \copy: los CSV se
-- descargan del repositorio público con la extensión http (pgsql-http).
--   Fuente: https://github.com/os-devsec/edutech26-t3-oreo/tree/main/data
-- Requiere haber ejecutado antes 01_esquema.sql.
-- Todos los datos son sintéticos (ver README del dataset).
-- =====================================================================

CREATE EXTENSION IF NOT EXISTS http WITH SCHEMA extensions;

BEGIN;

SELECT extensions.http_set_curlopt('CURLOPT_TIMEOUT_MS', '120000');

-- ---------------------------------------------------------------------
-- Descarga: una fila por línea de cada CSV (sin encabezado), ya separada en columnas.
-- Los CSV del dataset no tienen comas dentro de los valores ni comillas.
-- ---------------------------------------------------------------------
CREATE TEMP TABLE stg_csv ON COMMIT DROP AS
SELECT f.archivo,
       l.n,
       string_to_array(rtrim(l.linea, E'\r'), ',') AS c
  FROM (VALUES ('estudiantes'), ('pensiones'), ('docentes'),
               ('horarios'), ('asistencia'), ('notas')) AS f(archivo)
 CROSS JOIN LATERAL (
       SELECT (extensions.http_get(
                 'https://raw.githubusercontent.com/os-devsec/edutech26-t3-oreo/main/data/'
                 || f.archivo || '.csv')).content AS cuerpo
       ) AS r
 CROSS JOIN LATERAL regexp_split_to_table(r.cuerpo, E'\n') WITH ORDINALITY AS l(linea, n)
 WHERE l.n > 1
   AND btrim(l.linea, E' \r') <> '';

-- Control: si alguna descarga falló, se detiene todo (nada queda a medias).
DO $$
DECLARE
    esperado CONSTANT jsonb := '{"estudiantes":240,"pensiones":2400,"docentes":14,
                                 "horarios":420,"asistencia":18480,"notas":10080}';
    k text;
    filas int;
BEGIN
    FOR k IN SELECT jsonb_object_keys(esperado) LOOP
        SELECT count(*) INTO filas FROM stg_csv WHERE archivo = k;
        IF filas <> (esperado ->> k)::int THEN
            RAISE EXCEPTION 'El CSV % trajo % filas y se esperaban %', k, filas, esperado ->> k;
        END IF;
    END LOOP;
END $$;

-- ---------------------------------------------------------------------
-- Staging: estudiantes.csv y pensiones.csv traen columnas que viven en otras tablas
-- ---------------------------------------------------------------------
CREATE TEMP TABLE stg_estudiante ON COMMIT DROP AS
SELECT c[1] AS codigo, c[2] AS nombre_ficticio, c[3] AS curso, c[4] AS paralelo,
       c[5]::int AS anio_nacimiento, c[6] AS genero, c[7] AS necesidad_educativa,
       c[8]::int AS beca_porcentaje, c[9] AS representante_codigo, c[10]::date AS fecha_ingreso
  FROM stg_csv WHERE archivo = 'estudiantes';

CREATE TEMP TABLE stg_pension ON COMMIT DROP AS
SELECT c[1] AS codigo_estudiante, c[2] AS mes, c[3]::numeric AS valor, c[4] AS estado,
       nullif(c[5], '')::date AS fecha_pago
  FROM stg_csv WHERE archivo = 'pensiones';

-- ---------------------------------------------------------------------
-- REPRESENTANTE: el CSV solo trae el código; el resto se genera sintético y determinista
-- (la cédula es ficticia: no corresponde a ninguna persona ni valida el dígito verificador)
-- ---------------------------------------------------------------------
INSERT INTO representante (codigo, nombre, telefono, cedula, nacionalidad, direccion, correo)
SELECT r.codigo,
       'Representante ficticio ' || r.n,
       '09' || lpad(((r.n * 7919)   % 100000000)::text, 8, '0'),
       '17' || lpad(((r.n * 104729) % 100000000)::text, 8, '0'),
       CASE WHEN r.n % 29 = 0 THEN 'Venezolana'
            WHEN r.n % 17 = 0 THEN 'Colombiana'
            ELSE 'Ecuatoriana' END,
       'Calle ficticia ' || r.n || ', Quito',
       'rep' || lpad(r.n::text, 3, '0') || '@ejemplo.test'
  FROM (SELECT DISTINCT representante_codigo AS codigo,
                        substr(representante_codigo, 5)::int AS n
          FROM stg_estudiante) r;

-- ---------------------------------------------------------------------
-- ESTUDIANTE y MATRICULA (matrícula inventada: 200 USD, pensión base 185 USD menos beca)
-- ---------------------------------------------------------------------
INSERT INTO estudiante (codigo, nombre, curso, paralelo, anio_nacimiento, genero,
                        necesidad_educativa, representante_codigo, fecha_ingreso)
SELECT codigo, nombre_ficticio, curso, paralelo, anio_nacimiento, genero,
       necesidad_educativa, representante_codigo, fecha_ingreso
  FROM stg_estudiante;

INSERT INTO matricula (estudiante_codigo, representante_codigo, anio_lectivo, curso, paralelo,
                       valor_matricula, beca_porcentaje, valor_pension_mensual,
                       estado_contrato, fecha_matricula, fecha_firma)
SELECT codigo, representante_codigo, '2025-2026', curso, paralelo,
       200.00, beca_porcentaje, ROUND(185 * (100 - beca_porcentaje) / 100.0, 2),
       'vigente', fecha_ingreso, fecha_ingreso + TIME '10:00'
  FROM stg_estudiante;

-- ---------------------------------------------------------------------
-- PENSION y PAGO histórico
-- ---------------------------------------------------------------------
INSERT INTO pension (matricula_id, mes, valor, fecha_vencimiento, estado)
SELECT m.id, s.mes, s.valor, (s.mes || '-10')::date, s.estado
  FROM stg_pension s
  JOIN matricula m ON m.estudiante_codigo = s.codigo_estudiante AND m.anio_lectivo = '2025-2026';

INSERT INTO pago (pension_id, monto, fecha_pago, estado, canal, nro_intento, idempotency_key)
SELECT p.id, s.valor, s.fecha_pago, 'exitoso', 'transferencia', 1, 'hist-' || p.id
  FROM stg_pension s
  JOIN matricula m ON m.estudiante_codigo = s.codigo_estudiante AND m.anio_lectivo = '2025-2026'
  JOIN pension   p ON p.matricula_id = m.id AND p.mes = s.mes
 WHERE s.estado = 'pagado';

-- ---------------------------------------------------------------------
-- DOCENTE, HORARIO, ASISTENCIA, NOTA (columnas en el mismo orden que el CSV)
-- ---------------------------------------------------------------------
INSERT INTO docente (codigo, nombre, materia_principal)
SELECT c[1], c[2], c[3] FROM stg_csv WHERE archivo = 'docentes';

INSERT INTO horario (curso, paralelo, dia, hora_inicio, hora_fin, materia, docente_codigo)
SELECT c[1], c[2], c[3], c[4]::time, c[5]::time, c[6], c[7] FROM stg_csv WHERE archivo = 'horarios';

INSERT INTO asistencia (estudiante_codigo, fecha, estado)
SELECT c[1], c[2]::date, c[3] FROM stg_csv WHERE archivo = 'asistencia';

INSERT INTO nota (estudiante_codigo, anio_lectivo, quimestre, parcial, materia, nota)
SELECT c[1], c[2], c[3]::smallint, c[4]::smallint, c[5], c[6]::numeric FROM stg_csv WHERE archivo = 'notas';

-- ---------------------------------------------------------------------
-- DEMO de la pasarela: tarjetas simuladas para REP-001..REP-030 con cobro automático
-- Tokens falsos tipo "tok_sim_*": no hay ningún número de tarjeta real en la base.
-- ---------------------------------------------------------------------
INSERT INTO metodo_pago (representante_codigo, token_pasarela, marca, ultimos4,
                         mes_expiracion, anio_expiracion, nombre_titular,
                         estado, es_predeterminada, consentimiento_fecha)
SELECT codigo, 'tok_sim_' || md5(codigo), 'visa', '4242',
       12, 2028, 'TITULAR FICTICIO', 'activa', TRUE, TIMESTAMPTZ '2025-09-01 09:00-05'
  FROM representante
 WHERE substr(codigo, 5)::int <= 30;

INSERT INTO cobro_automatico (matricula_id, metodo_pago_id, dia_cobro, activo, max_reintentos, proximo_cobro)
SELECT m.id, mp.id, 1, TRUE, 3, DATE '2026-02-01'
  FROM matricula m
  JOIN metodo_pago mp ON mp.representante_codigo = m.representante_codigo;

COMMIT;

-- Verificación rápida (resultado esperado):
SELECT (SELECT count(*) FROM representante)    AS representantes,   -- 204
       (SELECT count(*) FROM estudiante)       AS estudiantes,      -- 240
       (SELECT count(*) FROM matricula)        AS matriculas,       -- 240
       (SELECT count(*) FROM pension)          AS pensiones,        -- 2400
       (SELECT count(*) FROM pago)             AS pagos,            -- 1126
       (SELECT count(*) FROM docente)          AS docentes,         -- 14
       (SELECT count(*) FROM horario)          AS horarios,         -- 420
       (SELECT count(*) FROM asistencia)       AS asistencias,      -- 18480
       (SELECT count(*) FROM nota)             AS notas,            -- 10080
       (SELECT count(*) FROM metodo_pago)      AS metodos_pago,
       (SELECT count(*) FROM cobro_automatico) AS cobros_automaticos;

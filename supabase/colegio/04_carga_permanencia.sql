-- =============================================
-- Carga de datos para el modelo de permanencia (ejecutar después de 03_permanencia.sql)
-- Los CSV se descargan del repositorio público con la extensión http.
--   Fuente: https://github.com/os-devsec/edutech26-t3-oreo/tree/main/data
-- Todos los datos son sintéticos.
-- =============================================

CREATE EXTENSION IF NOT EXISTS http WITH SCHEMA extensions;

BEGIN;

SELECT extensions.http_set_curlopt('CURLOPT_TIMEOUT_MS', '120000');

CREATE TEMP TABLE stg_csv ON COMMIT DROP AS
SELECT f.archivo,
       string_to_array(rtrim(l.linea, E'\r'), ',') AS c
  FROM (VALUES ('estudiantes'), ('pensiones'), ('asistencia'), ('notas')) AS f(archivo)
 CROSS JOIN LATERAL (
       SELECT (extensions.http_get(
                 'https://raw.githubusercontent.com/os-devsec/edutech26-t3-oreo/main/data/'
                 || f.archivo || '.csv')).content AS cuerpo
       ) AS r
 CROSS JOIN LATERAL regexp_split_to_table(r.cuerpo, E'\n') WITH ORDINALITY AS l(linea, n)
 WHERE l.n > 1
   AND btrim(l.linea, E' \r') <> '';

-- Control: si alguna descarga falló, se detiene todo
DO $$
DECLARE
    esperado CONSTANT jsonb := '{"estudiantes":240,"pensiones":2400,"asistencia":18480,"notas":10080}';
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

-- estudiantes.csv: codigo, nombre_ficticio, curso, paralelo, anio_nacimiento, genero,
--                  necesidad_educativa, beca_porcentaje, representante_codigo, fecha_ingreso

-- REPRESENTANTE: el CSV solo trae el código; nombre, teléfono y correo son sintéticos
INSERT INTO representante (codigo, nombre, telefono, correo)
SELECT r.codigo,
       'Representante ficticio ' || r.n,
       '09' || lpad(((r.n * 7919) % 100000000)::text, 8, '0'),
       'rep' || lpad(r.n::text, 3, '0') || '@ejemplo.test'
  FROM (SELECT DISTINCT c[9] AS codigo, substr(c[9], 5)::int AS n
          FROM stg_csv WHERE archivo = 'estudiantes') r;

INSERT INTO estudiante (codigo, representante_codigo, curso, paralelo, beca_porcentaje, estado, fecha_ingreso)
SELECT c[1], c[9], c[3], c[4], c[8]::smallint, 'activo', c[10]::date
  FROM stg_csv WHERE archivo = 'estudiantes';

-- pensiones.csv: codigo_estudiante, mes, valor, estado, fecha_pago (vence el día 10)
INSERT INTO pension (estudiante_codigo, mes, valor, fecha_vencimiento, estado, fecha_pago)
SELECT c[1], c[2], c[3]::numeric, (c[2] || '-10')::date, c[4], nullif(c[5], '')::date
  FROM stg_csv WHERE archivo = 'pensiones';

-- asistencia.csv: los estados del dataset se traducen a los del modelo
INSERT INTO asistencia (estudiante_codigo, fecha, estado)
SELECT c[1], c[2]::date,
       CASE c[3] WHEN 'presente'            THEN 'presente'
                 WHEN 'atraso'              THEN 'atrasado'
                 WHEN 'falta_justificada'   THEN 'justificado'
                 WHEN 'falta_injustificada' THEN 'ausente' END
  FROM stg_csv WHERE archivo = 'asistencia';

-- notas.csv: codigo_estudiante, anio_lectivo, quimestre, parcial, materia, nota
INSERT INTO nota (estudiante_codigo, anio_lectivo, quimestre, parcial, materia, nota)
SELECT c[1], c[2], c[3]::smallint, c[4]::smallint, c[5], c[6]::numeric
  FROM stg_csv WHERE archivo = 'notas';

COMMIT;

-- Verificación (esperado: 204 · 240 · 2400 · 18480 · 10080)
SELECT (SELECT count(*) FROM representante) AS representantes,
       (SELECT count(*) FROM estudiante)    AS estudiantes,
       (SELECT count(*) FROM pension)       AS pensiones,
       (SELECT count(*) FROM asistencia)    AS asistencias,
       (SELECT count(*) FROM nota)          AS notas;

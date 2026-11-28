-- =============================================
-- Carga de docentes y horarios (materias por curso y paralelo)
-- Ejecutar después de 08_materias_y_pago_a_demanda.sql
-- Fuente: data/docentes.csv y data/horarios.csv del repositorio (datos sintéticos)
-- =============================================
BEGIN;

SELECT extensions.http_set_curlopt('CURLOPT_TIMEOUT_MS', '120000');

CREATE TEMP TABLE stg_csv2 ON COMMIT DROP AS
SELECT f.archivo, string_to_array(rtrim(l.linea, E'\r'), ',') AS c
  FROM (VALUES ('docentes'), ('horarios')) AS f(archivo)
 CROSS JOIN LATERAL (SELECT (extensions.http_get(
         'https://raw.githubusercontent.com/os-devsec/edutech26-t3-oreo/main/data/' || f.archivo || '.csv')).content AS cuerpo) r
 CROSS JOIN LATERAL regexp_split_to_table(r.cuerpo, E'\n') WITH ORDINALITY AS l(linea, n)
 WHERE l.n > 1 AND btrim(l.linea, E' \r') <> '';

INSERT INTO docente (codigo, nombre, materia_principal)
SELECT c[1], c[2], c[3] FROM stg_csv2 WHERE archivo = 'docentes'
ON CONFLICT (codigo) DO UPDATE SET nombre = EXCLUDED.nombre, materia_principal = EXCLUDED.materia_principal;

INSERT INTO horario (curso, paralelo, dia, hora_inicio, hora_fin, materia, docente_codigo)
SELECT c[1], c[2], translate(lower(c[3]), 'áéíóú', 'aeiou'), c[4]::time, c[5]::time, c[6], nullif(c[7], '')
  FROM stg_csv2 WHERE archivo = 'horarios'
ON CONFLICT (curso, paralelo, dia, hora_inicio) DO UPDATE
   SET hora_fin = EXCLUDED.hora_fin, materia = EXCLUDED.materia, docente_codigo = EXCLUDED.docente_codigo;

COMMIT;

SELECT (SELECT count(*) FROM docente) AS docentes,
       (SELECT count(*) FROM horario) AS bloques_horario,
       (SELECT count(DISTINCT (curso, paralelo)) FROM horario) AS cursos_con_horario;

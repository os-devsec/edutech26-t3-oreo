-- =============================================
-- BASE DE DATOS: GESTION DE PERMANENCIA ESCOLAR
-- MOTOR: PostgreSQL (Supabase)
-- Reemplaza el esquema de 01_esquema.sql: borra lo que el modelo de
-- permanencia no usa y crea las tablas, vistas y permisos nuevos.
-- Datos: ejecutar después 04_carga_permanencia.sql.
-- =============================================

-- =============================================
-- 0. LIMPIEZA DEL ESQUEMA ANTERIOR (no se usa en el modelo de permanencia)
-- =============================================
DROP VIEW IF EXISTS v_mora_por_familia, v_alerta_temprana CASCADE;
DROP FUNCTION IF EXISTS cobros_pendientes(DATE) CASCADE;
DROP FUNCTION IF EXISTS marcar_pensiones_vencidas(DATE) CASCADE;
DROP TABLE IF EXISTS cobro_automatico, pago, metodo_pago, matricula, horario, docente,
                     nota, asistencia, pension, estudiante, representante CASCADE;
DROP FUNCTION IF EXISTS fn_pago_sincroniza_pension() CASCADE;

-- =============================================
-- 1. REPRESENTANTE
-- =============================================
CREATE TABLE representante (
    codigo VARCHAR(20) PRIMARY KEY,
    nombre VARCHAR(150) NOT NULL,
    telefono VARCHAR(20) NOT NULL,
    correo VARCHAR(150)
);

-- =============================================
-- 2. ESTUDIANTE
-- =============================================
CREATE TABLE estudiante (
    codigo VARCHAR(20) PRIMARY KEY,
    representante_codigo VARCHAR(20) NOT NULL,
    curso VARCHAR(50) NOT NULL,
    paralelo CHAR(1),
    beca_porcentaje SMALLINT NOT NULL DEFAULT 0,
    estado VARCHAR(20) NOT NULL DEFAULT 'activo',
    fecha_ingreso DATE NOT NULL DEFAULT CURRENT_DATE,
    fecha_retiro DATE,
    motivo_retiro VARCHAR(255),

    CONSTRAINT fk_estudiante_representante
        FOREIGN KEY (representante_codigo)
        REFERENCES representante(codigo),

    CONSTRAINT chk_estudiante_beca
        CHECK (beca_porcentaje BETWEEN 0 AND 100),

    CONSTRAINT chk_estudiante_estado
        CHECK (estado IN ('activo', 'retirado'))
);

-- =============================================
-- 3. PENSION
-- =============================================
CREATE TABLE pension (
    id BIGSERIAL PRIMARY KEY,
    estudiante_codigo VARCHAR(20) NOT NULL,
    mes CHAR(7) NOT NULL,
    valor NUMERIC(10,2) NOT NULL,
    fecha_vencimiento DATE NOT NULL,
    estado VARCHAR(20) NOT NULL DEFAULT 'por_vencer',
    fecha_pago DATE,

    CONSTRAINT fk_pension_estudiante
        FOREIGN KEY (estudiante_codigo)
        REFERENCES estudiante(codigo),

    CONSTRAINT chk_pension_valor
        CHECK (valor >= 0),

    CONSTRAINT chk_pension_estado
        CHECK (estado IN ('pagado', 'vencido', 'por_vencer')),

    CONSTRAINT uq_pension_estudiante_mes
        UNIQUE (estudiante_codigo, mes)
);

-- =============================================
-- 4. ASISTENCIA
-- =============================================
CREATE TABLE asistencia (
    id BIGSERIAL PRIMARY KEY,
    estudiante_codigo VARCHAR(20) NOT NULL,
    fecha DATE NOT NULL,
    estado VARCHAR(20) NOT NULL,

    CONSTRAINT fk_asistencia_estudiante
        FOREIGN KEY (estudiante_codigo)
        REFERENCES estudiante(codigo),

    CONSTRAINT uq_asistencia_estudiante_fecha
        UNIQUE (estudiante_codigo, fecha),

    CONSTRAINT chk_asistencia_estado
        CHECK (estado IN ('presente', 'ausente', 'atrasado', 'justificado'))
);

-- =============================================
-- 5. NOTA
-- =============================================
CREATE TABLE nota (
    id BIGSERIAL PRIMARY KEY,
    estudiante_codigo VARCHAR(20) NOT NULL,
    anio_lectivo VARCHAR(20) NOT NULL,
    quimestre SMALLINT NOT NULL,
    parcial SMALLINT NOT NULL,
    materia VARCHAR(100) NOT NULL,
    nota NUMERIC(5,2) NOT NULL,

    CONSTRAINT fk_nota_estudiante
        FOREIGN KEY (estudiante_codigo)
        REFERENCES estudiante(codigo),

    CONSTRAINT chk_nota_quimestre
        CHECK (quimestre IN (1, 2)),

    CONSTRAINT chk_nota_parcial
        CHECK (parcial BETWEEN 1 AND 3),

    CONSTRAINT chk_nota_valor
        CHECK (nota BETWEEN 0 AND 10),

    CONSTRAINT uq_nota_estudiante
        UNIQUE (estudiante_codigo, anio_lectivo,
                quimestre, parcial, materia)
);

-- =============================================
-- 6. CASO PERMANENCIA
-- =============================================
CREATE TABLE caso_permanencia (
    id BIGSERIAL PRIMARY KEY,
    representante_codigo VARCHAR(20) NOT NULL,
    fecha_calculo DATE NOT NULL DEFAULT CURRENT_DATE,
    puntaje_riesgo NUMERIC(5,2) NOT NULL,
    nivel VARCHAR(20) NOT NULL,
    factores JSONB NOT NULL DEFAULT '{}',
    estado VARCHAR(20) NOT NULL DEFAULT 'abierto',
    resultado VARCHAR(20),

    CONSTRAINT fk_caso_representante
        FOREIGN KEY (representante_codigo)
        REFERENCES representante(codigo),

    CONSTRAINT chk_caso_puntaje
        CHECK (puntaje_riesgo BETWEEN 0 AND 100),

    CONSTRAINT chk_caso_nivel
        CHECK (nivel IN ('bajo', 'medio', 'alto')),

    CONSTRAINT chk_caso_estado
        CHECK (estado IN ('abierto', 'en_gestion', 'cerrado')),

    CONSTRAINT chk_caso_resultado
        CHECK (
            resultado IS NULL OR
            resultado IN ('retenido', 'retirado', 'sin_contacto')
        )
);

-- =============================================
-- 7. CONVERSACION COBRANZA
-- =============================================
CREATE TABLE conversacion_cobranza (
    id BIGSERIAL PRIMARY KEY,
    caso_id BIGINT NOT NULL,
    canal VARCHAR(30) NOT NULL,
    inicio TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    estado VARCHAR(30) NOT NULL DEFAULT 'iniciada',
    resumen_ia TEXT,
    escalado_humano BOOLEAN NOT NULL DEFAULT FALSE,

    CONSTRAINT fk_conversacion_caso
        FOREIGN KEY (caso_id)
        REFERENCES caso_permanencia(id),

    CONSTRAINT chk_conversacion_canal
        CHECK (canal IN ('whatsapp', 'correo', 'telefono', 'presencial'))
);

-- =============================================
-- 8. PROMESA DE PAGO
-- =============================================
CREATE TABLE promesa_pago (
    id BIGSERIAL PRIMARY KEY,
    conversacion_id BIGINT NOT NULL,
    pension_id BIGINT NOT NULL,
    monto NUMERIC(10,2) NOT NULL,
    fecha_compromiso DATE NOT NULL,
    estado VARCHAR(20) NOT NULL DEFAULT 'pendiente',

    CONSTRAINT fk_promesa_conversacion
        FOREIGN KEY (conversacion_id)
        REFERENCES conversacion_cobranza(id),

    CONSTRAINT fk_promesa_pension
        FOREIGN KEY (pension_id)
        REFERENCES pension(id),

    CONSTRAINT chk_promesa_monto
        CHECK (monto > 0),

    CONSTRAINT chk_promesa_estado
        CHECK (estado IN ('pendiente', 'cumplida', 'incumplida'))
);

-- =============================================
-- 9. PROPUESTA BECA
-- =============================================
CREATE TABLE propuesta_beca (
    id BIGSERIAL PRIMARY KEY,
    caso_id BIGINT NOT NULL,
    estudiante_codigo VARCHAR(20) NOT NULL,
    porcentaje SMALLINT NOT NULL,
    meses SMALLINT NOT NULL,
    estado VARCHAR(20) NOT NULL DEFAULT 'propuesta',
    aprobado_por VARCHAR(150),

    CONSTRAINT fk_beca_caso
        FOREIGN KEY (caso_id)
        REFERENCES caso_permanencia(id),

    CONSTRAINT fk_beca_estudiante
        FOREIGN KEY (estudiante_codigo)
        REFERENCES estudiante(codigo),

    CONSTRAINT chk_beca_porcentaje
        CHECK (porcentaje BETWEEN 1 AND 100),

    CONSTRAINT chk_beca_meses
        CHECK (meses > 0),

    CONSTRAINT chk_beca_estado
        CHECK (estado IN ('propuesta', 'aprobada', 'rechazada'))
);

-- =============================================
-- 10. NOTIFICACION
-- =============================================
CREATE TABLE notificacion (
    id BIGSERIAL PRIMARY KEY,
    representante_codigo VARCHAR(20) NOT NULL,
    caso_id BIGINT NOT NULL,
    canal VARCHAR(30) NOT NULL,
    plantilla VARCHAR(100) NOT NULL,
    estado VARCHAR(30) NOT NULL DEFAULT 'pendiente',
    enviado_en TIMESTAMPTZ,

    CONSTRAINT fk_notificacion_representante
        FOREIGN KEY (representante_codigo)
        REFERENCES representante(codigo),

    CONSTRAINT fk_notificacion_caso
        FOREIGN KEY (caso_id)
        REFERENCES caso_permanencia(id),

    CONSTRAINT chk_notificacion_canal
        CHECK (canal IN ('whatsapp', 'correo')),

    CONSTRAINT chk_notificacion_estado
        CHECK (estado IN ('pendiente', 'enviado', 'fallido'))
);

-- =============================================
-- 11. AUDITORIA
-- =============================================
CREATE TABLE auditoria (
    id BIGSERIAL PRIMARY KEY,
    actor VARCHAR(20) NOT NULL,
    accion VARCHAR(100) NOT NULL,
    entidad VARCHAR(100) NOT NULL,
    entidad_id VARCHAR(50) NOT NULL,
    detalle JSONB NOT NULL DEFAULT '{}',
    creado_en TIMESTAMPTZ NOT NULL DEFAULT NOW(),

    CONSTRAINT chk_auditoria_actor
        CHECK (actor IN ('ia', 'usuario', 'n8n'))
);

-- =============================================
-- 12. INDICES
-- =============================================
CREATE INDEX idx_estudiante_representante ON estudiante(representante_codigo);
CREATE INDEX idx_pension_estudiante ON pension(estudiante_codigo);
CREATE INDEX idx_pension_estado_vencimiento ON pension(estado, fecha_vencimiento);
CREATE INDEX idx_asistencia_fecha ON asistencia(fecha);
CREATE INDEX idx_nota_estudiante ON nota(estudiante_codigo);
CREATE INDEX idx_caso_representante ON caso_permanencia(representante_codigo);
CREATE INDEX idx_caso_estado_nivel ON caso_permanencia(estado, nivel);
CREATE INDEX idx_conversacion_caso ON conversacion_cobranza(caso_id);
CREATE INDEX idx_promesa_estado_fecha ON promesa_pago(estado, fecha_compromiso);
CREATE INDEX idx_notificacion_representante ON notificacion(representante_codigo);
CREATE INDEX idx_auditoria_entidad ON auditoria(entidad, entidad_id);
CREATE INDEX idx_auditoria_creado ON auditoria(creado_en);
-- Índices para las FK restantes (recomendación del Performance Advisor)
CREATE INDEX idx_promesa_conversacion ON promesa_pago(conversacion_id);
CREATE INDEX idx_promesa_pension ON promesa_pago(pension_id);
CREATE INDEX idx_beca_caso ON propuesta_beca(caso_id);
CREATE INDEX idx_beca_estudiante ON propuesta_beca(estudiante_codigo);
CREATE INDEX idx_notificacion_caso ON notificacion(caso_id);

-- =============================================
-- 13. VISTAS · SEÑALES
-- Los datos del dataset tienen corte en enero de 2026: las tendencias se
-- miden contra el último mes y el último parcial CON DATOS, no contra hoy.
-- =============================================

-- Pagos por familia
CREATE VIEW v_pagos_familia AS
SELECT r.codigo AS representante_codigo,
       r.nombre,
       COUNT(p.id) FILTER (WHERE p.estado = 'vencido')                       AS cuotas_vencidas,
       COALESCE(SUM(p.valor) FILTER (WHERE p.estado = 'vencido'), 0)         AS monto_vencido,
       COUNT(DISTINCT p.mes) FILTER (WHERE p.estado = 'vencido')             AS meses_vencidos,
       COUNT(p.id) FILTER (WHERE p.fecha_pago > p.fecha_vencimiento)         AS pagos_tardios,
       COALESCE(ROUND(AVG(p.fecha_pago - p.fecha_vencimiento)
                FILTER (WHERE p.fecha_pago > p.fecha_vencimiento), 1), 0)    AS dias_promedio_atraso
  FROM representante r
  LEFT JOIN estudiante e ON e.representante_codigo = r.codigo
  LEFT JOIN pension p    ON p.estudiante_codigo = e.codigo
 GROUP BY r.codigo, r.nombre;

-- Asistencia: último mes con datos vs. el mes anterior (en puntos porcentuales)
CREATE VIEW v_tendencia_asistencia AS
WITH ref AS (
    SELECT date_trunc('month', MAX(fecha))::date AS mes_ultimo FROM asistencia
), base AS (
    SELECT a.estudiante_codigo, a.estado,
           (a.fecha >= ref.mes_ultimo) AS es_ultimo
      FROM asistencia a CROSS JOIN ref
     WHERE a.fecha >= (ref.mes_ultimo - INTERVAL '1 month')
), agg AS (
    SELECT estudiante_codigo,
           ROUND(100.0 * COUNT(*) FILTER (WHERE es_ultimo AND estado = 'ausente')
                 / NULLIF(COUNT(*) FILTER (WHERE es_ultimo), 0), 1)          AS pct_faltas_ultimo,
           ROUND(100.0 * COUNT(*) FILTER (WHERE NOT es_ultimo AND estado = 'ausente')
                 / NULLIF(COUNT(*) FILTER (WHERE NOT es_ultimo), 0), 1)      AS pct_faltas_anterior,
           ROUND(100.0 * COUNT(*) FILTER (WHERE es_ultimo AND estado = 'atrasado')
                 / NULLIF(COUNT(*) FILTER (WHERE es_ultimo), 0), 1)          AS pct_atrasos_ultimo,
           ROUND(100.0 * COUNT(*) FILTER (WHERE NOT es_ultimo AND estado = 'atrasado')
                 / NULLIF(COUNT(*) FILTER (WHERE NOT es_ultimo), 0), 1)      AS pct_atrasos_anterior
      FROM base
     GROUP BY estudiante_codigo
)
SELECT e.codigo AS estudiante_codigo,
       e.representante_codigo,
       (SELECT mes_ultimo FROM ref)                                          AS mes_referencia,
       COALESCE(g.pct_faltas_ultimo, 0)                                      AS pct_faltas_ultimo,
       COALESCE(g.pct_faltas_anterior, 0)                                    AS pct_faltas_anterior,
       COALESCE(g.pct_faltas_ultimo, 0) - COALESCE(g.pct_faltas_anterior, 0) AS tendencia_faltas,
       COALESCE(g.pct_atrasos_ultimo, 0)                                     AS pct_atrasos_ultimo,
       COALESCE(g.pct_atrasos_anterior, 0)                                   AS pct_atrasos_anterior,
       COALESCE(g.pct_atrasos_ultimo, 0) - COALESCE(g.pct_atrasos_anterior, 0) AS tendencia_atrasos
  FROM estudiante e
  LEFT JOIN agg g ON g.estudiante_codigo = e.codigo;

-- Notas: último parcial con datos vs. el anterior
CREATE VIEW v_tendencia_notas AS
WITH por_parcial AS (
    SELECT estudiante_codigo, anio_lectivo, quimestre, parcial,
           ROUND(AVG(nota), 2)                    AS promedio,
           COUNT(*) FILTER (WHERE nota < 7)       AS materias_bajo_7,
           ROW_NUMBER() OVER (PARTITION BY estudiante_codigo
                              ORDER BY anio_lectivo DESC, quimestre DESC, parcial DESC) AS orden
      FROM nota
     GROUP BY estudiante_codigo, anio_lectivo, quimestre, parcial
)
SELECT e.codigo AS estudiante_codigo,
       e.representante_codigo,
       u.anio_lectivo,
       u.quimestre                                  AS quimestre_ultimo,
       u.parcial                                    AS parcial_ultimo,
       u.promedio                                   AS promedio_ultimo,
       a.promedio                                   AS promedio_anterior,
       COALESCE(u.materias_bajo_7, 0)               AS materias_bajo_7,
       ROUND(COALESCE(a.promedio - u.promedio, 0), 2) AS caida
  FROM estudiante e
  LEFT JOIN por_parcial u ON u.estudiante_codigo = e.codigo AND u.orden = 1
  LEFT JOIN por_parcial a ON a.estudiante_codigo = e.codigo AND a.orden = 2;

-- Riesgo de permanencia por familia (la lee el flujo nocturno para llenar caso_permanencia)
--   pagos 50 % · asistencia 25 % · académico 25 %, +5 si hay hermanos, +5 si la beca promedio es >= 25 %
--   nivel: alto >= 60 · medio >= 30 · bajo < 30
CREATE VIEW v_riesgo_permanencia AS
WITH hijos AS (
    SELECT e.representante_codigo,
           COUNT(*)                         AS hermanos,
           ROUND(AVG(e.beca_porcentaje), 1) AS beca_promedio,
           MAX(ta.pct_faltas_ultimo)        AS pct_faltas_max,
           MAX(ta.tendencia_faltas)         AS tendencia_faltas_max,
           MAX(ta.pct_atrasos_ultimo)       AS pct_atrasos_max,
           MIN(tn.promedio_ultimo)          AS promedio_min,
           SUM(tn.materias_bajo_7)          AS materias_bajo_7,
           MAX(tn.caida)                    AS caida_max
      FROM estudiante e
      LEFT JOIN v_tendencia_asistencia ta ON ta.estudiante_codigo = e.codigo
      LEFT JOIN v_tendencia_notas tn      ON tn.estudiante_codigo = e.codigo
     WHERE e.estado = 'activo'
     GROUP BY e.representante_codigo
), f AS (
    SELECT h.*, pf.nombre, pf.cuotas_vencidas, pf.monto_vencido, pf.meses_vencidos,
           pf.pagos_tardios, pf.dias_promedio_atraso,
           LEAST(100, pf.meses_vencidos * 30 + pf.pagos_tardios * 5
                      + LEAST(pf.dias_promedio_atraso, 30))::numeric                       AS f_pagos,
           LEAST(100, COALESCE(h.pct_faltas_max, 0) * 3
                      + GREATEST(COALESCE(h.tendencia_faltas_max, 0), 0) * 5
                      + COALESCE(h.pct_atrasos_max, 0))::numeric                           AS f_asistencia,
           LEAST(100, GREATEST(7 - COALESCE(h.promedio_min, 10), 0) * 25
                      + COALESCE(h.materias_bajo_7, 0) * 10
                      + GREATEST(COALESCE(h.caida_max, 0), 0) * 20)::numeric               AS f_academico
      FROM hijos h
      JOIN v_pagos_familia pf ON pf.representante_codigo = h.representante_codigo
), s AS (
    SELECT f.*,
           LEAST(100, GREATEST(0, ROUND(
               0.50 * f_pagos + 0.25 * f_asistencia + 0.25 * f_academico
               + CASE WHEN hermanos > 1 THEN 5 ELSE 0 END
               + CASE WHEN beca_promedio >= 25 THEN 5 ELSE 0 END, 2))) AS puntaje_riesgo
      FROM f
)
SELECT representante_codigo,
       nombre,
       hermanos,
       beca_promedio,
       puntaje_riesgo,
       CASE WHEN puntaje_riesgo >= 60 THEN 'alto'
            WHEN puntaje_riesgo >= 30 THEN 'medio'
            ELSE 'bajo' END AS nivel,
       jsonb_build_object(
           'pagos', jsonb_build_object(
               'puntaje', ROUND(f_pagos, 1), 'cuotas_vencidas', cuotas_vencidas,
               'monto_vencido', monto_vencido, 'meses_vencidos', meses_vencidos,
               'pagos_tardios', pagos_tardios, 'dias_promedio_atraso', dias_promedio_atraso),
           'asistencia', jsonb_build_object(
               'puntaje', ROUND(f_asistencia, 1), 'pct_faltas_max', pct_faltas_max,
               'tendencia_faltas_max', tendencia_faltas_max, 'pct_atrasos_max', pct_atrasos_max),
           'academico', jsonb_build_object(
               'puntaje', ROUND(f_academico, 1), 'promedio_min', promedio_min,
               'materias_bajo_7', materias_bajo_7, 'caida_max', caida_max),
           'hermanos', hermanos,
           'beca_promedio', beca_promedio
       ) AS factores
  FROM s;

-- =============================================
-- 14. VISTAS · OPERACIÓN
-- =============================================

-- Promesas vencidas sin revisar: n8n las marca cumplidas/incumplidas cada noche
-- y escala cuando la familia acumula 2 incumplidas.
CREATE VIEW v_promesas_por_revisar AS
SELECT pr.id                AS promesa_id,
       pr.conversacion_id,
       cc.caso_id,
       cp.representante_codigo,
       pr.pension_id,
       pe.estudiante_codigo,
       pe.mes,
       pe.valor             AS valor_pension,
       pr.monto             AS monto_prometido,
       pr.fecha_compromiso,
       pe.estado            AS estado_pension,
       pe.fecha_pago,
       r.monto_abonado,
       r.resultado_sugerido,
       ant.incumplidas_previas,
       (ant.incumplidas_previas + CASE WHEN r.resultado_sugerido = 'incumplida' THEN 1 ELSE 0 END) >= 2
                            AS escalar_a_humano
  FROM promesa_pago pr
  JOIN conversacion_cobranza cc ON cc.id = pr.conversacion_id
  JOIN caso_permanencia cp      ON cp.id = cc.caso_id
  JOIN pension pe               ON pe.id = pr.pension_id
  CROSS JOIN LATERAL (
        SELECT CASE WHEN pe.estado = 'pagado' AND pe.fecha_pago <= pr.fecha_compromiso
                    THEN pe.valor ELSE 0 END AS monto_abonado,
               CASE WHEN pe.estado = 'pagado' AND pe.fecha_pago <= pr.fecha_compromiso
                    THEN 'cumplida' ELSE 'incumplida' END AS resultado_sugerido
  ) r
  CROSS JOIN LATERAL (
        SELECT COUNT(*) AS incumplidas_previas
          FROM promesa_pago p2
          JOIN conversacion_cobranza c2 ON c2.id = p2.conversacion_id
          JOIN caso_permanencia k2      ON k2.id = c2.caso_id
         WHERE k2.representante_codigo = cp.representante_codigo
           AND p2.estado = 'incumplida'
  ) ant
 WHERE pr.estado = 'pendiente'
   AND pr.fecha_compromiso < CURRENT_DATE;

-- =============================================
-- 15. VISTAS · DASHBOARD
-- =============================================

-- Caso abierto más reciente por familia, con su conversación y promesas
CREATE VIEW v_dashboard_casos AS
SELECT DISTINCT ON (c.representante_codigo)
       c.id                AS caso_id,
       c.representante_codigo,
       r.nombre            AS familia,
       r.telefono,
       h.hijos,
       h.num_hijos,
       c.fecha_calculo,
       c.puntaje_riesgo,
       c.nivel,
       c.factores,
       c.estado,
       conv.estado         AS estado_conversacion,
       COALESCE(conv.escalado_humano, FALSE) AS escalado,
       COALESCE(pr.pendientes, 0)  AS promesas_pendientes,
       COALESCE(pr.cumplidas, 0)   AS promesas_cumplidas,
       COALESCE(pr.incumplidas, 0) AS promesas_incumplidas
  FROM caso_permanencia c
  JOIN representante r ON r.codigo = c.representante_codigo
  LEFT JOIN LATERAL (
        SELECT string_agg(e.codigo || ' · ' || e.curso || ' ' || COALESCE(e.paralelo, ''), ', '
                          ORDER BY e.codigo) AS hijos,
               COUNT(*) AS num_hijos
          FROM estudiante e
         WHERE e.representante_codigo = c.representante_codigo
  ) h ON TRUE
  LEFT JOIN LATERAL (
        SELECT cc.estado, cc.escalado_humano
          FROM conversacion_cobranza cc
         WHERE cc.caso_id = c.id
         ORDER BY cc.inicio DESC
         LIMIT 1
  ) conv ON TRUE
  LEFT JOIN LATERAL (
        SELECT COUNT(*) FILTER (WHERE p.estado = 'pendiente')  AS pendientes,
               COUNT(*) FILTER (WHERE p.estado = 'cumplida')   AS cumplidas,
               COUNT(*) FILTER (WHERE p.estado = 'incumplida') AS incumplidas
          FROM promesa_pago p
          JOIN conversacion_cobranza cc ON cc.id = p.conversacion_id
         WHERE cc.caso_id = c.id
  ) pr ON TRUE
 WHERE c.estado IN ('abierto', 'en_gestion')
 ORDER BY c.representante_codigo, c.fecha_calculo DESC, c.id DESC;

-- KPI del dashboard (una fila)
CREATE VIEW v_dashboard_kpis AS
WITH e AS (
    SELECT COUNT(*) AS total,
           COUNT(*) FILTER (WHERE estado = 'activo') AS activos
      FROM estudiante
)
SELECT e.total                                                    AS estudiantes_total,
       e.activos                                                  AS estudiantes_activos,
       ROUND(100.0 * e.activos / NULLIF(e.total, 0), 1)           AS tasa_permanencia,
       (SELECT COUNT(*) FROM caso_permanencia
         WHERE estado IN ('abierto', 'en_gestion'))               AS casos_abiertos,
       (SELECT COUNT(*) FROM caso_permanencia
         WHERE resultado = 'retenido')                            AS casos_retenidos,
       (SELECT COALESCE(SUM(monto), 0) FROM promesa_pago
         WHERE estado = 'cumplida')                               AS monto_recuperado
  FROM e;

-- =============================================
-- 16. SEGURIDAD (Supabase)
--   * La API pública (anon / authenticated) no ve nada.
--   * RLS activo en todas las tablas.
--   * n8n entra con el rol n8n_app (permisos mínimos).
-- =============================================
DO $$
BEGIN
    IF NOT EXISTS (SELECT 1 FROM pg_roles WHERE rolname = 'n8n_app') THEN
        CREATE ROLE n8n_app NOLOGIN;   -- actívalo con: ALTER ROLE n8n_app LOGIN PASSWORD '<clave>';
    END IF;
END
$$;

REVOKE ALL ON representante, estudiante, pension, asistencia, nota, caso_permanencia,
              conversacion_cobranza, promesa_pago, propuesta_beca, notificacion, auditoria,
              v_pagos_familia, v_tendencia_asistencia, v_tendencia_notas, v_riesgo_permanencia,
              v_promesas_por_revisar, v_dashboard_casos, v_dashboard_kpis
    FROM anon, authenticated;

GRANT SELECT ON representante, estudiante, pension, asistencia, nota, caso_permanencia,
                conversacion_cobranza, promesa_pago, propuesta_beca, notificacion, auditoria,
                v_pagos_familia, v_tendencia_asistencia, v_tendencia_notas, v_riesgo_permanencia,
                v_promesas_por_revisar, v_dashboard_casos, v_dashboard_kpis
    TO n8n_app;
GRANT INSERT, UPDATE ON caso_permanencia, conversacion_cobranza, promesa_pago,
                        propuesta_beca, notificacion TO n8n_app;
GRANT INSERT ON auditoria TO n8n_app;
GRANT UPDATE (estado, fecha_pago) ON pension TO n8n_app;
GRANT UPDATE (beca_porcentaje, estado, fecha_retiro, motivo_retiro) ON estudiante TO n8n_app;
GRANT USAGE ON ALL SEQUENCES IN SCHEMA public TO n8n_app;

ALTER TABLE representante         ENABLE ROW LEVEL SECURITY;
ALTER TABLE estudiante            ENABLE ROW LEVEL SECURITY;
ALTER TABLE pension               ENABLE ROW LEVEL SECURITY;
ALTER TABLE asistencia            ENABLE ROW LEVEL SECURITY;
ALTER TABLE nota                  ENABLE ROW LEVEL SECURITY;
ALTER TABLE caso_permanencia      ENABLE ROW LEVEL SECURITY;
ALTER TABLE conversacion_cobranza ENABLE ROW LEVEL SECURITY;
ALTER TABLE promesa_pago          ENABLE ROW LEVEL SECURITY;
ALTER TABLE propuesta_beca        ENABLE ROW LEVEL SECURITY;
ALTER TABLE notificacion          ENABLE ROW LEVEL SECURITY;
ALTER TABLE auditoria             ENABLE ROW LEVEL SECURITY;

CREATE POLICY n8n_lectura ON representante         FOR SELECT TO n8n_app USING (true);
CREATE POLICY n8n_lectura ON estudiante            FOR SELECT TO n8n_app USING (true);
CREATE POLICY n8n_lectura ON pension               FOR SELECT TO n8n_app USING (true);
CREATE POLICY n8n_lectura ON asistencia            FOR SELECT TO n8n_app USING (true);
CREATE POLICY n8n_lectura ON nota                  FOR SELECT TO n8n_app USING (true);
CREATE POLICY n8n_lectura ON caso_permanencia      FOR SELECT TO n8n_app USING (true);
CREATE POLICY n8n_lectura ON conversacion_cobranza FOR SELECT TO n8n_app USING (true);
CREATE POLICY n8n_lectura ON promesa_pago          FOR SELECT TO n8n_app USING (true);
CREATE POLICY n8n_lectura ON propuesta_beca        FOR SELECT TO n8n_app USING (true);
CREATE POLICY n8n_lectura ON notificacion          FOR SELECT TO n8n_app USING (true);
CREATE POLICY n8n_lectura ON auditoria             FOR SELECT TO n8n_app USING (true);

CREATE POLICY n8n_escritura ON caso_permanencia      FOR ALL TO n8n_app USING (true) WITH CHECK (true);
CREATE POLICY n8n_escritura ON conversacion_cobranza FOR ALL TO n8n_app USING (true) WITH CHECK (true);
CREATE POLICY n8n_escritura ON promesa_pago          FOR ALL TO n8n_app USING (true) WITH CHECK (true);
CREATE POLICY n8n_escritura ON propuesta_beca        FOR ALL TO n8n_app USING (true) WITH CHECK (true);
CREATE POLICY n8n_escritura ON notificacion          FOR ALL TO n8n_app USING (true) WITH CHECK (true);
CREATE POLICY n8n_registra   ON auditoria            FOR INSERT TO n8n_app WITH CHECK (true);
CREATE POLICY n8n_actualiza  ON pension              FOR UPDATE TO n8n_app USING (true) WITH CHECK (true);
CREATE POLICY n8n_actualiza  ON estudiante           FOR UPDATE TO n8n_app USING (true) WITH CHECK (true);

ALTER VIEW v_pagos_familia        SET (security_invoker = true);
ALTER VIEW v_tendencia_asistencia SET (security_invoker = true);
ALTER VIEW v_tendencia_notas      SET (security_invoker = true);
ALTER VIEW v_riesgo_permanencia   SET (security_invoker = true);
ALTER VIEW v_promesas_por_revisar SET (security_invoker = true);
ALTER VIEW v_dashboard_casos      SET (security_invoker = true);
ALTER VIEW v_dashboard_kpis       SET (security_invoker = true);

-- =============================================
-- FIN DEL SCRIPT
-- =============================================

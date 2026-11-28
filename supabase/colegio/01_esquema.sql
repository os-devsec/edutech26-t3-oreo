-- =====================================================================
-- Esquema PostgreSQL · Colegio ficticio · Hackathon EduTech 2026
-- Todos los datos son sintéticos. Compatible con PostgreSQL 14+.
-- Uso: psql -d colegio -v ON_ERROR_STOP=1 -f 01_esquema.sql
-- =====================================================================

BEGIN;

-- ---------------------------------------------------------------------
-- 1. REPRESENTANTE
-- ---------------------------------------------------------------------
CREATE TABLE representante (
    codigo        VARCHAR(12)  PRIMARY KEY CHECK (codigo ~ '^REP-[0-9]{3,}$'),
    nombre        VARCHAR(120) NOT NULL,
    telefono      VARCHAR(20)  NOT NULL,
    cedula        VARCHAR(20)  NOT NULL UNIQUE,   -- dato personal (LOPDP): cifrar en reposo
    nacionalidad  VARCHAR(60)  NOT NULL,
    direccion     VARCHAR(200) NOT NULL,
    correo        VARCHAR(120) NOT NULL UNIQUE CHECK (correo ~* '^[^@\s]+@[^@\s]+\.[^@\s]+$'),
    creado_en     TIMESTAMPTZ  NOT NULL DEFAULT now()
);

-- ---------------------------------------------------------------------
-- 2. ESTUDIANTE
-- ---------------------------------------------------------------------
CREATE TABLE estudiante (
    codigo               VARCHAR(12)  PRIMARY KEY CHECK (codigo ~ '^EST-[0-9]{3,}$'),
    nombre               VARCHAR(120) NOT NULL,
    curso                VARCHAR(10)  NOT NULL
                         CHECK (curso IN ('8vo EGB','9no EGB','10mo EGB','1ro BGU','2do BGU','3ro BGU')),
    paralelo             CHAR(1)      NOT NULL CHECK (paralelo IN ('A','B')),
    anio_nacimiento      SMALLINT     NOT NULL CHECK (anio_nacimiento BETWEEN 1990 AND 2020),
    genero               CHAR(1)      NOT NULL CHECK (genero IN ('F','M','X')),
    necesidad_educativa  VARCHAR(25)  NOT NULL DEFAULT 'ninguna'
                         CHECK (necesidad_educativa IN
                                ('ninguna','TDAH','dislexia','discalculia','TEA','discapacidad visual')),
    representante_codigo VARCHAR(12)  NOT NULL REFERENCES representante(codigo),
    fecha_ingreso        DATE         NOT NULL
);
CREATE INDEX ix_estudiante_representante ON estudiante(representante_codigo);

-- ---------------------------------------------------------------------
-- 3. MATRICULA (contrato por estudiante y año lectivo)
--    La beca vive aquí porque puede cambiar cada año.
-- ---------------------------------------------------------------------
CREATE TABLE matricula (
    id                    BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    estudiante_codigo     VARCHAR(12)   NOT NULL REFERENCES estudiante(codigo),
    representante_codigo  VARCHAR(12)   NOT NULL REFERENCES representante(codigo),  -- quien firma
    anio_lectivo          VARCHAR(9)    NOT NULL CHECK (anio_lectivo ~ '^[0-9]{4}-[0-9]{4}$'),
    curso                 VARCHAR(10)   NOT NULL
                          CHECK (curso IN ('8vo EGB','9no EGB','10mo EGB','1ro BGU','2do BGU','3ro BGU')),
    paralelo              CHAR(1)       NOT NULL CHECK (paralelo IN ('A','B')),
    valor_matricula       NUMERIC(10,2) NOT NULL CHECK (valor_matricula >= 0),
    beca_porcentaje       SMALLINT      NOT NULL DEFAULT 0 CHECK (beca_porcentaje IN (0,10,25,50)),
    valor_pension_mensual NUMERIC(10,2) NOT NULL CHECK (valor_pension_mensual > 0),  -- 185 menos beca
    estado_contrato       VARCHAR(20)   NOT NULL DEFAULT 'borrador'
                          CHECK (estado_contrato IN
                                 ('borrador','pendiente_firma','vigente','suspendido','finalizado','rescindido')),
    fecha_matricula       DATE          NOT NULL DEFAULT CURRENT_DATE,
    fecha_firma           TIMESTAMPTZ,
    contrato_hash         CHAR(64),                    -- SHA-256 del PDF firmado
    UNIQUE (estudiante_codigo, anio_lectivo),
    CONSTRAINT ck_contrato_firmado
        CHECK (estado_contrato NOT IN ('vigente','finalizado') OR fecha_firma IS NOT NULL)
);
CREATE INDEX ix_matricula_representante ON matricula(representante_codigo);

-- ---------------------------------------------------------------------
-- 4. PENSION (cargo mensual de una matrícula)
-- ---------------------------------------------------------------------
CREATE TABLE pension (
    id                 BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    matricula_id       BIGINT        NOT NULL REFERENCES matricula(id),
    mes                CHAR(7)       NOT NULL CHECK (mes ~ '^[0-9]{4}-(0[1-9]|1[0-2])$'),  -- AAAA-MM
    valor              NUMERIC(10,2) NOT NULL CHECK (valor > 0),
    fecha_vencimiento  DATE          NOT NULL,       -- día 10; después es pago tardío
    estado             VARCHAR(12)   NOT NULL DEFAULT 'por_vencer'
                       CHECK (estado IN ('por_vencer','pagado','vencido')),
    UNIQUE (matricula_id, mes)
);
CREATE INDEX ix_pension_estado_venc ON pension(estado, fecha_vencimiento);

-- ---------------------------------------------------------------------
-- 5. METODO_PAGO (tarjeta tokenizada)
--    NUNCA se guarda el número completo ni el CVV. Solo token + últimos 4.
--    La tokenización la hace la API de la pasarela, no la base de datos ni n8n.
-- ---------------------------------------------------------------------
CREATE TABLE metodo_pago (
    id                    BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    representante_codigo  VARCHAR(12)  NOT NULL REFERENCES representante(codigo),
    token_pasarela        VARCHAR(80)  NOT NULL UNIQUE,     -- ej. tok_sim_8f3a...
    marca                 VARCHAR(20)  NOT NULL CHECK (marca IN ('visa','mastercard','diners','amex','discover')),
    ultimos4              CHAR(4)      NOT NULL CHECK (ultimos4 ~ '^[0-9]{4}$'),
    mes_expiracion        SMALLINT     NOT NULL CHECK (mes_expiracion BETWEEN 1 AND 12),
    anio_expiracion       SMALLINT     NOT NULL CHECK (anio_expiracion BETWEEN 2020 AND 2100),
    nombre_titular        VARCHAR(120) NOT NULL,
    estado                VARCHAR(10)  NOT NULL DEFAULT 'activa' CHECK (estado IN ('activa','vencida','revocada')),
    es_predeterminada     BOOLEAN      NOT NULL DEFAULT FALSE,
    consentimiento_fecha  TIMESTAMPTZ  NOT NULL,            -- autorización de débito automático
    creado_en             TIMESTAMPTZ  NOT NULL DEFAULT now()
);
CREATE INDEX ix_metodo_pago_representante ON metodo_pago(representante_codigo);
-- Máximo una tarjeta predeterminada activa por representante
CREATE UNIQUE INDEX uq_metodo_predeterminado
    ON metodo_pago(representante_codigo) WHERE es_predeterminada AND estado = 'activa';

-- ---------------------------------------------------------------------
-- 6. COBRO_AUTOMATICO (la tabla que consulta el cron mensual de n8n)
-- ---------------------------------------------------------------------
CREATE TABLE cobro_automatico (
    id              BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    matricula_id    BIGINT   NOT NULL UNIQUE REFERENCES matricula(id),
    metodo_pago_id  BIGINT   NOT NULL REFERENCES metodo_pago(id),
    dia_cobro       SMALLINT NOT NULL DEFAULT 1 CHECK (dia_cobro BETWEEN 1 AND 28),
    activo          BOOLEAN  NOT NULL DEFAULT TRUE,
    max_reintentos  SMALLINT NOT NULL DEFAULT 3 CHECK (max_reintentos BETWEEN 1 AND 10),
    proximo_cobro   DATE     NOT NULL
);

-- ---------------------------------------------------------------------
-- 7. PAGO (cada intento de cobro; una pensión puede tener varios)
-- ---------------------------------------------------------------------
CREATE TABLE pago (
    id_pago              BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    pension_id           BIGINT        NOT NULL REFERENCES pension(id),
    metodo_pago_id       BIGINT        REFERENCES metodo_pago(id),   -- NULL en efectivo/transferencia
    monto                NUMERIC(10,2) NOT NULL CHECK (monto > 0),
    fecha_pago           TIMESTAMPTZ   NOT NULL DEFAULT now(),
    estado               VARCHAR(12)   NOT NULL DEFAULT 'pendiente'
                         CHECK (estado IN ('pendiente','exitoso','fallido','reembolsado')),
    canal                VARCHAR(20)   NOT NULL
                         CHECK (canal IN ('tarjeta_automatico','tarjeta_manual','transferencia','efectivo')),
    referencia_pasarela  VARCHAR(80),                 -- id de la transacción en la API
    codigo_respuesta     VARCHAR(40),                 -- motivo del rechazo si falla
    nro_intento          SMALLINT      NOT NULL DEFAULT 1 CHECK (nro_intento >= 1),
    idempotency_key      VARCHAR(120)  NOT NULL UNIQUE,   -- evita cobros dobles ante reintentos de n8n
    CONSTRAINT ck_tarjeta_requiere_metodo
        CHECK (canal NOT IN ('tarjeta_automatico','tarjeta_manual') OR metodo_pago_id IS NOT NULL)
);
CREATE INDEX ix_pago_pension ON pago(pension_id);

-- ---------------------------------------------------------------------
-- 8. DOCENTE, HORARIO, ASISTENCIA, NOTA (datasets del colegio)
-- ---------------------------------------------------------------------
CREATE TABLE docente (
    codigo             VARCHAR(10)  PRIMARY KEY CHECK (codigo ~ '^DOC-[0-9]{2,}$'),
    nombre             VARCHAR(120) NOT NULL,
    materia_principal  VARCHAR(40)  NOT NULL
);

CREATE TABLE horario (
    id               BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    curso            VARCHAR(10) NOT NULL
                     CHECK (curso IN ('8vo EGB','9no EGB','10mo EGB','1ro BGU','2do BGU','3ro BGU')),
    paralelo         CHAR(1)     NOT NULL CHECK (paralelo IN ('A','B')),
    dia              VARCHAR(10) NOT NULL CHECK (dia IN ('lunes','martes','miercoles','jueves','viernes')),
    hora_inicio      TIME        NOT NULL,
    hora_fin         TIME        NOT NULL,
    materia          VARCHAR(40) NOT NULL,
    docente_codigo   VARCHAR(10) NOT NULL REFERENCES docente(codigo),
    CHECK (hora_fin > hora_inicio),
    UNIQUE (curso, paralelo, dia, hora_inicio),           -- un paralelo no tiene dos clases a la vez
    UNIQUE (docente_codigo, dia, hora_inicio)             -- un docente no está en dos aulas a la vez
);

CREATE TABLE asistencia (
    estudiante_codigo  VARCHAR(12) NOT NULL REFERENCES estudiante(codigo),
    fecha              DATE        NOT NULL,
    estado             VARCHAR(20) NOT NULL
                       CHECK (estado IN ('presente','atraso','falta_justificada','falta_injustificada')),
    PRIMARY KEY (estudiante_codigo, fecha)
);

CREATE TABLE nota (
    estudiante_codigo  VARCHAR(12)   NOT NULL REFERENCES estudiante(codigo),
    anio_lectivo       VARCHAR(9)    NOT NULL,
    quimestre          SMALLINT      NOT NULL CHECK (quimestre BETWEEN 1 AND 2),
    parcial            SMALLINT      NOT NULL CHECK (parcial BETWEEN 1 AND 3),
    materia            VARCHAR(40)   NOT NULL,
    nota               NUMERIC(4,2)  NOT NULL CHECK (nota BETWEEN 0 AND 10),   -- 7 aprueba
    PRIMARY KEY (estudiante_codigo, anio_lectivo, quimestre, parcial, materia)
);

-- ---------------------------------------------------------------------
-- 9. TRIGGER: un pago exitoso marca la pensión como pagada
--    (y un reembolso la devuelve a vencida o por vencer)
-- ---------------------------------------------------------------------
CREATE OR REPLACE FUNCTION fn_pago_sincroniza_pension() RETURNS trigger AS $$
BEGIN
    IF NEW.estado = 'exitoso' THEN
        UPDATE pension SET estado = 'pagado' WHERE id = NEW.pension_id;
    ELSIF NEW.estado = 'reembolsado' THEN
        IF TG_OP = 'UPDATE' THEN
            IF OLD.estado = 'exitoso' THEN
                UPDATE pension
                   SET estado = CASE WHEN fecha_vencimiento < CURRENT_DATE THEN 'vencido' ELSE 'por_vencer' END
                 WHERE id = NEW.pension_id;
            END IF;
        END IF;
    END IF;
    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

CREATE TRIGGER trg_pago_sincroniza_pension
    AFTER INSERT OR UPDATE OF estado ON pago
    FOR EACH ROW EXECUTE FUNCTION fn_pago_sincroniza_pension();

-- ---------------------------------------------------------------------
-- 10. FUNCIONES PARA N8N
-- ---------------------------------------------------------------------

-- Llamar una vez al día: pasa a 'vencido' lo que superó el día 10. Devuelve cuántas cuotas cambió.
CREATE OR REPLACE FUNCTION marcar_pensiones_vencidas(p_fecha DATE DEFAULT CURRENT_DATE)
RETURNS INTEGER AS $$
DECLARE
    n INTEGER;
BEGIN
    UPDATE pension SET estado = 'vencido'
     WHERE estado = 'por_vencer' AND fecha_vencimiento < p_fecha;
    GET DIAGNOSTICS n = ROW_COUNT;
    RETURN n;
END;
$$ LANGUAGE plpgsql;

-- Cobros que el cron debe enviar a la API hoy. El parámetro permite simular otra fecha en la demo:
--   SELECT * FROM cobros_pendientes('2026-02-01');
CREATE OR REPLACE FUNCTION cobros_pendientes(p_fecha DATE DEFAULT CURRENT_DATE)
RETURNS TABLE (
    pension_id           BIGINT,
    matricula_id         BIGINT,
    representante_codigo VARCHAR,
    metodo_pago_id       BIGINT,
    token_pasarela       VARCHAR,
    monto                NUMERIC,
    nro_intento          INTEGER,
    idempotency_key      TEXT
) AS $$
    SELECT p.id, m.id, m.representante_codigo, mp.id, mp.token_pasarela, p.valor,
           i.siguiente::INTEGER,
           format('pension-%s-intento-%s', p.id, i.siguiente)
      FROM cobro_automatico ca
      JOIN matricula   m  ON m.id = ca.matricula_id
      JOIN pension     p  ON p.matricula_id = m.id
      JOIN metodo_pago mp ON mp.id = ca.metodo_pago_id
      CROSS JOIN LATERAL (
            SELECT COALESCE(MAX(pg.nro_intento), 0) + 1 AS siguiente
              FROM pago pg WHERE pg.pension_id = p.id
      ) i
     WHERE ca.activo
       AND ca.proximo_cobro <= p_fecha
       AND m.estado_contrato = 'vigente'
       AND mp.estado = 'activa'
       AND (make_date(mp.anio_expiracion, mp.mes_expiracion, 1) + INTERVAL '1 month') > p_fecha  -- tarjeta no vencida
       AND p.estado <> 'pagado'
       AND p.mes = to_char(p_fecha, 'YYYY-MM')
       AND i.siguiente <= ca.max_reintentos;
$$ LANGUAGE sql STABLE;

-- ---------------------------------------------------------------------
-- 11. VISTAS DE ANÁLISIS
-- ---------------------------------------------------------------------

-- Mora agrupada por familia (para el flujo de cobranza con IA)
CREATE VIEW v_mora_por_familia AS
SELECT m.representante_codigo,
       COUNT(*)                  AS cuotas_vencidas,
       COUNT(DISTINCT p.mes)     AS meses_vencidos,
       SUM(p.valor)              AS monto_vencido,
       MIN(p.fecha_vencimiento)  AS vencida_desde
  FROM pension p
  JOIN matricula m ON m.id = p.matricula_id
 WHERE p.estado = 'vencido'
 GROUP BY m.representante_codigo;

-- Alerta temprana: 10% o más de faltas y promedio menor a 7,5 (sin tendencia)
CREATE VIEW v_alerta_temprana AS
WITH asis AS (
    SELECT estudiante_codigo,
           COUNT(*) AS dias,
           COUNT(*) FILTER (WHERE estado LIKE 'falta%') AS faltas
      FROM asistencia GROUP BY estudiante_codigo
), prom AS (
    SELECT estudiante_codigo, ROUND(AVG(nota), 2) AS promedio
      FROM nota GROUP BY estudiante_codigo
)
SELECT e.codigo, e.curso, e.paralelo, e.representante_codigo,
       a.faltas, ROUND(100.0 * a.faltas / a.dias, 1) AS pct_faltas, p.promedio
  FROM estudiante e
  JOIN asis a ON a.estudiante_codigo = e.codigo
  JOIN prom p ON p.estudiante_codigo = e.codigo
 WHERE a.faltas::NUMERIC / a.dias >= 0.10 AND p.promedio < 7.5;

-- ---------------------------------------------------------------------
-- 12. ROL PARA N8N (mínimo privilegio)
--     No puede leer cédula ni dirección.
--     [Supabase] Se crea SIN login para no dejar una clave conocida expuesta.
--     Para activarlo, ejecuta tú (con tu propia clave):
--       ALTER ROLE n8n_app LOGIN PASSWORD '<clave-segura>';
-- ---------------------------------------------------------------------
DO $$
BEGIN
    IF NOT EXISTS (SELECT 1 FROM pg_roles WHERE rolname = 'n8n_app') THEN
        CREATE ROLE n8n_app NOLOGIN;
    END IF;
END
$$;

GRANT SELECT ON estudiante, matricula, pension, metodo_pago, cobro_automatico, pago,
                docente, horario, asistencia, nota,
                v_mora_por_familia, v_alerta_temprana TO n8n_app;
GRANT SELECT (codigo, nombre, telefono, nacionalidad, correo) ON representante TO n8n_app;
GRANT INSERT ON pago TO n8n_app;
GRANT UPDATE (estado) ON pension TO n8n_app;
GRANT UPDATE (proximo_cobro, activo) ON cobro_automatico TO n8n_app;
GRANT USAGE ON ALL SEQUENCES IN SCHEMA public TO n8n_app;
GRANT EXECUTE ON FUNCTION marcar_pensiones_vencidas(DATE), cobros_pendientes(DATE) TO n8n_app;

-- ---------------------------------------------------------------------
-- 13. [Supabase] Endurecimiento
--     Supabase publica el esquema public por su API REST con la anon key
--     (que viaja en el navegador). Sin esto, cualquiera podría leer
--     cédulas, tokens de tarjeta o ejecutar cobros_pendientes().
-- ---------------------------------------------------------------------

-- a) Quitar acceso a la API pública (anon / authenticated).
REVOKE ALL ON representante, estudiante, matricula, pension, metodo_pago, cobro_automatico, pago,
              docente, horario, asistencia, nota, v_mora_por_familia, v_alerta_temprana
    FROM anon, authenticated;
REVOKE EXECUTE ON FUNCTION marcar_pensiones_vencidas(DATE), cobros_pendientes(DATE),
                           fn_pago_sincroniza_pension()
    FROM PUBLIC, anon, authenticated;

-- b) RLS activado en todas las tablas (sin políticas para anon/authenticated = sin acceso).
ALTER TABLE representante    ENABLE ROW LEVEL SECURITY;
ALTER TABLE estudiante       ENABLE ROW LEVEL SECURITY;
ALTER TABLE matricula        ENABLE ROW LEVEL SECURITY;
ALTER TABLE pension          ENABLE ROW LEVEL SECURITY;
ALTER TABLE metodo_pago      ENABLE ROW LEVEL SECURITY;
ALTER TABLE cobro_automatico ENABLE ROW LEVEL SECURITY;
ALTER TABLE pago             ENABLE ROW LEVEL SECURITY;
ALTER TABLE docente          ENABLE ROW LEVEL SECURITY;
ALTER TABLE horario          ENABLE ROW LEVEL SECURITY;
ALTER TABLE asistencia       ENABLE ROW LEVEL SECURITY;
ALTER TABLE nota             ENABLE ROW LEVEL SECURITY;

-- c) Políticas para n8n_app, alineadas con sus GRANT de la sección 12.
CREATE POLICY n8n_lectura ON representante    FOR SELECT TO n8n_app USING (true);
CREATE POLICY n8n_lectura ON estudiante       FOR SELECT TO n8n_app USING (true);
CREATE POLICY n8n_lectura ON matricula        FOR SELECT TO n8n_app USING (true);
CREATE POLICY n8n_lectura ON pension          FOR SELECT TO n8n_app USING (true);
CREATE POLICY n8n_lectura ON metodo_pago      FOR SELECT TO n8n_app USING (true);
CREATE POLICY n8n_lectura ON cobro_automatico FOR SELECT TO n8n_app USING (true);
CREATE POLICY n8n_lectura ON pago             FOR SELECT TO n8n_app USING (true);
CREATE POLICY n8n_lectura ON docente          FOR SELECT TO n8n_app USING (true);
CREATE POLICY n8n_lectura ON horario          FOR SELECT TO n8n_app USING (true);
CREATE POLICY n8n_lectura ON asistencia       FOR SELECT TO n8n_app USING (true);
CREATE POLICY n8n_lectura ON nota             FOR SELECT TO n8n_app USING (true);
CREATE POLICY n8n_registra_pago     ON pago             FOR INSERT TO n8n_app WITH CHECK (true);
CREATE POLICY n8n_actualiza_pension ON pension          FOR UPDATE TO n8n_app USING (true) WITH CHECK (true);
CREATE POLICY n8n_actualiza_cobro   ON cobro_automatico FOR UPDATE TO n8n_app USING (true) WITH CHECK (true);

-- d) Las vistas respetan los permisos y RLS de quien consulta.
ALTER VIEW v_mora_por_familia SET (security_invoker = true);
ALTER VIEW v_alerta_temprana  SET (security_invoker = true);

-- e) search_path fijo en funciones (recomendación del Security Advisor).
ALTER FUNCTION fn_pago_sincroniza_pension()      SET search_path = public;
ALTER FUNCTION marcar_pensiones_vencidas(DATE)   SET search_path = public;
ALTER FUNCTION cobros_pendientes(DATE)           SET search_path = public;

COMMIT;

-- 001_cobranza.sql
-- Cambios necesarios para el módulo de cobranza y promesas de pago.
-- La migración es idempotente: se puede ejecutar varias veces sin duplicar objetos.

-- Nombre del estudiante (el CSV trae nombre_ficticio, la tabla no lo tenía).
ALTER TABLE estudiante ADD COLUMN IF NOT EXISTS nombre varchar;

-- La conversación de cobranza debe saber sobre qué pensión se ofertó.
ALTER TABLE conversacion_cobranza ADD COLUMN IF NOT EXISTS pension_id bigint;

DO $$
BEGIN
    IF NOT EXISTS (
        SELECT 1 FROM pg_constraint WHERE conname = 'fk_conversacion_pension'
    ) THEN
        ALTER TABLE conversacion_cobranza
            ADD CONSTRAINT fk_conversacion_pension
            FOREIGN KEY (pension_id) REFERENCES pension(id);
    END IF;
END $$;

-- Los recordatorios pueden no nacer de un caso de permanencia.
ALTER TABLE notificacion ALTER COLUMN caso_id DROP NOT NULL;
ALTER TABLE notificacion ADD COLUMN IF NOT EXISTS pension_id bigint;

DO $$
BEGIN
    IF NOT EXISTS (
        SELECT 1 FROM pg_constraint WHERE conname = 'fk_notificacion_pension'
    ) THEN
        ALTER TABLE notificacion
            ADD CONSTRAINT fk_notificacion_pension
            FOREIGN KEY (pension_id) REFERENCES pension(id);
    END IF;
END $$;

-- Abonos parciales sobre una promesa.
ALTER TABLE promesa_pago
    ADD COLUMN IF NOT EXISTS monto_abonado numeric(10,2) NOT NULL DEFAULT 0;
ALTER TABLE promesa_pago ADD COLUMN IF NOT EXISTS fecha_abono date;
ALTER TABLE promesa_pago
    ADD COLUMN IF NOT EXISTS actualizado_en timestamptz NOT NULL DEFAULT now();

DO $$
BEGIN
    IF NOT EXISTS (
        SELECT 1 FROM pg_constraint WHERE conname = 'chk_promesa_abono'
    ) THEN
        ALTER TABLE promesa_pago
            ADD CONSTRAINT chk_promesa_abono
            CHECK (monto_abonado >= 0 AND monto_abonado <= monto);
    END IF;
END $$;

CREATE INDEX IF NOT EXISTS idx_promesa_pago_estado_fecha
    ON promesa_pago (estado, fecha_compromiso);
CREATE INDEX IF NOT EXISTS idx_conversacion_cobranza_caso
    ON conversacion_cobranza (caso_id);
CREATE INDEX IF NOT EXISTS idx_conversacion_cobranza_pension
    ON conversacion_cobranza (pension_id);
CREATE INDEX IF NOT EXISTS idx_notificacion_pension
    ON notificacion (pension_id);

-- Vista de lectura para el front: una fila por promesa con su representante,
-- estudiante, pensión, caso y conversación.
CREATE OR REPLACE VIEW v_promesas_detalle AS
SELECT
    p.id AS promesa_id,
    p.conversacion_id,
    p.pension_id,
    p.monto,
    p.fecha_compromiso,
    p.estado,
    p.monto_abonado,
    p.fecha_abono,
    p.actualizado_en,
    cc.caso_id,
    cc.estado AS conversacion_estado,
    cc.escalado_humano,
    pe.mes AS pension_mes,
    pe.valor AS pension_valor,
    pe.estado AS pension_estado,
    pe.fecha_pago AS pension_fecha_pago,
    e.codigo AS estudiante_codigo,
    e.nombre AS estudiante_nombre,
    e.curso AS estudiante_curso,
    e.paralelo AS estudiante_paralelo,
    r.codigo AS representante_codigo,
    r.nombre AS representante_nombre,
    r.telefono AS representante_telefono,
    r.correo AS representante_correo,
    c.estado AS caso_estado,
    c.nivel AS caso_nivel,
    COALESCE(inc.incumplidas_caso, 0) AS incumplidas_caso
FROM promesa_pago p
JOIN conversacion_cobranza cc ON cc.id = p.conversacion_id
JOIN caso_permanencia c ON c.id = cc.caso_id
JOIN representante r ON r.codigo = c.representante_codigo
JOIN pension pe ON pe.id = p.pension_id
JOIN estudiante e ON e.codigo = pe.estudiante_codigo
LEFT JOIN LATERAL (
    SELECT COUNT(*) AS incumplidas_caso
    FROM promesa_pago p2
    JOIN conversacion_cobranza cc2 ON cc2.id = p2.conversacion_id
    WHERE cc2.caso_id = c.id
      AND p2.estado = 'incumplida'
) inc ON TRUE;

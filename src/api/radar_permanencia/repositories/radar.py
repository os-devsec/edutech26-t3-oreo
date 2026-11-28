"""Consultas del Radar sobre el esquema vigente de Supabase."""

import json
from datetime import date
from decimal import Decimal

from sqlalchemy import text
from sqlalchemy.orm import Session


_SCORE_QUERY = """
WITH fecha AS (SELECT CAST(:corte AS date) AS corte),
alumnos AS (
    SELECT e.codigo AS estudiante_codigo, e.representante_codigo, e.curso
      FROM estudiante e
     WHERE e.estado = 'activo'
), pensiones AS (
    SELECT p.estudiante_codigo,
           COUNT(DISTINCT p.mes) FILTER (
             WHERE p.estado <> 'pagado' AND p.fecha_vencimiento < f.corte
           )::int AS meses_mora,
           COUNT(*) FILTER (
             WHERE p.fecha_pago IS NOT NULL
               AND p.fecha_pago > p.fecha_vencimiento
               AND p.fecha_pago >= f.corte - INTERVAL '90 days'
           )::int AS pagos_tardios
      FROM pension p CROSS JOIN fecha f
     GROUP BY p.estudiante_codigo
), asistencia_periodos AS (
    SELECT a.estudiante_codigo,
      COUNT(*) FILTER (WHERE a.fecha >= f.corte - 30 AND a.fecha < f.corte
                       AND a.estado IN ('falta_justificada','falta_injustificada')) AS faltas_recientes,
      COUNT(*) FILTER (WHERE a.fecha >= f.corte - 30 AND a.fecha < f.corte) AS dias_recientes,
      COUNT(*) FILTER (WHERE a.fecha >= f.corte - 60 AND a.fecha < f.corte - 30
                       AND a.estado IN ('falta_justificada','falta_injustificada')) AS faltas_previas,
      COUNT(*) FILTER (WHERE a.fecha >= f.corte - 60 AND a.fecha < f.corte - 30) AS dias_previos
      FROM asistencia a CROSS JOIN fecha f
     GROUP BY a.estudiante_codigo
), promedios AS (
    SELECT estudiante_codigo, anio_lectivo, quimestre, parcial, AVG(nota)::numeric AS promedio
      FROM nota
     GROUP BY estudiante_codigo, anio_lectivo, quimestre, parcial
), notas_ordenadas AS (
    SELECT *, ROW_NUMBER() OVER (
      PARTITION BY estudiante_codigo
      ORDER BY anio_lectivo DESC, quimestre DESC, parcial DESC
    ) AS posicion
      FROM promedios
), tendencia_notas AS (
    SELECT actual.estudiante_codigo,
           GREATEST(0, anterior.promedio - actual.promedio)::numeric AS descenso
      FROM notas_ordenadas actual
      LEFT JOIN notas_ordenadas anterior
        ON anterior.estudiante_codigo = actual.estudiante_codigo AND anterior.posicion = 2
     WHERE actual.posicion = 1
), alumno_factores AS (
    SELECT a.representante_codigo, a.estudiante_codigo, a.curso,
      COALESCE(p.meses_mora, 0)::int AS meses_mora,
      COALESCE(p.pagos_tardios, 0)::int AS pagos_tardios,
      CASE WHEN COALESCE(ap.dias_recientes,0) = 0 OR COALESCE(ap.dias_previos,0) = 0 THEN 0
        ELSE ((100.0 * ap.faltas_recientes / ap.dias_recientes)
            - (100.0 * ap.faltas_previas / ap.dias_previos))::numeric END AS cambio_faltas,
      COALESCE(tn.descenso, 0)::numeric AS descenso,
      LEAST(50, COALESCE(p.meses_mora,0) * 10 + COALESCE(p.pagos_tardios,0) * 2)::numeric AS puntos_pensiones,
      CASE WHEN COALESCE(ap.dias_recientes,0) = 0 OR COALESCE(ap.dias_previos,0) = 0 THEN 0
        ELSE LEAST(30, GREATEST(0,
          ((100.0 * ap.faltas_recientes / ap.dias_recientes)
          - (100.0 * ap.faltas_previas / ap.dias_previos)) * 1.5))::numeric END AS puntos_asistencia,
      LEAST(20, COALESCE(tn.descenso,0) * 4)::numeric AS puntos_notas
      FROM alumnos a
      LEFT JOIN pensiones p USING (estudiante_codigo)
      LEFT JOIN asistencia_periodos ap USING (estudiante_codigo)
      LEFT JOIN tendencia_notas tn USING (estudiante_codigo)
), familias AS (
    -- El máximo por factor evita aumentar el puntaje solo por tener más hijos.
    SELECT representante_codigo,
      MAX(puntos_pensiones) AS puntos_pensiones,
      MAX(puntos_asistencia) AS puntos_asistencia,
      MAX(puntos_notas) AS puntos_notas,
      MAX(meses_mora) AS meses_mora,
      MAX(pagos_tardios) AS pagos_tardios,
      MAX(cambio_faltas) AS cambio_faltas,
      MAX(descenso) AS descenso,
      ARRAY_AGG(DISTINCT estudiante_codigo ORDER BY estudiante_codigo) AS estudiantes,
      ARRAY_AGG(DISTINCT curso ORDER BY curso) AS cursos
      FROM alumno_factores GROUP BY representante_codigo
)
SELECT representante_codigo,
       LEAST(100, puntos_pensiones + puntos_asistencia + puntos_notas)::numeric AS puntaje_riesgo,
       CASE WHEN puntos_pensiones + puntos_asistencia + puntos_notas >= 60 THEN 'alto'
            WHEN puntos_pensiones + puntos_asistencia + puntos_notas >= 30 THEN 'medio'
            ELSE 'bajo' END AS nivel,
       jsonb_build_object(
         'modelo','mvp-1',
         'puntaje_pensiones',puntos_pensiones,
         'puntaje_asistencia',puntos_asistencia,
         'puntaje_notas',puntos_notas,
         'meses_mora',meses_mora,
         'pagos_tardios_90_dias',pagos_tardios,
         'cambio_faltas_puntos_porcentuales',cambio_faltas,
         'descenso_promedio',descenso
       ) AS factores,
       estudiantes, cursos
  FROM familias ORDER BY puntaje_riesgo DESC, representante_codigo
"""


def calculate_scores(session: Session, cutoff: date) -> list[dict]:
    return [dict(row) for row in session.execute(text(_SCORE_QUERY), {"corte": cutoff}).mappings()]


def _audit(session: Session, case_id: int, action: str, detail: dict) -> None:
    session.execute(text("""
        INSERT INTO auditoria (actor, accion, entidad, entidad_id, detalle)
        VALUES ('ia', :accion, 'caso_permanencia', :entidad_id, CAST(:detalle AS jsonb))
    """), {"accion": action, "entidad_id": str(case_id), "detalle": json.dumps(detail, ensure_ascii=False)})


def save_cases(session: Session, cutoff: date, scores: list[dict]) -> dict[str, int]:
    session.execute(text("SELECT pg_advisory_xact_lock(hashtext('radar-permanencia-mvp-1'))"))
    counts = {"alto": 0, "medio": 0, "bajo": 0}
    for row in scores:
        case = session.execute(text("""
            SELECT id, puntaje_riesgo, nivel, estado, factores
              FROM caso_permanencia
             WHERE representante_codigo=:representante_codigo
             ORDER BY fecha_calculo DESC, id DESC LIMIT 1 FOR UPDATE
        """), {"representante_codigo": row["representante_codigo"]}).mappings().first()
        # Los casos de demo llevan `origen` en factores; conservarlo permite que
        # el seed siga siendo idempotente después de una corrida del radar.
        if case is not None and (case["factores"] or {}).get("origen"):
            row["factores"]["origen"] = case["factores"]["origen"]
        factors_json = json.dumps(row["factores"], ensure_ascii=False, default=str)
        if case is None:
            case_id = session.execute(text("""
                INSERT INTO caso_permanencia
                    (representante_codigo, fecha_calculo, puntaje_riesgo, nivel, factores, estado)
                VALUES (:representante_codigo, :fecha_calculo, :puntaje_riesgo, :nivel,
                        CAST(:factores AS jsonb), 'abierto') RETURNING id
            """), {**row, "fecha_calculo": cutoff, "factores": factors_json}).scalar_one()
            _audit(session, case_id, "calculo_radar_creado", {"fecha_calculo": cutoff.isoformat(), "nivel": row["nivel"]})
        else:
            case_id = case["id"]
            changed = (Decimal(case["puntaje_riesgo"]) != Decimal(row["puntaje_riesgo"])
                       or case["nivel"] != row["nivel"] or case["factores"] != row["factores"])
            session.execute(text("""
                UPDATE caso_permanencia
                   SET fecha_calculo=:fecha_calculo, puntaje_riesgo=:puntaje_riesgo,
                       nivel=:nivel, factores=CAST(:factores AS jsonb)
                 WHERE id=:case_id
            """), {**row, "fecha_calculo": cutoff, "factores": factors_json, "case_id": case_id})
            if changed:
                _audit(session, case_id, "calculo_radar_actualizado", {
                    "fecha_calculo": cutoff.isoformat(),
                    "puntaje_anterior": str(case["puntaje_riesgo"]),
                    "puntaje_nuevo": str(row["puntaje_riesgo"]),
                    "nivel_anterior": case["nivel"], "nivel_nuevo": row["nivel"],
                })
        counts[row["nivel"]] += 1
    return counts


def latest_cutoff(session: Session) -> date | None:
    return session.execute(text("SELECT MAX(fecha_calculo) FROM caso_permanencia")).scalar_one()


def summary(session: Session, cutoff: date | None) -> dict:
    if cutoff is None:
        return {"fecha_calculo": None, "total_familias": 0, "riesgo_alto": 0,
                "riesgo_medio": 0, "riesgo_bajo": 0, "casos_abiertos": 0}
    row = session.execute(text("""
        SELECT COUNT(*)::int AS total_familias,
               COUNT(*) FILTER (WHERE nivel='alto')::int AS riesgo_alto,
               COUNT(*) FILTER (WHERE nivel='medio')::int AS riesgo_medio,
               COUNT(*) FILTER (WHERE nivel='bajo')::int AS riesgo_bajo,
               COUNT(*) FILTER (WHERE estado <> 'cerrado')::int AS casos_abiertos
          FROM caso_permanencia WHERE fecha_calculo=:fecha_calculo
    """), {"fecha_calculo": cutoff}).mappings().one()
    return {"fecha_calculo": cutoff, **dict(row)}


_LATEST = """
WITH ranked AS (
  SELECT c.*, ROW_NUMBER() OVER (PARTITION BY representante_codigo ORDER BY fecha_calculo DESC, id DESC) AS rn
    FROM caso_permanencia c
), latest AS (SELECT * FROM ranked WHERE rn=1)
"""


def _normalize_factors(factors: dict | None) -> dict:
    """Adapta casos guardados por el esquema anterior al contrato de la API."""
    factors = factors or {}
    if "puntaje_pensiones" in factors:
        return factors
    pagos = factors.get("pagos") or {}
    asistencia = factors.get("asistencia") or {}
    academico = factors.get("academico") or {}
    return {
        "modelo": factors.get("origen", "historial"),
        "puntaje_pensiones": min(50, max(0, pagos.get("puntaje", 0))),
        "puntaje_asistencia": min(30, max(0, asistencia.get("puntaje", 0) * 0.3)),
        "puntaje_notas": min(20, max(0, academico.get("puntaje", 0) * 0.2)),
        "meses_mora": max(0, pagos.get("meses_vencidos", 0)),
        "pagos_tardios_90_dias": max(0, pagos.get("pagos_tardios", 0)),
        "cambio_faltas_puntos_porcentuales": asistencia.get("tendencia_faltas_max", 0),
        "descenso_promedio": max(0, academico.get("caida_max", 0)),
    }


def _case_item(row: dict) -> dict:
    row["factores"] = _normalize_factors(row.get("factores"))
    row["estudiantes"] = list(row.get("estudiantes") or [])
    row["cursos"] = list(row.get("cursos") or [])
    row["promesas_pendientes"] = int(row.get("promesas_pendientes") or 0)
    return row


def list_cases(session: Session, cutoff: date, *, nivel, estado, curso, query, limit, offset) -> tuple[int, list[dict]]:
    filters = ["c.fecha_calculo=:fecha_calculo"]
    params: dict = {"fecha_calculo": cutoff}
    if nivel:
        filters.append("c.nivel=:nivel"); params["nivel"] = nivel
    if estado:
        filters.append("c.estado=:estado"); params["estado"] = estado
    if curso:
        filters.append("EXISTS (SELECT 1 FROM estudiante e WHERE e.representante_codigo=c.representante_codigo AND e.curso ILIKE :curso)")
        params["curso"] = f"%{curso}%"
    if query:
        filters.append("(c.representante_codigo ILIKE :query OR EXISTS (SELECT 1 FROM estudiante e WHERE e.representante_codigo=c.representante_codigo AND (e.codigo ILIKE :query OR e.nombre ILIKE :query)))")
        params["query"] = f"%{query}%"
    where = " AND ".join(filters)
    total = session.execute(text(_LATEST + f"SELECT COUNT(*)::int FROM latest c WHERE {where}"), params).scalar_one()
    rows = session.execute(text(_LATEST + f"""
        SELECT c.id, c.representante_codigo, c.fecha_calculo, c.puntaje_riesgo,
               c.nivel, c.estado, c.factores,
               COALESCE(ARRAY_AGG(DISTINCT e.codigo) FILTER (WHERE e.codigo IS NOT NULL), ARRAY[]::varchar[]) AS estudiantes,
               COALESCE(ARRAY_AGG(DISTINCT e.curso) FILTER (WHERE e.curso IS NOT NULL), ARRAY[]::varchar[]) AS cursos,
               (SELECT COUNT(*)::int FROM promesa_pago pp
                  JOIN conversacion_cobranza cc ON cc.id = pp.conversacion_id
                  JOIN caso_permanencia c2 ON c2.id = cc.caso_id
                 WHERE c2.representante_codigo = c.representante_codigo
                   AND pp.estado = 'pendiente') AS promesas_pendientes
          FROM latest c LEFT JOIN estudiante e USING (representante_codigo)
         WHERE {where}
         GROUP BY c.id, c.representante_codigo, c.fecha_calculo, c.puntaje_riesgo,
                  c.nivel, c.estado, c.factores
         ORDER BY c.puntaje_riesgo DESC, c.representante_codigo LIMIT :limit OFFSET :offset
    """), {**params, "limit": limit, "offset": offset}).mappings().all()
    return total, [_case_item(dict(row)) for row in rows]


def get_case(session: Session, case_id: int) -> dict | None:
    row = session.execute(text("""
        SELECT c.id, c.representante_codigo, c.fecha_calculo, c.puntaje_riesgo,
               c.nivel, c.estado, c.factores,
               COALESCE(ARRAY_AGG(DISTINCT e.codigo) FILTER (WHERE e.codigo IS NOT NULL), ARRAY[]::varchar[]) AS estudiantes,
               COALESCE(ARRAY_AGG(DISTINCT e.curso) FILTER (WHERE e.curso IS NOT NULL), ARRAY[]::varchar[]) AS cursos,
               (SELECT COUNT(*)::int FROM promesa_pago pp
                  JOIN conversacion_cobranza cc ON cc.id = pp.conversacion_id
                  JOIN caso_permanencia c2 ON c2.id = cc.caso_id
                 WHERE c2.representante_codigo = c.representante_codigo
                   AND pp.estado = 'pendiente') AS promesas_pendientes
          FROM caso_permanencia c LEFT JOIN estudiante e USING (representante_codigo)
         WHERE c.id=:case_id GROUP BY c.id
    """), {"case_id": case_id}).mappings().first()
    if row is None:
        return None
    audits = session.execute(text("""
        SELECT accion, detalle, creado_en FROM auditoria
         WHERE entidad='caso_permanencia' AND entidad_id=:entidad_id
         ORDER BY creado_en DESC, id DESC LIMIT 100
    """), {"entidad_id": str(case_id)}).mappings().all()
    audit_items = []
    for item in audits:
        detail = item["detalle"] or {}
        audit_items.append({
            "accion": "estado_actualizado" if "estado_nuevo" in detail else "calculado",
            "estado_anterior": detail.get("estado_anterior"),
            "estado_nuevo": detail.get("estado_nuevo"),
            "detalle": json.dumps(detail, ensure_ascii=False, default=str) if detail else item["accion"],
            "creado_en": item["creado_en"],
        })
    return {**_case_item(dict(row)), "auditoria": audit_items}


def update_status(session: Session, case_id: int, new_status: str, detail: str) -> dict | None:
    case = session.execute(text("SELECT id, estado FROM caso_permanencia WHERE id=:id FOR UPDATE"), {"id": case_id}).mappings().first()
    if case is None:
        return None
    if case["estado"] != new_status:
        session.execute(text("UPDATE caso_permanencia SET estado=:estado WHERE id=:id"), {"estado": new_status, "id": case_id})
        session.execute(text("""
            INSERT INTO auditoria (actor, accion, entidad, entidad_id, detalle)
            VALUES ('usuario', 'actualizar_estado_radar', 'caso_permanencia', :entidad_id, CAST(:detalle AS jsonb))
        """), {"entidad_id": str(case_id), "detalle": json.dumps({
            "estado_anterior": case["estado"], "estado_nuevo": new_status, "detalle": detail,
        }, ensure_ascii=False)})
    return get_case(session, case_id)

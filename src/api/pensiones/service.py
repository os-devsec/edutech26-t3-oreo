"""Consulta de pensiones próximas a vencer para los recordatorios de n8n."""

from sqlalchemy import text
from sqlalchemy.orm import Session

from api.pensiones.schemas import PensionesPorVencerResponse, PensionPorVencer


def listar_por_vencer(db: Session, dias: int = 7) -> PensionesPorVencerResponse:
    """Pensiones que vencen en los próximos `dias` y que no tienen promesa pendiente.

    El filtro de promesas pendientes es el que pausa los recordatorios mientras
    la familia tiene un acuerdo de pago vigente.
    """

    rows = (
        db.execute(
            text(
                """
                SELECT
                    p.id AS pension_id,
                    p.estudiante_codigo,
                    COALESCE(NULLIF(e.nombre, ''), p.estudiante_codigo) AS nombre_estudiante,
                    r.nombre AS nombre_representante,
                    r.telefono AS telefono_representante,
                    p.mes,
                    p.valor,
                    p.fecha_vencimiento,
                    (p.fecha_vencimiento - CURRENT_DATE) AS dias_para_vencimiento
                FROM pension p
                JOIN estudiante e ON e.codigo = p.estudiante_codigo
                JOIN representante r ON r.codigo = e.representante_codigo
                WHERE p.estado = 'por_vencer'
                  AND e.estado = 'activo'
                  AND p.fecha_vencimiento BETWEEN CURRENT_DATE AND CURRENT_DATE + :dias
                  AND NOT EXISTS (
                      SELECT 1
                      FROM promesa_pago pr
                      WHERE pr.pension_id = p.id
                        AND pr.estado = 'pendiente'
                  )
                ORDER BY p.fecha_vencimiento ASC, p.id ASC
                """
            ),
            {"dias": dias},
        )
        .mappings()
        .all()
    )

    return PensionesPorVencerResponse(
        pensiones=[
            PensionPorVencer(
                pension_id=int(row["pension_id"]),
                estudiante_codigo=row["estudiante_codigo"],
                nombre_estudiante=row["nombre_estudiante"],
                nombre_representante=row["nombre_representante"],
                telefono_representante=row["telefono_representante"],
                mes=row["mes"],
                valor=float(row["valor"]),
                fecha_vencimiento=row["fecha_vencimiento"],
                dias_para_vencimiento=int(row["dias_para_vencimiento"]),
            )
            for row in rows
        ]
    )

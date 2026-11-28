"""Consultas de lectura de promesas de pago."""

from datetime import date

from sqlalchemy import text
from sqlalchemy.orm import Session

from api.cobranza.schemas import (
    PromesaItem,
    PromesaListResponse,
    PromesaResumen,
)
from shared.schemas import CasoInfo, EstudianteInfo, PensionInfo, RepresentanteInfo

VIEW = "v_promesas_detalle"


def _filtros(
    estado: str | None,
    q: str | None,
    fecha_desde: date | None,
    fecha_hasta: date | None,
    solo_vencidas: bool,
    caso_id: int | None = None,
) -> tuple[list[str], dict]:
    clausulas: list[str] = []
    params: dict = {}

    if estado:
        clausulas.append("estado = :estado")
        params["estado"] = estado

    if caso_id is not None:
        # Permite abrir las promesas de una familia directamente desde el radar.
        clausulas.append("caso_id = :caso_id")
        params["caso_id"] = caso_id

    if q:
        clausulas.append(
            "("
            "representante_nombre ILIKE :q OR "
            "representante_codigo ILIKE :q OR "
            "estudiante_nombre ILIKE :q OR "
            "estudiante_codigo ILIKE :q"
            ")"
        )
        params["q"] = f"%{q.strip()}%"

    if fecha_desde:
        clausulas.append("fecha_compromiso >= :fecha_desde")
        params["fecha_desde"] = fecha_desde

    if fecha_hasta:
        clausulas.append("fecha_compromiso <= :fecha_hasta")
        params["fecha_hasta"] = fecha_hasta

    if solo_vencidas:
        clausulas.append("estado = 'pendiente' AND fecha_compromiso < CURRENT_DATE")

    return clausulas, params


def _where(clausulas: list[str]) -> str:
    return f" WHERE {' AND '.join(clausulas)}" if clausulas else ""


def _to_item(row) -> PromesaItem:
    return PromesaItem(
        id=row["promesa_id"],
        conversacion_id=row["conversacion_id"],
        pension_id=row["pension_id"],
        monto=float(row["monto"]),
        fecha_compromiso=row["fecha_compromiso"],
        estado=row["estado"],
        monto_abonado=float(row["monto_abonado"]),
        fecha_abono=row["fecha_abono"],
        actualizado_en=row["actualizado_en"],
        caso_id=row["caso_id"],
        conversacion_estado=row["conversacion_estado"],
        escalado_humano=bool(row["escalado_humano"]),
        incumplidas_caso=int(row["incumplidas_caso"]),
        pension=PensionInfo(
            id=row["pension_id"],
            mes=row["pension_mes"],
            valor=float(row["pension_valor"]),
            estado=row["pension_estado"],
            fecha_pago=row["pension_fecha_pago"],
        ),
        estudiante=EstudianteInfo(
            codigo=row["estudiante_codigo"],
            nombre=row["estudiante_nombre"],
            curso=row["estudiante_curso"],
            paralelo=row["estudiante_paralelo"],
        ),
        representante=RepresentanteInfo(
            codigo=row["representante_codigo"],
            nombre=row["representante_nombre"],
            telefono=row["representante_telefono"],
            correo=row["representante_correo"],
        ),
        caso=CasoInfo(
            id=row["caso_id"],
            estado=row["caso_estado"],
            nivel=row["caso_nivel"],
            escalado=bool(row["escalado_humano"]) or row["caso_estado"] == "en_gestion",
        ),
    )


def listar_promesas(
    db: Session,
    *,
    estado: str | None = None,
    q: str | None = None,
    fecha_desde: date | None = None,
    fecha_hasta: date | None = None,
    solo_vencidas: bool = False,
    caso_id: int | None = None,
    page: int = 1,
    page_size: int = 20,
) -> PromesaListResponse:
    clausulas, params = _filtros(
        estado, q, fecha_desde, fecha_hasta, solo_vencidas, caso_id
    )
    where = _where(clausulas)

    total = int(
        db.execute(text(f"SELECT COUNT(*) FROM {VIEW}{where}"), params).scalar_one()
    )

    rows = (
        db.execute(
            text(
                f"""
                SELECT *
                FROM {VIEW}
                {where}
                ORDER BY fecha_compromiso ASC, promesa_id DESC
                LIMIT :limit OFFSET :offset
                """
            ),
            {**params, "limit": page_size, "offset": (page - 1) * page_size},
        )
        .mappings()
        .all()
    )

    return PromesaListResponse(
        items=[_to_item(row) for row in rows],
        total=total,
        page=page,
        page_size=page_size,
    )


def obtener_promesa(db: Session, promesa_id: int) -> PromesaItem | None:
    row = (
        db.execute(
            text(f"SELECT * FROM {VIEW} WHERE promesa_id = :id"),
            {"id": promesa_id},
        )
        .mappings()
        .first()
    )
    return _to_item(row) if row else None


def resumen_promesas(db: Session) -> PromesaResumen:
    row = (
        db.execute(
            text(
                f"""
                SELECT
                    COUNT(*) FILTER (WHERE estado = 'pendiente') AS pendientes,
                    COUNT(*) FILTER (WHERE estado = 'cumplida') AS cumplidas,
                    COUNT(*) FILTER (WHERE estado = 'incumplida') AS incumplidas,
                    COUNT(DISTINCT caso_id) FILTER (
                        WHERE escalado_humano OR caso_estado = 'en_gestion'
                    ) AS escaladas,
                    COALESCE(
                        SUM(monto - monto_abonado) FILTER (WHERE estado = 'pendiente'),
                        0
                    ) AS monto_pendiente,
                    COUNT(*) AS total
                FROM {VIEW}
                """
            )
        )
        .mappings()
        .one()
    )

    return PromesaResumen(
        pendientes=int(row["pendientes"]),
        cumplidas=int(row["cumplidas"]),
        incumplidas=int(row["incumplidas"]),
        escaladas=int(row["escaladas"]),
        monto_pendiente=float(row["monto_pendiente"]),
        total=int(row["total"]),
    )

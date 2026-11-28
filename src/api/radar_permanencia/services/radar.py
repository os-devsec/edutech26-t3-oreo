from datetime import date, datetime
from zoneinfo import ZoneInfo

from sqlalchemy.orm import Session

from shared.errors import NotFoundError, UnprocessableError
from api.radar_permanencia.schemas import CaseStatusIn
from api.radar_permanencia.repositories import radar as repository

_LOCAL_TZ = ZoneInfo("America/Guayaquil")


def today_guayaquil() -> date:
    return datetime.now(_LOCAL_TZ).date()


def summary(conn: Session) -> dict:
    cutoff = repository.latest_cutoff(conn)
    return repository.summary(conn, cutoff)


def list_cases(conn: Session, *, nivel, estado, curso, query, limit, offset) -> dict:
    cutoff = repository.latest_cutoff(conn)
    if cutoff is None:
        return {"total": 0, "items": []}
    total, items = repository.list_cases(
        conn,
        cutoff,
        nivel=nivel,
        estado=estado,
        curso=curso,
        query=query,
        limit=limit,
        offset=offset,
    )
    return {"total": total, "items": items}


def get_case(conn: Session, case_id: int) -> dict:
    case = repository.get_case(conn, case_id)
    if case is None:
        raise NotFoundError("Caso de permanencia no encontrado")
    return case


def calculate(conn: Session, cutoff: date, *, solo_nuevos: bool = False) -> dict:
    if cutoff > today_guayaquil():
        raise UnprocessableError("La fecha de corte no puede ser futura")
    scores = repository.calculate_scores(conn)
    counts = repository.save_cases(conn, cutoff, scores, solo_nuevos=solo_nuevos)
    conn.commit()
    return {
        "fecha_calculo": cutoff,
        "familias_calculadas": len(scores),
        "casos_alto": counts["alto"],
        "casos_medio": counts["medio"],
        "casos_bajo": counts["bajo"],
        "casos_creados": counts["creados"],
        "casos_existentes": counts["existentes"],
        "solo_nuevos": solo_nuevos,
    }


def update_status(conn: Session, case_id: int, data: CaseStatusIn) -> dict:
    case = repository.update_status(conn, case_id, data.estado, data.detalle)
    if case is None:
        raise NotFoundError("Caso de permanencia no encontrado")
    conn.commit()
    return case

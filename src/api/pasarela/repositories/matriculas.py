"""Lecturas de matrícula y pensión que necesita la pasarela."""

from psycopg2.extensions import connection


def get_matricula(conn: connection, matricula_id: int) -> dict | None:
    with conn.cursor() as cur:
        cur.execute(
            """
            SELECT id, estudiante_codigo, representante_codigo, anio_lectivo,
                   valor_pension_mensual, estado_contrato
              FROM matricula
             WHERE id = %s
            """,
            (matricula_id,),
        )
        return cur.fetchone()


def get_pension(conn: connection, pension_id: int, *, for_update: bool = False) -> dict | None:
    lock = "FOR UPDATE OF p" if for_update else ""
    with conn.cursor() as cur:
        cur.execute(
            f"""
            SELECT p.id, p.matricula_id, p.mes, p.valor, p.fecha_vencimiento, p.estado,
                   m.representante_codigo
              FROM pension p
              JOIN matricula m ON m.id = p.matricula_id
             WHERE p.id = %s
             {lock}
            """,
            (pension_id,),
        )
        return cur.fetchone()


def get_pension_estado(conn: connection, pension_id: int) -> str | None:
    with conn.cursor() as cur:
        cur.execute("SELECT estado FROM pension WHERE id = %s", (pension_id,))
        row = cur.fetchone()
        return row["estado"] if row else None

"""Acceso a `cobro_automatico` y a la función `cobros_pendientes()`."""

from datetime import date

from psycopg2.extensions import connection

_COLUMNS = "id, matricula_id, metodo_pago_id, dia_cobro, activo, max_reintentos, proximo_cobro"


def get(conn: connection, suscripcion_id: int, *, for_update: bool = False) -> dict | None:
    lock = "FOR UPDATE" if for_update else ""
    with conn.cursor() as cur:
        cur.execute(f"SELECT {_COLUMNS} FROM cobro_automatico WHERE id = %s {lock}", (suscripcion_id,))
        return cur.fetchone()


def get_by_matricula(conn: connection, matricula_id: int, *, for_update: bool = False) -> dict | None:
    lock = "FOR UPDATE" if for_update else ""
    with conn.cursor() as cur:
        cur.execute(f"SELECT {_COLUMNS} FROM cobro_automatico WHERE matricula_id = %s {lock}", (matricula_id,))
        return cur.fetchone()


def create(
    conn: connection,
    *,
    matricula_id: int,
    metodo_pago_id: int,
    dia_cobro: int,
    max_reintentos: int,
    proximo_cobro: date,
) -> dict:
    with conn.cursor() as cur:
        cur.execute(
            f"""
            INSERT INTO cobro_automatico (matricula_id, metodo_pago_id, dia_cobro, max_reintentos, proximo_cobro)
            VALUES (%s, %s, %s, %s, %s)
            RETURNING {_COLUMNS}
            """,
            (matricula_id, metodo_pago_id, dia_cobro, max_reintentos, proximo_cobro),
        )
        return cur.fetchone()


def reactivate(
    conn: connection,
    suscripcion_id: int,
    *,
    metodo_pago_id: int,
    dia_cobro: int,
    max_reintentos: int,
    proximo_cobro: date,
) -> dict:
    with conn.cursor() as cur:
        cur.execute(
            f"""
            UPDATE cobro_automatico
               SET metodo_pago_id = %s, dia_cobro = %s, max_reintentos = %s,
                   proximo_cobro = %s, activo = TRUE
             WHERE id = %s
            RETURNING {_COLUMNS}
            """,
            (metodo_pago_id, dia_cobro, max_reintentos, proximo_cobro, suscripcion_id),
        )
        return cur.fetchone()


def set_activo(conn: connection, suscripcion_id: int, activo: bool) -> dict:
    with conn.cursor() as cur:
        cur.execute(
            f"UPDATE cobro_automatico SET activo = %s WHERE id = %s RETURNING {_COLUMNS}",
            (activo, suscripcion_id),
        )
        return cur.fetchone()


def advance_proximo_cobro(conn: connection, suscripcion_id: int, nueva_fecha: date) -> None:
    """Mueve el próximo cobro hacia adelante; nunca lo retrocede."""
    with conn.cursor() as cur:
        cur.execute(
            """
            UPDATE cobro_automatico
               SET proximo_cobro = GREATEST(proximo_cobro, %s)
             WHERE id = %s
            """,
            (nueva_fecha, suscripcion_id),
        )


def cobros_pendientes(conn: connection, fecha: date) -> list[dict]:
    with conn.cursor() as cur:
        cur.execute(
            """
            SELECT pension_id, matricula_id, representante_codigo, metodo_pago_id,
                   monto, nro_intento, idempotency_key
              FROM cobros_pendientes(%s)
             ORDER BY pension_id
            """,
            (fecha,),
        )
        return cur.fetchall()

"""Acceso a `pago`. El trigger `trg_pago_sincroniza_pension` actualiza la pensión."""

from decimal import Decimal

from psycopg2.extensions import connection

_COLUMNS = """id_pago, pension_id, metodo_pago_id, monto, fecha_pago, estado, canal,
              referencia_pasarela, codigo_respuesta, nro_intento, idempotency_key"""


def get_by_idempotency_key(conn: connection, key: str) -> dict | None:
    with conn.cursor() as cur:
        cur.execute(f"SELECT {_COLUMNS} FROM pago WHERE idempotency_key = %s", (key,))
        return cur.fetchone()


def find_for_update(
    conn: connection,
    *,
    id_pago: int | None = None,
    referencia_pasarela: str | None = None,
    idempotency_key: str | None = None,
) -> dict | None:
    if id_pago is not None:
        where, value = "id_pago = %s", id_pago
    elif referencia_pasarela:
        where, value = "referencia_pasarela = %s", referencia_pasarela
    else:
        where, value = "idempotency_key = %s", idempotency_key
    with conn.cursor() as cur:
        cur.execute(f"SELECT {_COLUMNS} FROM pago WHERE {where} ORDER BY id_pago DESC LIMIT 1 FOR UPDATE", (value,))
        return cur.fetchone()


def next_intento(conn: connection, pension_id: int) -> int:
    with conn.cursor() as cur:
        cur.execute("SELECT COALESCE(MAX(nro_intento), 0) + 1 AS n FROM pago WHERE pension_id = %s", (pension_id,))
        return cur.fetchone()["n"]


def insert_pending(
    conn: connection,
    *,
    pension_id: int,
    metodo_pago_id: int | None,
    monto: Decimal,
    canal: str,
    nro_intento: int,
    idempotency_key: str,
) -> dict | None:
    """Inserta el intento en 'pendiente'. Devuelve None si la clave de idempotencia ya existía."""
    with conn.cursor() as cur:
        cur.execute(
            f"""
            INSERT INTO pago (pension_id, metodo_pago_id, monto, canal, nro_intento, idempotency_key)
            VALUES (%s, %s, %s, %s, %s, %s)
            ON CONFLICT (idempotency_key) DO NOTHING
            RETURNING {_COLUMNS}
            """,
            (pension_id, metodo_pago_id, monto, canal, nro_intento, idempotency_key),
        )
        return cur.fetchone()


def update_resultado(
    conn: connection,
    id_pago: int,
    *,
    estado: str,
    referencia_pasarela: str | None = None,
    codigo_respuesta: str | None = None,
) -> dict:
    with conn.cursor() as cur:
        cur.execute(
            f"""
            UPDATE pago
               SET estado = %s,
                   referencia_pasarela = COALESCE(%s, referencia_pasarela),
                   codigo_respuesta = COALESCE(%s, codigo_respuesta)
             WHERE id_pago = %s
            RETURNING {_COLUMNS}
            """,
            (estado, referencia_pasarela, codigo_respuesta, id_pago),
        )
        return cur.fetchone()


def history_by_matricula(conn: connection, matricula_id: int, estado: str | None = None) -> list[dict]:
    with conn.cursor() as cur:
        cur.execute(
            """
            SELECT pg.id_pago, pg.pension_id, p.mes, pg.monto, pg.fecha_pago, pg.estado, pg.canal,
                   pg.nro_intento, pg.codigo_respuesta, pg.referencia_pasarela,
                   mp.marca AS tarjeta_marca, mp.ultimos4 AS tarjeta_ultimos4
              FROM pago pg
              JOIN pension p           ON p.id = pg.pension_id
              LEFT JOIN metodo_pago mp ON mp.id = pg.metodo_pago_id
             WHERE p.matricula_id = %s
               AND (%s::text IS NULL OR pg.estado = %s)
             ORDER BY pg.fecha_pago DESC, pg.id_pago DESC
            """,
            (matricula_id, estado, estado),
        )
        return cur.fetchall()

"""Acceso a `metodo_pago`. Solo se manejan token y últimos 4, nunca el PAN ni el CVV."""

from psycopg2.extensions import connection

_COLUMNS = """id, representante_codigo, token_pasarela, marca, ultimos4,
              mes_expiracion, anio_expiracion, estado"""


def get(conn: connection, metodo_pago_id: int) -> dict | None:
    with conn.cursor() as cur:
        cur.execute(f"SELECT {_COLUMNS} FROM metodo_pago WHERE id = %s", (metodo_pago_id,))
        return cur.fetchone()


def create(
    conn: connection,
    *,
    representante_codigo: str,
    token: str,
    marca: str,
    ultimos4: str,
    mes_expiracion: int,
    anio_expiracion: int,
    nombre_titular: str,
) -> dict:
    with conn.cursor() as cur:
        cur.execute(
            f"""
            INSERT INTO metodo_pago (representante_codigo, token_pasarela, marca, ultimos4,
                                     mes_expiracion, anio_expiracion, nombre_titular,
                                     consentimiento_fecha)
            VALUES (%s, %s, %s, %s, %s, %s, %s, now())
            RETURNING {_COLUMNS}
            """,
            (representante_codigo, token, marca, ultimos4, mes_expiracion, anio_expiracion, nombre_titular),
        )
        return cur.fetchone()

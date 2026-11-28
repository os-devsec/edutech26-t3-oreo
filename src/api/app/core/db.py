"""Pool de conexiones PostgreSQL compartido por todos los módulos.

Cada request obtiene una conexión con `get_db`: se hace commit si el endpoint
termina bien y rollback si lanza una excepción, así un caso de uso completo
queda dentro de una sola transacción.
"""

from collections.abc import Iterator

from psycopg2.extensions import connection as PgConnection
from psycopg2.extras import RealDictCursor
from psycopg2.pool import ThreadedConnectionPool

from app.core.config import get_settings

_pool: ThreadedConnectionPool | None = None


def init_pool() -> None:
    global _pool
    if _pool is None:
        settings = get_settings()
        _pool = ThreadedConnectionPool(
            settings.db_pool_min,
            settings.db_pool_max,
            dsn=settings.database_url,
            cursor_factory=RealDictCursor,
        )


def close_pool() -> None:
    global _pool
    if _pool is not None:
        _pool.closeall()
        _pool = None


def get_db() -> Iterator[PgConnection]:
    if _pool is None:
        init_pool()
    assert _pool is not None
    conn = _pool.getconn()
    try:
        yield conn
        conn.commit()
    except Exception:
        conn.rollback()
        raise
    finally:
        _pool.putconn(conn)

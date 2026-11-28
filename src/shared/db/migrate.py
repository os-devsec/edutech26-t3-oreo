"""Aplica las migraciones SQL en orden y registra la versión aplicada."""

from pathlib import Path

import psycopg2

from shared.config import get_settings

MIGRATIONS_DIR = Path(__file__).resolve().parent / "migrations"


def main() -> None:
    settings = get_settings()
    conn = psycopg2.connect(settings.database_url, connect_timeout=20)
    conn.autocommit = False
    try:
        with conn.cursor() as cur:
            cur.execute(
                """
                CREATE TABLE IF NOT EXISTS schema_migrations (
                    version text PRIMARY KEY,
                    applied_at timestamptz NOT NULL DEFAULT now()
                )
                """
            )
            conn.commit()

            for path in sorted(MIGRATIONS_DIR.glob("*.sql")):
                version = path.name
                cur.execute(
                    "SELECT 1 FROM schema_migrations WHERE version = %s", (version,)
                )
                if cur.fetchone():
                    print(f"= {version} ya estaba aplicada")
                    continue

                print(f"+ aplicando {version}...")
                cur.execute(path.read_text(encoding="utf-8"))
                cur.execute(
                    "INSERT INTO schema_migrations (version) VALUES (%s)", (version,)
                )
                conn.commit()
                print(f"+ {version} aplicada")
    except Exception:
        conn.rollback()
        raise
    finally:
        conn.close()


if __name__ == "__main__":
    main()

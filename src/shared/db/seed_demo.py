"""Siembra casos y promesas de ejemplo para probar el front.

Uso:
    python -m shared.db.seed_demo
    python -m shared.db.seed_demo --reset
    python -m shared.db.seed_demo --limite 3
"""

import argparse
import csv
from datetime import date, timedelta
from decimal import Decimal
from pathlib import Path

import psycopg2
import psycopg2.extras

from shared.config import get_settings

ROOT = Path(__file__).resolve().parents[3]
CSV_ESTUDIANTES = ROOT / "data" / "estudiantes.csv"


def cargar_nombres(cur) -> int:
    """Carga estudiante.nombre desde el CSV sintético."""

    if not CSV_ESTUDIANTES.exists():
        print(f"! No se encontró {CSV_ESTUDIANTES}; se omite la carga de nombres")
        return 0

    with CSV_ESTUDIANTES.open(encoding="utf-8", newline="") as f:
        filas = [
            (row["nombre_ficticio"], row["codigo"])
            for row in csv.DictReader(f)
        ]

    psycopg2.extras.execute_batch(
        cur, "UPDATE estudiante SET nombre = %s WHERE codigo = %s", filas
    )
    return len(filas)


def limpiar_seed(cur) -> None:
    """Borra solo los datos creados por este seed."""

    cur.execute(
        """
        DELETE FROM promesa_pago
        WHERE conversacion_id IN (
            SELECT cc.id
            FROM conversacion_cobranza cc
            JOIN caso_permanencia c ON c.id = cc.caso_id
            WHERE c.factores->>'origen' = 'seed_demo'
        )
        """
    )
    cur.execute(
        """
        DELETE FROM notificacion
        WHERE caso_id IN (
            SELECT id FROM caso_permanencia WHERE factores->>'origen' = 'seed_demo'
        )
        """
    )
    cur.execute(
        """
        DELETE FROM conversacion_cobranza
        WHERE caso_id IN (
            SELECT id FROM caso_permanencia WHERE factores->>'origen' = 'seed_demo'
        )
        """
    )
    cur.execute(
        "DELETE FROM caso_permanencia WHERE factores->>'origen' = 'seed_demo'"
    )


def contar_seed(cur) -> int:
    cur.execute(
        "SELECT COUNT(*) FROM caso_permanencia WHERE factores->>'origen' = 'seed_demo'"
    )
    return int(cur.fetchone()[0])


def seleccionar_casos(cur, limite: int) -> list[tuple]:
    """Elige una pensión vencida por representante, sin repetir seed."""

    cur.execute(
        """
        SELECT DISTINCT ON (e.representante_codigo)
            e.representante_codigo,
            p.id AS pension_id,
            p.valor,
            p.mes,
            r.nombre AS representante_nombre
        FROM pension p
        JOIN estudiante e ON e.codigo = p.estudiante_codigo
        JOIN representante r ON r.codigo = e.representante_codigo
        WHERE p.estado = 'vencido'
          AND e.estado = 'activo'
          AND NOT EXISTS (
              SELECT 1
              FROM caso_permanencia c
              WHERE c.representante_codigo = e.representante_codigo
                AND c.factores->>'origen' = 'seed_demo'
          )
        ORDER BY e.representante_codigo, p.fecha_vencimiento DESC
        LIMIT %s
        """,
        (limite,),
    )
    return cur.fetchall()


def riesgo_representante(cur, representante_codigo: str) -> tuple:
    cur.execute(
        """
        SELECT puntaje_riesgo, nivel, factores
        FROM v_riesgo_permanencia
        WHERE representante_codigo = %s
        """,
        (representante_codigo,),
    )
    row = cur.fetchone()
    if row:
        return row
    return (Decimal("50.00"), "medio", {})


def crear_caso(cur, representante_codigo: str, riesgo: tuple) -> int:
    puntaje, nivel, factores = riesgo
    factores = {**(factores or {}), "origen": "seed_demo"}
    cur.execute(
        """
        INSERT INTO caso_permanencia
            (representante_codigo, fecha_calculo, puntaje_riesgo, nivel, factores, estado)
        VALUES (%s, %s, %s, %s, %s, 'abierto')
        RETURNING id
        """,
        (
            representante_codigo,
            date.today(),
            puntaje,
            nivel,
            psycopg2.extras.Json(factores),
        ),
    )
    return int(cur.fetchone()[0])


def crear_conversacion(
    cur,
    caso_id: int,
    pension_id: int,
    estado: str = "acordada",
    escalado: bool = False,
) -> int:
    cur.execute(
        """
        INSERT INTO conversacion_cobranza
            (caso_id, pension_id, canal, estado, resumen_ia, escalado_humano)
        VALUES (%s, %s, 'whatsapp', %s, %s, %s)
        RETURNING id
        """,
        (
            caso_id,
            pension_id,
            estado,
            "Seed demo: oferta de cobranza",
            escalado,
        ),
    )
    return int(cur.fetchone()[0])


def crear_notificacion(cur, representante_codigo: str, caso_id: int, pension_id: int) -> None:
    cur.execute(
        """
        INSERT INTO notificacion
            (representante_codigo, caso_id, pension_id, canal, plantilla, estado, enviado_en)
        VALUES (%s, %s, %s, 'whatsapp', 'oferta_cobranza', 'enviado', now())
        """,
        (representante_codigo, caso_id, pension_id),
    )


def crear_promesa(
    cur,
    conversacion_id: int,
    pension_id: int,
    monto: Decimal,
    fecha_compromiso: date,
    estado: str = "pendiente",
    monto_abonado: Decimal = Decimal("0"),
    fecha_abono: date | None = None,
) -> None:
    cur.execute(
        """
        INSERT INTO promesa_pago
            (conversacion_id, pension_id, monto, fecha_compromiso, estado, monto_abonado, fecha_abono)
        VALUES (%s, %s, %s, %s, %s, %s, %s)
        """,
        (
            conversacion_id,
            pension_id,
            monto,
            fecha_compromiso,
            estado,
            monto_abonado,
            fecha_abono,
        ),
    )


def sembrar(cur, limite: int) -> None:
    hoy = date.today()
    casos = seleccionar_casos(cur, limite)

    if not casos:
        print("No hay pensiones vencidas disponibles para sembrar.")
        return

    for indice, (representante, pension_id, valor, mes, representante_nombre) in enumerate(casos):
        escenario = indice % 5
        riesgo = riesgo_representante(cur, representante)
        caso_id = crear_caso(cur, representante, riesgo)

        if escenario == 4:
            conversacion_id = crear_conversacion(
                cur, caso_id, pension_id, estado="escalada", escalado=True
            )
            crear_notificacion(cur, representante, caso_id, pension_id)
            mitad = (valor / 2).quantize(Decimal("0.01"))
            crear_promesa(
                cur,
                conversacion_id,
                pension_id,
                mitad,
                hoy - timedelta(days=10),
                "incumplida",
            )
            crear_promesa(
                cur,
                conversacion_id,
                pension_id,
                valor - mitad,
                hoy - timedelta(days=2),
                "incumplida",
            )
            cur.execute(
                "UPDATE caso_permanencia SET estado = 'en_gestion' WHERE id = %s",
                (caso_id,),
            )
            detalle = "2 incumplidas, caso escalado"
        else:
            conversacion_id = crear_conversacion(cur, caso_id, pension_id)
            crear_notificacion(cur, representante, caso_id, pension_id)

            if escenario == 0:
                crear_promesa(cur, conversacion_id, pension_id, valor, hoy, "pendiente")
                detalle = "pago hoy pendiente"
            elif escenario == 1:
                mitad = (valor / 2).quantize(Decimal("0.01"))
                crear_promesa(
                    cur, conversacion_id, pension_id, mitad, hoy + timedelta(days=5), "pendiente"
                )
                crear_promesa(
                    cur,
                    conversacion_id,
                    pension_id,
                    valor - mitad,
                    hoy + timedelta(days=15),
                    "pendiente",
                )
                detalle = "fraccionada en 2, ambas pendientes"
            elif escenario == 2:
                crear_promesa(
                    cur,
                    conversacion_id,
                    pension_id,
                    valor,
                    hoy + timedelta(days=5),
                    "pendiente",
                )
                detalle = "prórroga de 5 días"
            else:
                mitad = (valor / 2).quantize(Decimal("0.01"))
                crear_promesa(
                    cur,
                    conversacion_id,
                    pension_id,
                    mitad,
                    hoy - timedelta(days=3),
                    "cumplida",
                    monto_abonado=mitad,
                    fecha_abono=hoy - timedelta(days=3),
                )
                crear_promesa(
                    cur,
                    conversacion_id,
                    pension_id,
                    valor - mitad,
                    hoy + timedelta(days=10),
                    "pendiente",
                )
                detalle = "fraccionada, primera cuota cumplida"

        print(
            f"+ {representante} · {representante_nombre} · pensión {mes} · {detalle}"
        )


def main() -> None:
    parser = argparse.ArgumentParser(description="Siembra datos de demo para cobranza")
    parser.add_argument(
        "--reset",
        action="store_true",
        help="Borra los datos del seed anterior antes de volver a sembrar",
    )
    parser.add_argument(
        "--limite",
        type=int,
        default=5,
        help="Cantidad de casos a sembrar (por defecto 5)",
    )
    args = parser.parse_args()

    settings = get_settings()
    conn = psycopg2.connect(settings.database_url, connect_timeout=20)
    try:
        with conn.cursor() as cur:
            if args.reset:
                limpiar_seed(cur)
                print("Seed anterior eliminado")

            existentes = contar_seed(cur)
            if existentes >= args.limite:
                print(
                    f"Ya existen {existentes} casos de seed. "
                    "Usa --reset si quieres recrearlos."
                )
            else:
                nombres = cargar_nombres(cur)
                print(f"Nombres de estudiantes actualizados: {nombres}")
                sembrar(cur, args.limite - existentes)

        conn.commit()
        print("Seed completado.")
    except Exception:
        conn.rollback()
        raise
    finally:
        conn.close()


if __name__ == "__main__":
    main()

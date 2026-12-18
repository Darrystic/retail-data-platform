"""Load into staging with idempotent upserts (re-runs create no duplicates)."""
from psycopg2.extras import execute_values

from src.logger import get_logger

log = get_logger()


def upsert_batch(warehouse_conn, table: str, primary_key: str, columns, rows) -> int:
    """INSERT ... ON CONFLICT (pk) DO UPDATE: same row twice = one row kept."""
    if not rows:
        return 0
    col_list = ", ".join(columns)
    updates = ", ".join(f"{c} = EXCLUDED.{c}" for c in columns if c != primary_key)
    sql = (
        f"INSERT INTO staging.{table} ({col_list}) VALUES %s "
        f"ON CONFLICT ({primary_key}) DO UPDATE SET {updates}, _loaded_at = now()"
    )
    with warehouse_conn.cursor() as cur:
        execute_values(cur, sql, rows, page_size=1000)
    warehouse_conn.commit()
    log.info("Upserted %d rows into staging.%s", len(rows), table)
    return len(rows)


def get_watermark(warehouse_conn, table: str):
    with warehouse_conn.cursor() as cur:
        cur.execute(
            "SELECT last_watermark FROM staging.pipeline_watermarks WHERE table_name = %s",
            (table,),
        )
        row = cur.fetchone()
    return row[0] if row else None


def save_watermark(warehouse_conn, table: str, watermark, rows_loaded: int):
    """Advance the watermark only after a table loaded successfully."""
    with warehouse_conn.cursor() as cur:
        cur.execute(
            """
            INSERT INTO staging.pipeline_watermarks
                (table_name, last_watermark, last_run_at, rows_loaded)
            VALUES (%s, %s, now(), %s)
            ON CONFLICT (table_name) DO UPDATE SET
                last_watermark = EXCLUDED.last_watermark,
                last_run_at = now(),
                rows_loaded = EXCLUDED.rows_loaded
            """,
            (table, watermark, rows_loaded),
        )
    warehouse_conn.commit()


def log_run(warehouse_conn, table, mode, rows_read, rows_loaded, status, error=None):
    with warehouse_conn.cursor() as cur:
        cur.execute(
            """
            INSERT INTO staging.pipeline_run_log
                (table_name, mode, finished_at, rows_read, rows_loaded, status, error_message)
            VALUES (%s, %s, now(), %s, %s, %s, %s)
            """,
            (table, mode, rows_read, rows_loaded, status, error),
        )
    warehouse_conn.commit()

"""Run the extract-and-load pipeline:  python -m src.main

Options:
    --full-refresh   ignore watermarks and reload every table in full
    --table NAME     run only one table (useful when recovering a failure)

Failure behaviour (guide Part C): if a table fails, its watermark is NOT
advanced and the failure is written to logs/pipeline.log and
staging.pipeline_run_log. Fix the cause and re-run; upserts make the
re-run safe (no duplicates), and incremental tables resume from the
last successful watermark.
"""
import argparse
import sys
from datetime import datetime, timezone
from pathlib import Path

# Allow `python src/main.py` as well as `python -m src.main`
sys.path.insert(0, str(Path(__file__).resolve().parent.parent))

from src.config import TABLES, source_config, warehouse_config
from src.db import connect_with_retry
from src.extract import extract_batches
from src.load import get_watermark, log_run, save_watermark, upsert_batch
from src.logger import get_logger

log = get_logger()


def ensure_warehouse_objects(warehouse_conn):
    ddl = Path("sql/warehouse_ddl.sql").read_text()
    with warehouse_conn.cursor() as cur:
        cur.execute(ddl)
    warehouse_conn.commit()
    log.info("Warehouse staging tables are ready")


def run_table(source_conn, warehouse_conn, table, plan, full_refresh=False):
    mode = "full" if full_refresh else plan["mode"]
    watermark = None if mode == "full" else get_watermark(warehouse_conn, table)
    log.info("START %s mode=%s watermark=%s", table, mode, watermark)
    rows_read = rows_loaded = 0
    max_updated_at = watermark
    try:
        for columns, rows in extract_batches(
            source_conn, table, mode, watermark, plan["chunk_size"]
        ):
            rows_read += len(rows)
            rows_loaded += upsert_batch(
                warehouse_conn, table, plan["primary_key"], columns, rows
            )
            if "updated_at" in columns:
                idx = columns.index("updated_at")
                batch_max = max((r[idx] for r in rows if r[idx] is not None), default=None)
                if batch_max and (max_updated_at is None or batch_max > max_updated_at):
                    max_updated_at = batch_max
        if mode == "incremental" and max_updated_at is not None:
            save_watermark(warehouse_conn, table, max_updated_at, rows_loaded)
        log_run(warehouse_conn, table, mode, rows_read, rows_loaded, "success")
        log.info("DONE %s rows_read=%d rows_loaded=%d new_watermark=%s",
                 table, rows_read, rows_loaded, max_updated_at)
        return True
    except Exception as exc:  # log, record, and let other tables continue
        warehouse_conn.rollback()
        log.exception("FAILED %s: %s", table, exc)
        try:
            log_run(warehouse_conn, table, mode, rows_read, rows_loaded,
                    "failed", str(exc)[:500])
        except Exception:
            warehouse_conn.rollback()
        return False


def main():
    parser = argparse.ArgumentParser(description="Retail extract-and-load pipeline")
    parser.add_argument("--full-refresh", action="store_true")
    parser.add_argument("--table", choices=sorted(TABLES), default=None)
    args = parser.parse_args()

    started = datetime.now(timezone.utc)
    log.info("Pipeline run started at %s", started.isoformat())
    source_conn = connect_with_retry(source_config(), "source (read-only)")
    warehouse_conn = connect_with_retry(warehouse_config(), "warehouse")
    try:
        ensure_warehouse_objects(warehouse_conn)
        tables = {args.table: TABLES[args.table]} if args.table else TABLES
        results = {
            table: run_table(source_conn, warehouse_conn, table, plan, args.full_refresh)
            for table, plan in tables.items()
        }
    finally:
        source_conn.close()
        warehouse_conn.close()
        log.info("Connections closed")

    failed = [t for t, ok in results.items() if not ok]
    if failed:
        log.error("Pipeline finished with failures: %s. Fix the cause and re-run; "
                  "watermarks for failed tables were not advanced.", failed)
        sys.exit(1)
    log.info("Pipeline finished successfully. Next step: dbt run && dbt test")


if __name__ == "__main__":
    main()

"""Extract from the source (shop schema, read-only) in chunks."""
from src.logger import get_logger

log = get_logger()


def extract_batches(source_conn, table: str, mode: str, watermark, chunk_size: int):
    """Yield (columns, rows) batches. Never loads a whole large table at once.

    Incremental tables read only rows changed since the watermark:
        WHERE updated_at > <last successful watermark>
    Full-load tables read everything (they are small reference tables).
    """
    if mode == "incremental" and watermark is not None:
        query = (f"SELECT * FROM shop.{table} WHERE updated_at > %s "
                 f"ORDER BY updated_at")
        params = (watermark,)
    else:
        query = f"SELECT * FROM shop.{table} ORDER BY updated_at"
        params = ()

    # Named (server-side) cursor so order_items streams in chunks.
    # Note: with a named cursor, cur.description is only populated
    # after the first fetch, so fetch first, then read the columns.
    with source_conn.cursor(name=f"extract_{table}") as cur:
        cur.itersize = chunk_size
        cur.execute(query, params)
        while True:
            rows = cur.fetchmany(chunk_size)
            if not rows:
                break
            columns = [d[0] for d in cur.description]
            log.info("Extracted batch of %d rows from shop.%s", len(rows), table)
            yield columns, rows

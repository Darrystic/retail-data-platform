"""Connection helpers with retries. Always close connections."""
import time

import psycopg2

from src.logger import get_logger

log = get_logger()


def connect_with_retry(config, label: str, attempts: int = 3, base_wait: float = 2.0):
    """Try to connect up to `attempts` times, waiting longer each time.

    Recovery story: a dropped connection or a brief pooler hiccup does not
    kill the run. A wrong password will still fail after the retries, the
    error is logged, and the watermark is left unchanged so a later run
    picks up exactly where this one stopped.
    """
    last_error = None
    for attempt in range(1, attempts + 1):
        try:
            conn = psycopg2.connect(**config.as_kwargs())
            log.info("Connected to %s (attempt %d)", label, attempt)
            return conn
        except psycopg2.OperationalError as exc:
            last_error = exc
            wait = base_wait * (2 ** (attempt - 1))
            log.warning("Connection to %s failed (attempt %d/%d): %s. Retrying in %.0fs",
                        label, attempt, attempts, exc, wait)
            if attempt < attempts:
                time.sleep(wait)
    raise RuntimeError(f"Could not connect to {label} after {attempts} attempts") from last_error

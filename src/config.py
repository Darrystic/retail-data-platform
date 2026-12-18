"""Configuration loaded from environment variables (.env)."""
import os
from dataclasses import dataclass

from dotenv import load_dotenv

load_dotenv()


@dataclass(frozen=True)
class DbConfig:
    host: str
    port: int
    dbname: str
    user: str
    password: str
    sslmode: str

    def as_kwargs(self):
        return {
            "host": self.host,
            "port": self.port,
            "dbname": self.dbname,
            "user": self.user,
            "password": self.password,
            "sslmode": self.sslmode,
            "connect_timeout": 15,
        }


def _load(prefix: str, default_sslmode: str) -> DbConfig:
    host = os.getenv(f"{prefix}_DB_HOST", "")
    # A local warehouse (localhost or a Unix socket directory) may have
    # no password; a remote source always must have one.
    is_local = host in ("localhost", "127.0.0.1") or host.startswith("/")
    required = ("HOST", "USER") if is_local else ("HOST", "USER", "PASSWORD")
    missing = [f"{prefix}_DB_{k}" for k in required
               if not os.getenv(f"{prefix}_DB_{k}")]
    if missing:
        raise RuntimeError(
            "Missing environment variables: " + ", ".join(missing)
            + ". Copy .env.example to .env and fill it in."
        )
    return DbConfig(
        host=host,
        port=int(os.getenv(f"{prefix}_DB_PORT", "5432")),
        dbname=os.getenv(f"{prefix}_DB_NAME", "postgres"),
        user=os.environ[f"{prefix}_DB_USER"],
        password=os.getenv(f"{prefix}_DB_PASSWORD", ""),
        sslmode=os.getenv(f"{prefix}_DB_SSLMODE",
                          "disable" if is_local else default_sslmode),
    )


def source_config() -> DbConfig:
    return _load("SOURCE", "require")


def warehouse_config() -> DbConfig:
    return _load("WAREHOUSE", "prefer")


# Table plan: full load for small reference tables, incremental (updated_at
# watermark) for large / fast-changing tables, per the capstone guide.
TABLES = {
    "categories": {"primary_key": "category_id", "mode": "full", "chunk_size": 5000},
    "products": {"primary_key": "product_id", "mode": "full", "chunk_size": 5000},
    "customers": {"primary_key": "customer_id", "mode": "incremental", "chunk_size": 5000},
    "addresses": {"primary_key": "address_id", "mode": "incremental", "chunk_size": 5000},
    "orders": {"primary_key": "order_id", "mode": "incremental", "chunk_size": 5000},
    "order_items": {"primary_key": "order_item_id", "mode": "incremental", "chunk_size": 10000},
    "payments": {"primary_key": "payment_id", "mode": "incremental", "chunk_size": 5000},
}

"""Unit tests that run without a database: python -m pytest tests/ -q
(or plain: python tests/test_pipeline_logic.py)"""
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent.parent))

# config.py imports dotenv; stub it if not installed in the test env
try:
    import dotenv  # noqa: F401
except ImportError:
    import types
    stub = types.ModuleType("dotenv")
    stub.load_dotenv = lambda *a, **k: None
    sys.modules["dotenv"] = stub

from src.config import TABLES


def test_all_seven_source_tables_present():
    assert set(TABLES) == {
        "categories", "customers", "addresses", "products",
        "orders", "order_items", "payments",
    }


def test_small_tables_full_load_large_tables_incremental():
    assert TABLES["categories"]["mode"] == "full"
    assert TABLES["products"]["mode"] == "full"
    for table in ("orders", "order_items", "payments"):
        assert TABLES[table]["mode"] == "incremental"


def test_every_table_has_primary_key_and_chunk_size():
    for plan in TABLES.values():
        assert plan["primary_key"].endswith("_id")
        assert plan["chunk_size"] > 0


if __name__ == "__main__":
    test_all_seven_source_tables_present()
    test_small_tables_full_load_large_tables_incremental()
    test_every_table_has_primary_key_and_chunk_size()
    print("All pipeline logic tests passed.")

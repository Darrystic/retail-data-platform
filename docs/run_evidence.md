# Run evidence (18 Dec 2026)

Real run against the instructor's Supabase source (read-only) into a
local PostgreSQL 16 warehouse (`retail_dw`).

## Pipeline run 1 (first load)
- categories: 8 rows loaded (full)
- products: 48 rows loaded (full)
- customers: 310 rows loaded (incremental, first load)
- addresses: 465 rows loaded
- orders: 1,500 rows loaded
- order_items: 3,651 rows loaded
- payments: 1,583 rows loaded
- Result: Pipeline finished successfully

## Pipeline run 2 (immediate re-run, proves incremental + idempotent)
- categories/products reloaded in full (8 and 48 rows, upserted, no duplicates)
- customers, addresses, orders, order_items, payments: 0 rows read,
  because nothing changed since the watermark
- Result: Pipeline finished successfully, no duplicate rows created

## Failure and recovery (real, during development)
The first attempt failed on every table with
`TypeError: 'NoneType' object is not iterable` because a server-side
cursor has no column description until the first fetch. The pipeline
logged each failure, recorded it in `staging.pipeline_run_log`, and did
not advance any watermark. After fixing `src/extract.py` to fetch before
reading the description, the re-run loaded everything cleanly. This is
the recovery behaviour the guide asks for: fix the cause, re-run, no
duplicates, no lost rows.

## dbt
- `dbt seed`: 1 seed loaded (state_region, 22 rows)
- `dbt run`: 11 models passed (7 staging views, dim_customer 310 rows,
  dim_product 48 rows, dim_date 320 rows, fact_order_items 3,646 rows)
- `dbt test`: 19 of 19 tests passed (unique, not_null, relationships,
  accepted_values)
- `dbt docs generate`: catalog and lineage generated; see
  `docs/lineage.png`

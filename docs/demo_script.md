# Demo script (5-10 minutes)

1. **The problem (30s):** retail data sits in a Supabase Postgres source
   (`shop` schema, 7 tables, 6,565 rows). Goal: a clean warehouse star
   schema that answers business questions.
2. **Architecture (1 min):** show the README diagram. Python extract/load
   into staging, dbt transforms into analytics star schema, SQL analysis
   on top. Python chosen over Airbyte for control over incremental logic.
3. **Extract/load (2 min):** run `python -m src.explore` (row counts and
   data-quality checks), then `python -m src.main`. Point out full load
   for small tables, watermark incremental for the rest, chunked
   order_items, upserts so re-runs never duplicate. Run it a second time
   live: incremental tables read 0 rows.
4. **Failure and recovery (1 min):** explain the real cursor bug, the
   logged failure, watermark not advancing, fix and clean re-run
   (`docs/run_evidence.md`).
5. **dbt (2 min):** `dbt seed`, `dbt run`, `dbt test` (19 tests pass),
   `dbt docs generate` and the lineage graph (`docs/lineage.png`).
   Explain the grain: one fact row per order item; dimensions customer,
   product, date; surrogate keys are MD5 hashes.
6. **Data quality (1 min):** the headline findings from
   `docs/data_quality.md`: status spelling variants, 5 products with no
   cost price, 15 customers with no email.
7. **Analysis (2 min):** walk the 5 questions in
   `sql/analysis_queries.sql` with results in
   `docs/analysis_results.md`: Oct 2026 revenue peak NGN9.47m, Smart
   Watch top product at NGN4.52m, 23 Gold customers producing 17.1% of
   revenue, pay-on-delivery highest payment success at 79.6%, and growth
   shifting from new to returning customers.

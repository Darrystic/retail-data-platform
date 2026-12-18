# Online Retail Data Platform

Capstone project: extract an online retailer's PostgreSQL source database
(Supabase, `shop` schema, read-only), load it into a separate warehouse,
and transform it into a clean star schema with dbt for analysis.

## Architecture

```mermaid
flowchart LR
    A[Source DB<br/>Supabase PostgreSQL<br/>schema: shop] -->|Python extract + load<br/>full + incremental| B[Warehouse<br/>staging schema<br/>raw copies]
    B -->|dbt staging models<br/>clean + standardise| C[dbt marts<br/>analytics schema<br/>star schema]
    C --> D[SQL analysis<br/>5 business questions]
```

Warehouse ERD, grain, and design decisions: [docs/warehouse_erd.md](docs/warehouse_erd.md)
Data quality report: [docs/data_quality.md](docs/data_quality.md)

## Extraction choice: Python (Option 1)

I chose Python over Airbyte because it gives full control over the
incremental logic, watermarking, chunking, logging, and retries, and the
whole pipeline runs from one command with no extra service to configure.
Airbyte would be the better choice if the company wanted a managed tool
that non-engineers could operate.

- Full load: `categories`, `products` (small reference tables)
- Incremental load on `updated_at` watermark: `customers`, `addresses`,
  `orders`, `order_items`, `payments`
- `order_items` is read in chunks of 10,000 with a server-side cursor
- Loads are idempotent upserts (`INSERT ... ON CONFLICT DO UPDATE`), so
  re-runs never create duplicates
- Connection failures retry 3 times with growing waits; a failed table
  does not advance its watermark, so re-running resumes safely
- Every run is logged to `logs/pipeline.log` and recorded in
  `staging.pipeline_run_log` (rows read/loaded, status, error)

## Setup

```bash
git clone <your-repo-url>
cd retail-data-platform
python -m venv .venv
# Windows: .venv\Scripts\activate     macOS/Linux: source .venv/bin/activate
pip install -r requirements.txt
cp .env.example .env        # fill in source + warehouse credentials
cp dbt_project/profiles.yml.example dbt_project/profiles.yml
```

Credentials live only in `.env` (git-ignored). Use the instructor's
**session pooler** host (port 5432) and the read-only user they gave you
for the source. Never commit `.env` or `profiles.yml`.

## How to run

```bash
# 1. Explore the source first (row counts, data-quality checks)
python -m src.explore

# 2. Extract and load into staging
python -m src.main                  # incremental where possible
python -m src.main --full-refresh   # reload everything
python -m src.main --table orders   # one table (recovery)

# 3. Transform and test with dbt
cd dbt_project
dbt seed
dbt run
dbt test
dbt docs generate   # screenshot the lineage graph for the submission
```

Then run the five queries in `sql/analysis_queries.sql` against the
`analytics` schema.

## What happens when a run fails

Example: wrong warehouse password. The connection retries 3 times, the
error is written to `logs/pipeline.log`, the table is recorded as
`failed` in `staging.pipeline_run_log`, and its watermark stays where it
was. Fix the password in `.env` and re-run `python -m src.main` — upserts
mean already-loaded rows are updated in place, not duplicated, and
incremental tables pick up from the last successful watermark.

## Project structure

```
retail-data-platform/
├── README.md
├── .env.example / .gitignore / requirements.txt
├── docs/            warehouse_erd.md, data_quality.md, run_evidence.md,
│                    analysis_results.md, demo_script.md, lineage.png
├── sql/             warehouse_ddl.sql, analysis_queries.sql
├── src/             config, db, extract, load, logger, main, explore
├── dbt_project/     sources, staging models, marts, seed, tests
└── tests/           unit tests for the table plan
```

## Status / honesty note

Run for real on 18 Dec 2026 against the instructor's source into a local
PostgreSQL warehouse. Loaded: categories 8, products 48, customers 310,
addresses 465, orders 1,500, order_items 3,651, payments 1,583. A second
run read 0 incremental rows, proving watermarking and idempotent upserts.
dbt: 11 models built, 19 of 19 tests passed, docs and lineage generated
(`docs/lineage.png`). Analysis results: `docs/analysis_results.md`.
Run evidence and the failure/recovery story: `docs/run_evidence.md`.

Help received, as the guide asks: this project was built with AI
assistance (Muse) for code structure, debugging, and write-up, and I
reviewed and ran it against the real source. Before submitting, make
sure you can explain every part yourself in the demo.

-- Warehouse DDL: staging (raw copies) + pipeline bookkeeping.
-- Analytics star-schema tables are built by dbt (dbt_project/models/marts).
-- This file is idempotent: safe to run before every pipeline run.

CREATE SCHEMA IF NOT EXISTS staging;
CREATE SCHEMA IF NOT EXISTS analytics;

CREATE TABLE IF NOT EXISTS staging.categories (
    category_id   integer PRIMARY KEY,
    category_name text,
    description   text,
    created_at    timestamptz,
    updated_at    timestamptz,
    _loaded_at    timestamptz NOT NULL DEFAULT now()
);

CREATE TABLE IF NOT EXISTS staging.customers (
    customer_id bigint PRIMARY KEY,
    first_name  text,
    last_name   text,
    email       text,
    phone       text,
    signup_date date,
    is_active   boolean,
    created_at  timestamptz,
    updated_at  timestamptz,
    _loaded_at  timestamptz NOT NULL DEFAULT now()
);

CREATE TABLE IF NOT EXISTS staging.addresses (
    address_id   bigint PRIMARY KEY,
    customer_id  bigint,
    address_type text,
    address_line text,
    city         text,
    state        text,
    country      text,
    postal_code  text,
    is_default   boolean,
    created_at   timestamptz,
    updated_at   timestamptz,
    _loaded_at   timestamptz NOT NULL DEFAULT now()
);

CREATE TABLE IF NOT EXISTS staging.products (
    product_id   bigint PRIMARY KEY,
    category_id  integer,
    sku          text,
    product_name text,
    unit_price   numeric,
    cost_price   numeric,
    is_active    boolean,
    created_at   timestamptz,
    updated_at   timestamptz,
    _loaded_at   timestamptz NOT NULL DEFAULT now()
);

CREATE TABLE IF NOT EXISTS staging.orders (
    order_id            bigint PRIMARY KEY,
    customer_id         bigint,
    shipping_address_id bigint,
    order_date          timestamptz,
    status              text,
    total_amount        numeric,
    created_at          timestamptz,
    updated_at          timestamptz,
    _loaded_at          timestamptz NOT NULL DEFAULT now()
);

CREATE TABLE IF NOT EXISTS staging.order_items (
    order_item_id bigint PRIMARY KEY,
    order_id      bigint,
    product_id    bigint,
    quantity      integer,
    unit_price    numeric,
    discount_pct  numeric,
    created_at    timestamptz,
    updated_at    timestamptz,
    _loaded_at    timestamptz NOT NULL DEFAULT now()
);

CREATE TABLE IF NOT EXISTS staging.payments (
    payment_id     bigint PRIMARY KEY,
    order_id       bigint,
    payment_method text,
    payment_status text,
    amount         numeric,
    transaction_ref text,
    paid_at        timestamptz,
    created_at     timestamptz,
    updated_at     timestamptz,
    _loaded_at     timestamptz NOT NULL DEFAULT now()
);

-- One row per incremental table: how far the last successful load got.
CREATE TABLE IF NOT EXISTS staging.pipeline_watermarks (
    table_name     text PRIMARY KEY,
    last_watermark timestamptz,
    last_run_at    timestamptz,
    rows_loaded    bigint
);

-- One row per table per run: the run record the guide asks for.
CREATE TABLE IF NOT EXISTS staging.pipeline_run_log (
    run_id       bigserial PRIMARY KEY,
    table_name   text NOT NULL,
    mode         text NOT NULL,
    started_at   timestamptz NOT NULL DEFAULT now(),
    finished_at  timestamptz,
    rows_read    bigint,
    rows_loaded  bigint,
    status       text,
    error_message text
);

# Warehouse ERD (star schema)

**Grain:** one row in `fact_order_items` = **one order item** — one product
line on one order. Order-level facts (customer, date, status) repeat across
the lines of the same order; measures (quantity, revenue, cost) belong to
the line, so they add up correctly.

**Design decision:** order status is kept on the fact table as a plain
attribute instead of a dimension, because analysts filter on it in almost
every query and it has only a few values. Customer city/state come from the
customer's default address; if a customer moves, the dimension shows the
latest address (history / SCD Type 2 is listed as a stretch goal).

```mermaid
erDiagram
    DIM_CUSTOMER ||--o{ FACT_ORDER_ITEMS : "customer_key"
    DIM_PRODUCT  ||--o{ FACT_ORDER_ITEMS : "product_key"
    DIM_DATE     ||--o{ FACT_ORDER_ITEMS : "date_key"

    FACT_ORDER_ITEMS {
        bigint order_item_id PK
        bigint order_id
        text customer_key FK
        text product_key FK
        int date_key FK
        timestamptz order_date
        text order_status
        int quantity
        numeric unit_price
        numeric discount_pct
        numeric gross_amount
        numeric discount_amount
        numeric net_revenue
        numeric total_cost
    }
    DIM_CUSTOMER {
        text customer_key PK
        bigint customer_id
        text first_name
        text last_name
        text email
        date signup_date
        boolean is_active
        text city
        text state
        text country
        text region
    }
    DIM_PRODUCT {
        text product_key PK
        bigint product_id
        text sku
        text product_name
        int category_id
        text category_name
        numeric unit_price
        numeric cost_price
        boolean is_active
    }
    DIM_DATE {
        int date_key PK
        date date_day
        int year
        int quarter
        int month
        text month_name
        int day_of_month
        int day_of_week
        boolean is_weekend
    }
```

Layers: `staging` holds raw copies of the seven source tables plus the
dbt staging views (`stg_*`) that clean them; `analytics` holds the star
schema above. Surrogate keys are MD5 hashes of the natural IDs.

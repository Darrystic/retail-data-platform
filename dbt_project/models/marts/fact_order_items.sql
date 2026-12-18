{{ config(materialized='incremental', unique_key='order_item_id') }}

-- Grain: ONE ROW PER ORDER ITEM (one product line on one order).
-- Incremental: later runs merge only items changed since the last run.
select
    oi.order_item_id,
    oi.order_id,
    md5(o.customer_id::text) as customer_key,
    md5(oi.product_id::text) as product_key,
    to_char(o.order_date, 'YYYYMMDD')::integer as date_key,
    o.order_date,
    o.status as order_status,
    oi.quantity,
    oi.unit_price,
    oi.discount_pct,
    oi.quantity * oi.unit_price as gross_amount,
    oi.quantity * oi.unit_price * oi.discount_pct / 100.0 as discount_amount,
    oi.quantity * oi.unit_price * (1 - oi.discount_pct / 100.0) as net_revenue,
    oi.quantity * coalesce(p.cost_price, 0) as total_cost,
    oi.updated_at
from {{ ref('stg_order_items') }} oi
join {{ ref('stg_orders') }} o on o.order_id = oi.order_id
left join {{ ref('stg_products') }} p on p.product_id = oi.product_id

{% if is_incremental() %}
where oi.updated_at > (select coalesce(max(updated_at), '1900-01-01') from {{ this }})
{% endif %}

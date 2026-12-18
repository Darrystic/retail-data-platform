-- Invalid lines (quantity <= 0, negative price, discount outside 0-100)
-- are excluded here and counted in the data quality report.
with deduped as (
    select *, row_number() over (partition by order_item_id order by updated_at desc) as rn
    from {{ source('staging', 'order_items') }}
)
select
    order_item_id, order_id, product_id, quantity, unit_price,
    coalesce(discount_pct, 0) as discount_pct,
    created_at, updated_at
from deduped
where rn = 1
  and quantity > 0
  and unit_price >= 0
  and coalesce(discount_pct, 0) between 0 and 100

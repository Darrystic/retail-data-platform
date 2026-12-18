with deduped as (
    select *, row_number() over (partition by product_id order by updated_at desc) as rn
    from {{ source('staging', 'products') }}
)
select
    product_id, category_id,
    upper(nullif(btrim(sku), '')) as sku,
    nullif(btrim(product_name), '') as product_name,
    unit_price, cost_price, is_active, created_at, updated_at,
    (unit_price >= 0 and cost_price >= 0) as is_price_valid
from deduped where rn = 1

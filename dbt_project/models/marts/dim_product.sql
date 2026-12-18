-- One row per product, with its category. Products with missing cost
-- price are kept (5 in the source) so fact rows still join; their
-- margin is unknown, which the data quality report calls out.
select
    md5(p.product_id::text) as product_key,
    p.product_id,
    p.sku,
    p.product_name,
    p.category_id,
    c.category_name,
    p.unit_price,
    p.cost_price,
    p.is_active
from {{ ref('stg_products') }} p
left join {{ ref('stg_categories') }} c on c.category_id = p.category_id

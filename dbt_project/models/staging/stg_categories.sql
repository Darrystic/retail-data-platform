-- Clean categories: trim text, keep latest row per category.
with deduped as (
    select *, row_number() over (partition by category_id order by updated_at desc) as rn
    from {{ source('staging', 'categories') }}
)
select
    category_id,
    nullif(btrim(category_name), '') as category_name,
    nullif(btrim(description), '') as description,
    created_at, updated_at
from deduped where rn = 1

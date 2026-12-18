-- Clean orders: standardise status text.
-- Source contains 'completed', 'Completed' and 'COMPLETE' for the same
-- state (found by src/explore.py), so map them to one value.
with deduped as (
    select *, row_number() over (partition by order_id order by updated_at desc) as rn
    from {{ source('staging', 'orders') }}
)
select
    order_id, customer_id, shipping_address_id, order_date,
    case lower(nullif(btrim(status), ''))
        when 'complete' then 'completed'
        else lower(nullif(btrim(status), ''))
    end as status,
    total_amount, created_at, updated_at
from deduped where rn = 1

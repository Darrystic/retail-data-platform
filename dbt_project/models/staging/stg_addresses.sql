with deduped as (
    select *, row_number() over (partition by address_id order by updated_at desc) as rn
    from {{ source('staging', 'addresses') }}
)
select
    address_id, customer_id,
    lower(nullif(btrim(address_type), '')) as address_type,
    nullif(btrim(address_line), '') as address_line,
    nullif(btrim(city), '') as city,
    nullif(btrim(state), '') as state,
    nullif(btrim(country), '') as country,
    nullif(btrim(postal_code), '') as postal_code,
    is_default, created_at, updated_at
from deduped where rn = 1

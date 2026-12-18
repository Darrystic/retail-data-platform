-- Clean customers: trim names, standardise email to lower case.
with deduped as (
    select *, row_number() over (partition by customer_id order by updated_at desc) as rn
    from {{ source('staging', 'customers') }}
)
select
    customer_id,
    nullif(btrim(first_name), '') as first_name,
    nullif(btrim(last_name), '') as last_name,
    lower(nullif(btrim(email), '')) as email,
    nullif(btrim(phone), '') as phone,
    signup_date, is_active, created_at, updated_at
from deduped where rn = 1

-- One row per customer, with their default address and region.
with default_address as (
    select distinct on (customer_id)
        customer_id, city, state, country
    from {{ ref('stg_addresses') }}
    order by customer_id, is_default desc nulls last, updated_at desc
)
select
    md5(c.customer_id::text) as customer_key,
    c.customer_id,
    c.first_name,
    c.last_name,
    c.email,
    c.signup_date,
    c.is_active,
    a.city,
    coalesce(a.state, 'Unknown') as state,
    a.country,
    coalesce(r.region, 'Unknown') as region
from {{ ref('stg_customers') }} c
left join default_address a on a.customer_id = c.customer_id
left join {{ ref('state_region') }} r on r.state = a.state

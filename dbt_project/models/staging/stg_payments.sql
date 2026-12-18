with deduped as (
    select *, row_number() over (partition by payment_id order by updated_at desc) as rn
    from {{ source('staging', 'payments') }}
)
select
    payment_id, order_id,
    lower(nullif(btrim(payment_method), '')) as payment_method,
    lower(nullif(btrim(payment_status), '')) as payment_status,
    amount, transaction_ref, paid_at, created_at, updated_at
from deduped where rn = 1

-- One row per calendar day covered by the orders.
with bounds as (
    select min(order_date)::date as start_date, max(order_date)::date as end_date
    from {{ ref('stg_orders') }}
),
days as (
    select generate_series(start_date, end_date, interval '1 day')::date as date_day
    from bounds
)
select
    to_char(date_day, 'YYYYMMDD')::integer as date_key,
    date_day,
    extract(year from date_day)::integer as year,
    extract(quarter from date_day)::integer as quarter,
    extract(month from date_day)::integer as month,
    to_char(date_day, 'Month') as month_name,
    extract(day from date_day)::integer as day_of_month,
    extract(isodow from date_day)::integer as day_of_week,
    to_char(date_day, 'Day') as day_name,
    extract(isodow from date_day) in (6, 7) as is_weekend
from days

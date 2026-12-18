-- Part E: SQL analysis on the analytics (star schema) tables.
-- Run on 18 Dec 2026 against the real source data. Full outputs are in
-- docs/analysis_results.md. Revenue excludes cancelled and refunded
-- orders. Amounts are in naira, as stored in the source.

-- Q1. Monthly revenue vs previous month (CTE + LAG)
-- Interpretation: revenue grew from about NGN3.4m in Feb 2026 to a peak of NGN9.47m in Oct, then fell 28% in Nov. Jan (from 28 Jan) and Dec (to 13 Dec) are partial months, so their low totals are not a collapse.
WITH monthly AS (
    SELECT date_trunc('month', order_date)::date AS month,
           sum(net_revenue) AS revenue
    FROM analytics.fact_order_items
    WHERE order_status NOT IN ('cancelled', 'refunded')
    GROUP BY 1
)
SELECT month, revenue,
       lag(revenue) OVER (ORDER BY month) AS prev_month_revenue,
       revenue - lag(revenue) OVER (ORDER BY month) AS change_amount,
       round(100.0 * (revenue - lag(revenue) OVER (ORDER BY month))
             / nullif(lag(revenue) OVER (ORDER BY month), 0), 2) AS change_pct
FROM monthly ORDER BY month;

-- Q2. Top 5 products by revenue within each category (window ranking)
-- Interpretation: Electronics dominates, led by Smart Watch at NGN4.52m, more than double the top product in most other categories. Books and Stationery is the weakest category, with its best seller at NGN0.61m.
WITH product_revenue AS (
    SELECT p.category_name, p.product_name, sum(f.net_revenue) AS revenue,
           rank() OVER (PARTITION BY p.category_name
                        ORDER BY sum(f.net_revenue) DESC) AS rnk
    FROM analytics.fact_order_items f
    JOIN analytics.dim_product p ON p.product_key = f.product_key
    WHERE f.order_status NOT IN ('cancelled', 'refunded')
    GROUP BY p.category_name, p.product_name
)
SELECT * FROM product_revenue WHERE rnk <= 5
ORDER BY category_name, rnk;

-- Q3. Customer lifetime value and tier (CASE)
-- Interpretation: 23 Gold customers (7.5% of 308 buyers) produced 17.1% of revenue, so value is spread out rather than dependent on a few whales. Top customer Halima Salami spent NGN691,425 over 10 orders.
WITH clv AS (
    SELECT c.customer_id, c.first_name, c.last_name,
           count(DISTINCT f.order_id) AS orders,
           sum(f.net_revenue) AS lifetime_value
    FROM analytics.fact_order_items f
    JOIN analytics.dim_customer c ON c.customer_key = f.customer_key
    WHERE f.order_status NOT IN ('cancelled', 'refunded')
    GROUP BY c.customer_id, c.first_name, c.last_name
)
SELECT *,
       CASE WHEN lifetime_value >= 400000 THEN 'Gold'
            WHEN lifetime_value >= 200000 THEN 'Silver'
            ELSE 'Bronze' END AS tier
FROM clv ORDER BY lifetime_value DESC;
-- Thresholds set from the actual distribution: median lifetime value is
-- about NGN189k and the 90th percentile about NGN376k, so Gold at NGN400k
-- is roughly the top decile and Silver at NGN200k is above-median.

-- Q4. Payment success rate by payment method
-- Payments live in staging (cleaned by dbt as staging.stg_payments).
-- Interpretation: pay on delivery succeeds most often at 79.6% and card
-- least at 75.3%, a gap of only 4.3 points, so no method is broken but
-- about 1 in 4 attempts fails or stays pending on every method.
SELECT payment_method,
       count(*) AS attempts,
       count(*) FILTER (WHERE payment_status IN ('success', 'successful', 'completed', 'paid')) AS successful,
       round(100.0 * count(*) FILTER (WHERE payment_status IN ('success', 'successful', 'completed', 'paid'))
             / count(*), 2) AS success_rate_pct
FROM staging.stg_payments
GROUP BY payment_method ORDER BY success_rate_pct DESC;

-- Q5. New vs returning customers each month
-- Interpretation: growth shifted from new customers early in the year (52 new in Feb) to repeat buyers later (97 returning vs 18 new in Oct), so retention, not acquisition, drove the Oct revenue peak.
WITH first_order AS (
    SELECT customer_key, min(date_trunc('month', order_date)) AS first_month
    FROM analytics.fact_order_items
    WHERE order_status NOT IN ('cancelled', 'refunded')
    GROUP BY customer_key
),
monthly_customers AS (
    SELECT DISTINCT date_trunc('month', f.order_date)::date AS month,
           f.customer_key, fo.first_month
    FROM analytics.fact_order_items f
    JOIN first_order fo ON fo.customer_key = f.customer_key
    WHERE f.order_status NOT IN ('cancelled', 'refunded')
)
SELECT month,
       count(*) FILTER (WHERE first_month = month) AS new_customers,
       count(*) FILTER (WHERE first_month < month) AS returning_customers
FROM monthly_customers GROUP BY month ORDER BY month;

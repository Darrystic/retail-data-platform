# Data Quality Report

Generated from the real source on 18 Dec 2026 with `python -m src.explore`
(raw output: `docs/data_quality_findings.md`) plus checks against the
loaded staging tables. Source row counts: categories 8, products 48,
customers 310, addresses 465, orders 1,500, order_items 3,651,
payments 1,583 (6,565 rows total).

| Problem | Found | How the pipeline handles it |
| --- | --- | --- |
| Duplicate rows for the same primary key | 0 in customers, orders, order_items | Pipeline upserts on the primary key; dbt staging keeps the latest row per key (`row_number()` on `updated_at`) |
| Inconsistent order status text | 'completed' 822, 'Completed' 69, 'COMPLETE' 68 for the same state, alongside shipped 153, processing 126, cancelled 118, pending 85, refunded 59 | `stg_orders` lower-cases status and maps 'complete' to 'completed', giving 6 clean values enforced by an `accepted_values` test |
| Missing customer email | 15 of 310 customers (4.8%) | Kept as NULL; no `not_null` test on email, because the gap is real and should be reported, not hidden or faked |
| Missing customer phone | 12 of 310 | Kept as NULL in `dim_customer` |
| Duplicate customer emails | 10 email addresses used by more than one customer | Email standardised to lower case so duplicates are detectable; customers are not merged automatically, because shared family emails are possible |
| Orders whose customer does not exist | 0 | `relationships` test from fact to `dim_customer` passes and would flag orphans if they appeared |
| Order items with quantity <= 0 | 5 of 3,651 | Excluded in `stg_order_items`, which is why the fact table has 3,646 rows |
| Products with missing cost price | 5 of 48 (Desk Organizer, USB Flash Drive, Sunglasses, Vegetable Oil 3L, Yoga Mat) | Kept in `dim_product` so their 358 order items still join and count toward revenue; margin for these products is unknown |
| Negative prices or costs | 0 | Flagged `is_price_valid` in `stg_products` |
| Discount percent outside 0-100 | 0 | Excluded in `stg_order_items`; missing discount treated as 0 |
| Payments with amount <= 0 | 0 | Counted here; payment success rate (Q4) can be read at face value |
| Order total does not match sum of items | 7 of 1,500 orders differ by more than NGN1 | Revenue analysis uses item-level `net_revenue`, not the order total, so these mismatches do not distort results |
| Payment values | Methods: bank_transfer, ussd, pay_on_delivery, wallet, card. Statuses: successful 1,222, failed 217, pending 85, refunded 59 | Already consistent lower-case; Q4 counts 'successful' as success |

## Biggest problems found

The worst problem is inconsistent order status text: 137 orders (9.1%)
spelled 'completed' as 'Completed' or 'COMPLETE'. Left uncleaned, any
revenue filter on status would silently drop or misclassify them, so
standardising status in staging is the single most important cleaning
step. Second, 5 products have no cost price, so profit margin cannot be
calculated for 358 order items even though their revenue is fine.
Third, 15 customers have no email and 10 emails are duplicated, which
limits customer contact and deduplication. The good news: primary keys
are clean, there are no orphan orders, and no negative prices or
payments.

# Intermediate SQL — 50 challenges

**Database:** `datahive` · **Schema:** `public` · **Engine:** PostgreSQL  

Each item: **goal**, **tables**, **skills**. Write one query (CTEs allowed) unless noted.

---

### I-01 · Active customers by city
List `city`, count of customers with `status = 'active'`, ordered by count descending.  
**Tables:** `ecom_customer_tbl` · **Skills:** `GROUP BY`, `ORDER BY`, filter

### I-02 · Category catalog mix
For each `category`, show product count and average `price` (2 decimals).  
**Tables:** `ecom_products_tbl` · **Skills:** `AVG`, `ROUND`

### I-03 · Brand margin snapshot
Per `brand`, compute `avg(price - cost)` as `avg_unit_margin`, only brands with ≥ 100 products.  
**Tables:** `ecom_products_tbl` · **Skills:** `HAVING`

### I-04 · Low-stock actives
Return `product_id`, `product_name`, `category`, `stock_qty` where `status = 'active'` and `stock_qty < 50`.  
**Tables:** `ecom_products_tbl` · **Skills:** multi-predicate `WHERE`

### I-05 · Signups in a year window
Count customers who signed up between `2020-01-01` and `2024-12-31` inclusive, by year of `signup_date`.  
**Tables:** `ecom_customer_tbl` · **Skills:** `EXTRACT` / `DATE_TRUNC`

### I-06 · Orders vs line items
Show total distinct `order_id` and total `buy_id` (line items) in purchases.  
**Tables:** `ecom_buy_products_tbl` · **Skills:** `COUNT(DISTINCT …)`

### I-07 · Payment method mix
Share of line items by `payment_method` as percent of all buys (2 decimals), summing to ~100.  
**Tables:** `ecom_buy_products_tbl` · **Skills:** window or subquery totals

### I-08 · Completed GMV by category
Sum `line_total` for `order_status = 'completed'`, grouped by product `category`.  
**Tables:** `ecom_buy_products_tbl`, `ecom_products_tbl` · **Skills:** `INNER JOIN`, aggregate

### I-09 · Top 20 customers by spend
Customers with highest completed `line_total` sum; return `customer_id`, `full_name`, `gmv`.  
**Tables:** buys, customers · **Skills:** `JOIN`, `LIMIT` / `FETCH`

### I-10 · Customers with no purchases
List customers who never appear in `ecom_buy_products_tbl`.  
**Tables:** customers, buys · **Skills:** `NOT EXISTS` or `LEFT JOIN … IS NULL`

### I-11 · Products never sold
Products with zero rows in buys.  
**Tables:** products, buys · **Skills:** anti-join

### I-12 · Multi-line orders
Find `order_id` values that have more than 1 line item; show `order_id`, `line_count`.  
**Tables:** buys · **Skills:** `GROUP BY` + `HAVING`

### I-13 · Order header rollup
For each `order_id`, show `customer_id` (assume consistent), `order_date` (min), line count, and order `line_total` sum.  
**Tables:** buys · **Skills:** multi-aggregate

### I-14 · CASE status buckets
Bucket buys into `good` (`completed`/`shipped`), `bad` (`cancelled`/`refunded`), `other`; count each.  
**Tables:** buys · **Skills:** `CASE`

### I-15 · Quantity bands
Classify line `quantity` as `1`, `2-3`, `4+` and count lines per band.  
**Tables:** buys · **Skills:** searched `CASE`

### I-16 · City × payment heatmap counts
Count completed lines by `city` and `payment_method`.  
**Tables:** customers, buys · **Skills:** two-dimension group

### I-17 · Return rate by reason
Count returns by `reason`, ordered by count desc.  
**Tables:** returns · **Skills:** grouping

### I-18 · Returns joined to product category
Returns count by product `category`.  
**Tables:** returns, products · **Skills:** join + group

### I-19 · Buyers who also returned
Distinct customers who have at least one buy and at least one return.  
**Tables:** buys, returns · **Skills:** `INTERSECT` or semi-joins

### I-20 · Return quantity vs buy quantity
For returned `buy_id`s, compare buy `quantity` vs return `quantity`; flag rows where return qty > buy qty.  
**Tables:** returns, buys · **Skills:** join + comparison

### I-21 · Warranty length distribution
Count warranties by `warranty_months`.  
**Tables:** warranty · **Skills:** group

### I-22 · Active warranties as-of today
Warranties with `status = 'active'` and `end_date >= CURRENT_DATE` (or use `DATE '2026-12-13'` if you freeze “today”).  
**Tables:** warranty · **Skills:** date filter

### I-23 · Warranty coverage after purchase
Join warranty to buy; compute days between `order_date` and `start_date`. Summarize min/avg/max days.  
**Tables:** warranty, buys · **Skills:** date arithmetic

### I-24 · Product complaints by type
Count product complaints by `complaint_type` and `status`.  
**Tables:** product complaints · **Skills:** 2-col group

### I-25 · Open escalations
List open or escalated product complaints with customer email and product name.  
**Tables:** complaints, customers, products · **Skills:** multi-join

### I-26 · Service complaints without a purchase
Count service complaints where `buy_id IS NULL`.  
**Tables:** service complaints · **Skills:** `NULL` filter

### I-27 · Service vs product complaint volume
Union-all both complaint sources into one result with a `source` column and total counts per source.  
**Tables:** both complaint tables · **Skills:** `UNION ALL`

### I-28 · Offer type mix
Count offers by `discount_type` and `status`.  
**Tables:** offers · **Skills:** group

### I-29 · Effective discount amount
For each offer, compute a single `effective_discount` number: use `discount_amount` when type is `amount`, else `discount_pct` (keep units clear with a second column `unit`).  
**Tables:** offers · **Skills:** `CASE`

### I-30 · Products with active offers
Distinct products that have at least one `status = 'active'` offer.  
**Tables:** offers, products · **Skills:** semi-join

### I-31 · Overlapping offer windows (same product)
Find product_ids that have more than one offer whose date ranges overlap (simple version: count offers per product where `status IN ('active','scheduled')` > 1 first; optional stretch: true overlap).  
**Tables:** offers · **Skills:** self-join or group

### I-32 · COALESCE address display
Build `display_address` = `address_line1` plus optional `', ' || address_line2` when line2 is present.  
**Tables:** customers · **Skills:** `COALESCE` / conditional concat

### I-33 · FILTER clause aggregates
One query: count buys overall, count completed, count cancelled — using `COUNT(*) FILTER (WHERE …)`.  
**Tables:** buys · **Skills:** `FILTER`

### I-34 · Subquery in SELECT
For each category, show product count and the global average product price as a column.  
**Tables:** products · **Skills:** scalar subquery

### I-35 · Correlated subquery
Products whose `price` is above the average price of their own `category`.  
**Tables:** products · **Skills:** correlated subquery

### I-36 · CTE basics
Using a CTE of completed buys, join to products and list top 10 categories by GMV.  
**Tables:** buys, products · **Skills:** `WITH`

### I-37 · ROW_NUMBER first purchase
For each customer, the earliest `order_date` buy line (`ROW_NUMBER` partition by customer).  
**Tables:** buys · **Skills:** window `ROW_NUMBER`

### I-38 · RANK within category
Rank products by `price` desc within `category`; return rank ≤ 5.  
**Tables:** products · **Skills:** `RANK` / `DENSE_RANK`

### I-39 · Running total spend
For one customer_id (pick any with many rows), show buys in date order with running sum of `line_total`.  
**Tables:** buys · **Skills:** window `SUM … OVER (ORDER BY …)`

### I-40 · LAG repeat gap
Per customer, order their distinct order dates and compute days since previous order (`LAG`). Summarize average gap.  
**Tables:** buys · **Skills:** `LAG`, date diff

### I-41 · NTILE spend quartiles
Assign completed-GMV customers into 4 quartiles with `NTILE(4)`. Count customers per quartile.  
**Tables:** buys · **Skills:** `NTILE`

### I-42 · DISTINCT ON latest buy
Postgres `DISTINCT ON (customer_id)` to get each customer’s latest `order_date` line.  
**Tables:** buys · **Skills:** `DISTINCT ON`

### I-43 · IN-list categories
Total stock for categories `mobile`, `laptop`, `TV`.  
**Tables:** products · **Skills:** `IN`

### I-44 · BETWEEN date sales
Completed GMV with `order_date BETWEEN DATE '2023-01-01' AND DATE '2023-12-31'`.  
**Tables:** buys · **Skills:** `BETWEEN`

### I-45 · LIKE / ILIKE search
Find products whose `product_name` contains `SKU 1` (case-insensitive). Limit 50.  
**Tables:** products · **Skills:** `ILIKE`

### I-46 · Self-join same order
Pairs of different `buy_id` that share the same `order_id` (list `order_id`, `buy_id_a`, `buy_id_b` with `a < b`). Limit output sensibly.  
**Tables:** buys · **Skills:** self-join

### I-47 · Triple join return story
Return_id with customer name, product category, and original `unit_price`.  
**Tables:** returns, customers, products, buys · **Skills:** 3–4 table join

### I-48 · Conditional aggregation pivot
Per `state`, columns: `active_customers`, `churned_customers` using `SUM(CASE WHEN …)`.  
**Tables:** customers · **Skills:** pivot via `CASE`

### I-49 · Data quality — orphan check
Verify no buy `customer_id` missing from customers (should be 0 with FKs). Write the anti-join audit query anyway.  
**Tables:** buys, customers · **Skills:** integrity audit

### I-50 · Executive one-pager CTE
Single query with CTEs producing one row: `#customers`, `#products`, `#buy_lines`, `#returns`, `#open_product_complaints`, `completed_gmv`.  
**Tables:** several · **Skills:** multi-CTE summary

---

## Suggested practice order

`I-01→I-09` aggregates/joins → `I-10→I-20` anti-joins/returns → `I-21→I-30` warranty/complaints/offers → `I-31→I-42` windows/CTEs → `I-43→I-50` patterns & synthesis.

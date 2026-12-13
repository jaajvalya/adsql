# Intermediate SQL — 50 challenges
**Database:** `datahive` · **Schema:** `public` · **Engine:** PostgreSQL  
Each challenge includes a **Description** (business context), **Question** (detailed ask), **Prompt** (exact deliverable), **Tables**, and **Skills**.
Write one set-based query (CTEs allowed) unless noted. Freeze “today” as `DATE '2026-12-13'` when an as-of date is needed.

---

### I-01 · Active customers by city
**Description:** Build a city-level headcount of currently active shoppers so ops can see where engagement is concentrated.  
**Question:** Build a city-level headcount of currently active shoppers so ops can see where engagement is concentrated. Specifically: Return one row per city with columns: city, active_customers. Include only customers where status = 'active'. Sort by active_customers descending, then city ascending for ties. Do not include inactive/churned/suspended.  
**Prompt:** Return one row per city with columns: city, active_customers. Include only customers where status = 'active'. Sort by active_customers descending, then city ascending for ties. Do not include inactive/churned/suspended.  
**Tables:** `ecom_customer_tbl`  
**Skills:** GROUP BY, ORDER BY, WHERE

### I-02 · Category catalog mix
**Description:** Summarize how large and how expensive each catalog category is.  
**Question:** Summarize how large and how expensive each catalog category is. Specifically: Return category, product_count, avg_price. Round avg_price to 2 decimal places. Include every category present in the table. Order by product_count descending.  
**Prompt:** Return category, product_count, avg_price. Round avg_price to 2 decimal places. Include every category present in the table. Order by product_count descending.  
**Tables:** `ecom_products_tbl`  
**Skills:** AVG, ROUND, GROUP BY

### I-03 · Brand margin snapshot
**Description:** Find brands with meaningful catalog size and measure average unit margin (price − cost).  
**Question:** Find brands with meaningful catalog size and measure average unit margin (price − cost). Specifically: Return brand, product_count, avg_unit_margin. Compute avg(price - cost) as avg_unit_margin (2 decimals). Keep only brands with product_count >= 100. Order by avg_unit_margin descending.  
**Prompt:** Return brand, product_count, avg_unit_margin. Compute avg(price - cost) as avg_unit_margin (2 decimals). Keep only brands with product_count >= 100. Order by avg_unit_margin descending.  
**Tables:** `ecom_products_tbl`  
**Skills:** HAVING, arithmetic expression

### I-04 · Low-stock actives
**Description:** Produce a replenishment shortlist: sellable products that are nearly out of stock.  
**Question:** Produce a replenishment shortlist: sellable products that are nearly out of stock. Specifically: Return product_id, product_name, category, stock_qty for rows with status = 'active' AND stock_qty < 50. Order by stock_qty ascending, then product_id.  
**Prompt:** Return product_id, product_name, category, stock_qty for rows with status = 'active' AND stock_qty < 50. Order by stock_qty ascending, then product_id.  
**Tables:** `ecom_products_tbl`  
**Skills:** multi-predicate WHERE

### I-05 · Signups in a year window
**Description:** Measure acquisition by calendar year inside a fixed window.  
**Question:** Measure acquisition by calendar year inside a fixed window. Specifically: Filter signup_date between 2020-01-01 and 2024-12-31 inclusive. Return signup_year, customer_count. Derive year with EXTRACT(YEAR FROM signup_date) or date_trunc. Order by signup_year.  
**Prompt:** Filter signup_date between 2020-01-01 and 2024-12-31 inclusive. Return signup_year, customer_count. Derive year with EXTRACT(YEAR FROM signup_date) or date_trunc. Order by signup_year.  
**Tables:** `ecom_customer_tbl`  
**Skills:** EXTRACT / DATE_TRUNC

### I-06 · Orders vs line items
**Description:** Clarify grain: purchases are stored at line-item level (buy_id), while order_id can repeat across lines.  
**Question:** Clarify grain: purchases are stored at line-item level (buy_id), while order_id can repeat across lines. Specifically: Return a single row with columns: distinct_orders (COUNT DISTINCT order_id), line_items (COUNT(*) or COUNT(buy_id)).  
**Prompt:** Return a single row with columns: distinct_orders (COUNT DISTINCT order_id), line_items (COUNT(*) or COUNT(buy_id)).  
**Tables:** `ecom_buy_products_tbl`  
**Skills:** COUNT(DISTINCT …)

### I-07 · Payment method mix
**Description:** Show how customers pay, as a share of all purchase lines.  
**Question:** Show how customers pay, as a share of all purchase lines. Specifically: Return payment_method, line_count, pct_of_lines. pct_of_lines = 100.0 * line_count / total_lines, rounded to 2 decimals. Order by line_count descending. Percents should sum to ~100.  
**Prompt:** Return payment_method, line_count, pct_of_lines. pct_of_lines = 100.0 * line_count / total_lines, rounded to 2 decimals. Order by line_count descending. Percents should sum to ~100.  
**Tables:** `ecom_buy_products_tbl`  
**Skills:** window or subquery totals, ROUND

### I-08 · Completed GMV by category
**Description:** Attribute completed sales revenue to product categories.  
**Question:** Attribute completed sales revenue to product categories. Specifically: Join buys to products on product_id. Keep order_status = 'completed'. Return category, gmv = SUM(line_total). Order by gmv descending.  
**Prompt:** Join buys to products on product_id. Keep order_status = 'completed'. Return category, gmv = SUM(line_total). Order by gmv descending.  
**Tables:** `ecom_buy_products_tbl`, `ecom_products_tbl`  
**Skills:** INNER JOIN, SUM

### I-09 · Top 20 customers by spend
**Description:** Identify the highest-value customers by completed spend.  
**Question:** Identify the highest-value customers by completed spend. Specifically: Join buys to customers. Filter completed lines. Return customer_id, full_name, gmv = SUM(line_total). Order by gmv descending and return only the top 20.  
**Prompt:** Join buys to customers. Filter completed lines. Return customer_id, full_name, gmv = SUM(line_total). Order by gmv descending and return only the top 20.  
**Tables:** `ecom_buy_products_tbl`, `ecom_customer_tbl`  
**Skills:** JOIN, GROUP BY, LIMIT

### I-10 · Customers with no purchases
**Description:** Find registered customers who never appear in the purchase fact table.  
**Question:** Find registered customers who never appear in the purchase fact table. Specifically: Return customer_id, full_name, email, signup_date, status for customers with no matching row in ecom_buy_products_tbl. Prefer NOT EXISTS or LEFT JOIN … WHERE buy_id IS NULL.  
**Prompt:** Return customer_id, full_name, email, signup_date, status for customers with no matching row in ecom_buy_products_tbl. Prefer NOT EXISTS or LEFT JOIN … WHERE buy_id IS NULL.  
**Tables:** `ecom_customer_tbl`, `ecom_buy_products_tbl`  
**Skills:** NOT EXISTS / LEFT JOIN anti-join

### I-11 · Products never sold
**Description:** Find catalog SKUs that have never been purchased.  
**Question:** Find catalog SKUs that have never been purchased. Specifically: Return product_id, product_name, category, brand, status for products with no rows in ecom_buy_products_tbl. Order by category, product_id.  
**Prompt:** Return product_id, product_name, category, brand, status for products with no rows in ecom_buy_products_tbl. Order by category, product_id.  
**Tables:** `ecom_products_tbl`, `ecom_buy_products_tbl`  
**Skills:** anti-join

### I-12 · Multi-line orders
**Description:** Locate baskets that contain more than one line item (shared order_id).  
**Question:** Locate baskets that contain more than one line item (shared order_id). Specifically: Return order_id, line_count where line_count > 1. Order by line_count descending, then order_id. Remember order_id is not unique by design.  
**Prompt:** Return order_id, line_count where line_count > 1. Order by line_count descending, then order_id. Remember order_id is not unique by design.  
**Tables:** `ecom_buy_products_tbl`  
**Skills:** GROUP BY + HAVING

### I-13 · Order header rollup
**Description:** Rebuild a synthetic order header from line items.  
**Question:** Rebuild a synthetic order header from line items. Specifically: For each order_id return: order_id, customer_id (use MIN or MAX; note data should be consistent), order_date = MIN(order_date), line_count, order_gmv = SUM(line_total). Order by order_date descending LIMIT 100 for exploration if needed, but the full aggregation is the goal.  
**Prompt:** For each order_id return: order_id, customer_id (use MIN or MAX; note data should be consistent), order_date = MIN(order_date), line_count, order_gmv = SUM(line_total). Order by order_date descending LIMIT 100 for exploration if needed, but the full aggregation is the goal.  
**Tables:** `ecom_buy_products_tbl`  
**Skills:** multi-aggregate GROUP BY

### I-14 · CASE status buckets
**Description:** Collapse detailed order_status values into business-friendly buckets.  
**Question:** Collapse detailed order_status values into business-friendly buckets. Specifically: Map completed/shipped → 'good', cancelled/refunded → 'bad', everything else → 'other'. Return bucket, line_count ordered by line_count descending.  
**Prompt:** Map completed/shipped → 'good', cancelled/refunded → 'bad', everything else → 'other'. Return bucket, line_count ordered by line_count descending.  
**Tables:** `ecom_buy_products_tbl`  
**Skills:** CASE expression

### I-15 · Quantity bands
**Description:** Band line quantities for a simple quantity histogram.  
**Question:** Band line quantities for a simple quantity histogram. Specifically: Classify quantity as '1', '2-3', or '4+' using CASE. Return qty_band, line_count. Order bands as 1, 2-3, 4+ (use CASE in ORDER BY if needed).  
**Prompt:** Classify quantity as '1', '2-3', or '4+' using CASE. Return qty_band, line_count. Order bands as 1, 2-3, 4+ (use CASE in ORDER BY if needed).  
**Tables:** `ecom_buy_products_tbl`  
**Skills:** searched CASE

### I-16 · City × payment heatmap counts
**Description:** Cross customer geography with payment method for completed sales.  
**Question:** Cross customer geography with payment method for completed sales. Specifically: Join customers to buys. Filter order_status = 'completed'. Return city, payment_method, line_count. Order by city, line_count descending.  
**Prompt:** Join customers to buys. Filter order_status = 'completed'. Return city, payment_method, line_count. Order by city, line_count descending.  
**Tables:** `ecom_customer_tbl`, `ecom_buy_products_tbl`  
**Skills:** 2-dimension GROUP BY

### I-17 · Return rate by reason
**Description:** Rank why customers return products.  
**Question:** Rank why customers return products. Specifically: Return reason, return_count = COUNT(*). Order by return_count descending.  
**Prompt:** Return reason, return_count = COUNT(*). Order by return_count descending.  
**Tables:** `ecom_return_products_tbl`  
**Skills:** GROUP BY

### I-18 · Returns by product category
**Description:** See which categories generate the most returns.  
**Question:** See which categories generate the most returns. Specifically: Join returns to products on product_id. Return category, return_count. Order by return_count descending.  
**Prompt:** Join returns to products on product_id. Return category, return_count. Order by return_count descending.  
**Tables:** `ecom_return_products_tbl`, `ecom_products_tbl`  
**Skills:** JOIN + GROUP BY

### I-19 · Buyers who also returned
**Description:** Customers who both purchased and filed at least one return.  
**Question:** Customers who both purchased and filed at least one return. Specifically: Return distinct customer_id values present in both tables (via buys and returns). Count them in a second column or return the list—prefer customer_id, full_name by joining customers.  
**Prompt:** Return distinct customer_id values present in both tables (via buys and returns). Count them in a second column or return the list—prefer customer_id, full_name by joining customers.  
**Tables:** `ecom_buy_products_tbl`, `ecom_return_products_tbl`  
**Skills:** INTERSECT or dual semi-joins

### I-20 · Return qty vs buy qty
**Description:** Data-quality style check: return quantity should not exceed the purchased quantity on that buy_id.  
**Question:** Data-quality style check: return quantity should not exceed the purchased quantity on that buy_id. Specifically: Join returns to buys on buy_id. Return return_id, buy_id, buy_qty, return_qty where return.quantity > buy.quantity. If none exist, the query should still be valid and return 0 rows.  
**Prompt:** Join returns to buys on buy_id. Return return_id, buy_id, buy_qty, return_qty where return.quantity > buy.quantity. If none exist, the query should still be valid and return 0 rows.  
**Tables:** `ecom_return_products_tbl`, `ecom_buy_products_tbl`  
**Skills:** JOIN + comparison filter

### I-21 · Warranty length distribution
**Description:** See how warranty durations are provisioned.  
**Question:** See how warranty durations are provisioned. Specifically: Return warranty_months, warranty_count ordered by warranty_months.  
**Prompt:** Return warranty_months, warranty_count ordered by warranty_months.  
**Tables:** `ecom_product_warranty_tbl`  
**Skills:** GROUP BY

### I-22 · Active warranties as-of today
**Description:** List warranties that are still active on a frozen as-of date.  
**Question:** List warranties that are still active on a frozen as-of date. Specifically: Use as_of = DATE '2026-12-13'. Return warranty_id, customer_id, product_id, start_date, end_date, warranty_months where status = 'active' AND end_date >= as_of. Order by end_date.  
**Prompt:** Use as_of = DATE '2026-12-13'. Return warranty_id, customer_id, product_id, start_date, end_date, warranty_months where status = 'active' AND end_date >= as_of. Order by end_date.  
**Tables:** `ecom_product_warranty_tbl`  
**Skills:** date filter

### I-23 · Warranty coverage after purchase
**Description:** Measure how soon warranty coverage starts relative to the purchase date.  
**Question:** Measure how soon warranty coverage starts relative to the purchase date. Specifically: Join warranty to buys on buy_id. Compute days_to_start = start_date - order_date. Return a single summary row: min_days, avg_days (2 decimals), max_days.  
**Prompt:** Join warranty to buys on buy_id. Compute days_to_start = start_date - order_date. Return a single summary row: min_days, avg_days (2 decimals), max_days.  
**Tables:** `ecom_product_warranty_tbl`, `ecom_buy_products_tbl`  
**Skills:** date arithmetic, aggregates

### I-24 · Product complaints by type
**Description:** Break down product complaint volume by type and workflow status.  
**Question:** Break down product complaint volume by type and workflow status. Specifically: Return complaint_type, status, complaint_count. Order by complaint_count descending.  
**Prompt:** Return complaint_type, status, complaint_count. Order by complaint_count descending.  
**Tables:** `ecom_product_complaints_tbl`  
**Skills:** 2-column GROUP BY

### I-25 · Open escalations
**Description:** Operational queue: escalated/open product issues with who and what.  
**Question:** Operational queue: escalated/open product issues with who and what. Specifically: Return complaint_id, complaint_date, complaint_type, status, email, product_name where status IN ('open','escalated'). Order by complaint_date descending. Limit 100 if exploring, but logic should cover all matching rows.  
**Prompt:** Return complaint_id, complaint_date, complaint_type, status, email, product_name where status IN ('open','escalated'). Order by complaint_date descending. Limit 100 if exploring, but logic should cover all matching rows.  
**Tables:** `ecom_product_complaints_tbl`, `ecom_customer_tbl`, `ecom_products_tbl`  
**Skills:** 3-table JOIN

### I-26 · Service complaints without purchase
**Description:** Service tickets may be untethered from a buy (buy_id and order_id both null together).  
**Question:** Service tickets may be untethered from a buy (buy_id and order_id both null together). Specifically: Return the count of service complaints where buy_id IS NULL. Also return that count as a percent of all service complaints (2 decimals).  
**Prompt:** Return the count of service complaints where buy_id IS NULL. Also return that count as a percent of all service complaints (2 decimals).  
**Tables:** `ecom_service_complaints_tbl`  
**Skills:** IS NULL

### I-27 · Service vs product complaint volume
**Description:** Compare intake volume across the two complaint systems.  
**Question:** Compare intake volume across the two complaint systems. Specifically: UNION ALL two subqueries that project source ('product'|'service') and then aggregate to source, complaint_count. Order by complaint_count descending.  
**Prompt:** UNION ALL two subqueries that project source ('product'|'service') and then aggregate to source, complaint_count. Order by complaint_count descending.  
**Tables:** `ecom_product_complaints_tbl`, `ecom_service_complaints_tbl`  
**Skills:** UNION ALL

### I-28 · Offer type mix
**Description:** Understand how promotions are structured and their lifecycle status.  
**Question:** Understand how promotions are structured and their lifecycle status. Specifically: Return discount_type, status, offer_count ordered by offer_count descending.  
**Prompt:** Return discount_type, status, offer_count ordered by offer_count descending.  
**Tables:** `ecom_products_offers_tbl`  
**Skills:** GROUP BY

### I-29 · Effective discount amount
**Description:** Normalize percent vs amount offers into readable output columns.  
**Question:** Normalize percent vs amount offers into readable output columns. Specifically: Return offer_id, product_id, discount_type, discount_value, value_unit where discount_value is discount_pct when type=percent else discount_amount, and value_unit is 'percent' or 'amount'. Limit not required.  
**Prompt:** Return offer_id, product_id, discount_type, discount_value, value_unit where discount_value is discount_pct when type=percent else discount_amount, and value_unit is 'percent' or 'amount'. Limit not required.  
**Tables:** `ecom_products_offers_tbl`  
**Skills:** CASE

### I-30 · Products with active offers
**Description:** Which SKUs currently have an active promotion?  
**Question:** Which SKUs currently have an active promotion? Specifically: Return distinct product_id, product_name, category for products that have at least one offer with status = 'active'. Order by category, product_id.  
**Prompt:** Return distinct product_id, product_name, category for products that have at least one offer with status = 'active'. Order by category, product_id.  
**Tables:** `ecom_products_offers_tbl`, `ecom_products_tbl`  
**Skills:** semi-join / DISTINCT

### I-31 · Overlapping offer windows
**Description:** Detect products that may have conflicting concurrent promotions (starter version).  
**Question:** Detect products that may have conflicting concurrent promotions (starter version). Specifically: First pass: return product_id, active_like_offer_count for status IN ('active','scheduled') having count > 1. Stretch: list pairs of offer_ids on the same product whose date ranges overlap (start_a <= end_b AND start_b <= end_a) with offer_id_a < offer_id_b.  
**Prompt:** First pass: return product_id, active_like_offer_count for status IN ('active','scheduled') having count > 1. Stretch: list pairs of offer_ids on the same product whose date ranges overlap (start_a <= end_b AND start_b <= end_a) with offer_id_a < offer_id_b.  
**Tables:** `ecom_products_offers_tbl`  
**Skills:** self-join or HAVING

### I-32 · COALESCE address display
**Description:** Build a single display address that omits empty address_line2 cleanly.  
**Question:** Build a single display address that omits empty address_line2 cleanly. Specifically: Return customer_id, display_address where display_address = address_line1 when address_line2 is null/empty, else address_line1 || ', ' || address_line2. Show 20 sample rows ordered by customer_id.  
**Prompt:** Return customer_id, display_address where display_address = address_line1 when address_line2 is null/empty, else address_line1 || ', ' || address_line2. Show 20 sample rows ordered by customer_id.  
**Tables:** `ecom_customer_tbl`  
**Skills:** COALESCE / conditional concat

### I-33 · FILTER clause aggregates
**Description:** Use Postgres FILTER to compute several conditional counts in one pass.  
**Question:** Use Postgres FILTER to compute several conditional counts in one pass. Specifically: Return one row: total_lines, completed_lines, cancelled_lines, refunded_lines using COUNT(*) FILTER (WHERE …).  
**Prompt:** Return one row: total_lines, completed_lines, cancelled_lines, refunded_lines using COUNT(*) FILTER (WHERE …).  
**Tables:** `ecom_buy_products_tbl`  
**Skills:** COUNT(*) FILTER

### I-34 · Subquery in SELECT
**Description:** Compare each category’s size to the global average price.  
**Question:** Compare each category’s size to the global average price. Specifically: Return category, product_count, global_avg_price where global_avg_price is a scalar subquery AVG(price) over the whole table (same on every row). Round prices to 2 decimals.  
**Prompt:** Return category, product_count, global_avg_price where global_avg_price is a scalar subquery AVG(price) over the whole table (same on every row). Round prices to 2 decimals.  
**Tables:** `ecom_products_tbl`  
**Skills:** scalar subquery

### I-35 · Correlated subquery
**Description:** Find products priced above their own category average.  
**Question:** Find products priced above their own category average. Specifically: Return product_id, product_name, category, price, category_avg_price for products where price > (SELECT AVG(price) FROM products p2 WHERE p2.category = p1.category). Order by category, price descending.  
**Prompt:** Return product_id, product_name, category, price, category_avg_price for products where price > (SELECT AVG(price) FROM products p2 WHERE p2.category = p1.category). Order by category, price descending.  
**Tables:** `ecom_products_tbl`  
**Skills:** correlated subquery

### I-36 · CTE basics — top categories
**Description:** Use a CTE of completed buys, then rank categories by GMV.  
**Question:** Use a CTE of completed buys, then rank categories by GMV. Specifically: WITH completed AS (SELECT * FROM buys WHERE order_status='completed') join to products, aggregate GMV by category, return top 10 categories by gmv.  
**Prompt:** WITH completed AS (SELECT * FROM buys WHERE order_status='completed') join to products, aggregate GMV by category, return top 10 categories by gmv.  
**Tables:** `ecom_buy_products_tbl`, `ecom_products_tbl`  
**Skills:** WITH CTE

### I-37 · ROW_NUMBER first purchase
**Description:** Identify each customer’s chronologically first purchase line.  
**Question:** Identify each customer’s chronologically first purchase line. Specifically: Partition by customer_id, order by order_date, buy_id. Keep row_number = 1. Return customer_id, buy_id, order_id, order_date, line_total.  
**Prompt:** Partition by customer_id, order by order_date, buy_id. Keep row_number = 1. Return customer_id, buy_id, order_id, order_date, line_total.  
**Tables:** `ecom_buy_products_tbl`  
**Skills:** ROW_NUMBER window

### I-38 · RANK within category
**Description:** Within each category, rank products by price descending and keep the top tier.  
**Question:** Within each category, rank products by price descending and keep the top tier. Specifically: Return category, product_id, product_name, price, price_rank where price_rank <= 5 using RANK() or DENSE_RANK(). Order by category, price_rank.  
**Prompt:** Return category, product_id, product_name, price, price_rank where price_rank <= 5 using RANK() or DENSE_RANK(). Order by category, price_rank.  
**Tables:** `ecom_products_tbl`  
**Skills:** RANK / DENSE_RANK

### I-39 · Running total spend
**Description:** For a single busy customer, show cumulative spend over time.  
**Question:** For a single busy customer, show cumulative spend over time. Specifically: Pick any customer_id that has many lines (e.g. via a subquery). Return order_date, buy_id, line_total, running_gmv = SUM(line_total) OVER (ORDER BY order_date, buy_id).  
**Prompt:** Pick any customer_id that has many lines (e.g. via a subquery). Return order_date, buy_id, line_total, running_gmv = SUM(line_total) OVER (ORDER BY order_date, buy_id).  
**Tables:** `ecom_buy_products_tbl`  
**Skills:** window SUM

### I-40 · LAG repeat gap
**Description:** Measure days between a customer’s consecutive order dates.  
**Question:** Measure days between a customer’s consecutive order dates. Specifically: Per customer, take distinct order_date values, LAG the previous date, compute gap_days. Then return avg_gap_days across all positive gaps (2 decimals). Exclude null lags.  
**Prompt:** Per customer, take distinct order_date values, LAG the previous date, compute gap_days. Then return avg_gap_days across all positive gaps (2 decimals). Exclude null lags.  
**Tables:** `ecom_buy_products_tbl`  
**Skills:** LAG, date diff

### I-41 · NTILE spend quartiles
**Description:** Segment buyers into four spend quartiles based on completed GMV.  
**Question:** Segment buyers into four spend quartiles based on completed GMV. Specifically: Aggregate completed GMV per customer, assign NTILE(4) as spend_quartile, then return spend_quartile, customer_count, min_gmv, max_gmv.  
**Prompt:** Aggregate completed GMV per customer, assign NTILE(4) as spend_quartile, then return spend_quartile, customer_count, min_gmv, max_gmv.  
**Tables:** `ecom_buy_products_tbl`  
**Skills:** NTILE(4)

### I-42 · DISTINCT ON latest buy
**Description:** Postgres-specific: one latest purchase line per customer.  
**Question:** Postgres-specific: one latest purchase line per customer. Specifically: Use DISTINCT ON (customer_id) … ORDER BY customer_id, order_date DESC, buy_id DESC. Return customer_id, buy_id, order_date, line_total, order_status.  
**Prompt:** Use DISTINCT ON (customer_id) … ORDER BY customer_id, order_date DESC, buy_id DESC. Return customer_id, buy_id, order_date, line_total, order_status.  
**Tables:** `ecom_buy_products_tbl`  
**Skills:** DISTINCT ON

### I-43 · IN-list categories stock
**Description:** Total on-hand units for a strategic category set.  
**Question:** Total on-hand units for a strategic category set. Specifically: Return a single number total_stock for category IN ('mobile','laptop','TV'). Optionally also break down by category in a second query shape: category, stock_sum.  
**Prompt:** Return a single number total_stock for category IN ('mobile','laptop','TV'). Optionally also break down by category in a second query shape: category, stock_sum.  
**Tables:** `ecom_products_tbl`  
**Skills:** IN

### I-44 · BETWEEN date sales
**Description:** Completed GMV for calendar year 2023.  
**Question:** Completed GMV for calendar year 2023. Specifically: Filter order_status='completed' AND order_date BETWEEN DATE '2023-01-01' AND DATE '2023-12-31'. Return one row: gmv.  
**Prompt:** Filter order_status='completed' AND order_date BETWEEN DATE '2023-01-01' AND DATE '2023-12-31'. Return one row: gmv.  
**Tables:** `ecom_buy_products_tbl`  
**Skills:** BETWEEN on dates

### I-45 · ILIKE product search
**Description:** Case-insensitive name search.  
**Question:** Case-insensitive name search. Specifically: Return product_id, product_name, category, brand where product_name ILIKE '%SKU 1%'. Order by product_id LIMIT 50.  
**Prompt:** Return product_id, product_name, category, brand where product_name ILIKE '%SKU 1%'. Order by product_id LIMIT 50.  
**Tables:** `ecom_products_tbl`  
**Skills:** ILIKE

### I-46 · Self-join same order
**Description:** Enumerate unordered pairs of distinct line items that share an order_id.  
**Question:** Enumerate unordered pairs of distinct line items that share an order_id. Specifically: Self-join buys a/b with a.order_id = b.order_id AND a.buy_id < b.buy_id. Return order_id, buy_id_a, buy_id_b. Limit 100 for readability after ordering by order_id.  
**Prompt:** Self-join buys a/b with a.order_id = b.order_id AND a.buy_id < b.buy_id. Return order_id, buy_id_a, buy_id_b. Limit 100 for readability after ordering by order_id.  
**Tables:** `ecom_buy_products_tbl`  
**Skills:** self-join

### I-47 · Triple join return story
**Description:** Tell the story of a return: who, what category, and original unit price paid.  
**Question:** Tell the story of a return: who, what category, and original unit price paid. Specifically: Join return → customer, product, and buy. Return return_id, return_date, reason, full_name, category, unit_price, return quantity. Order by return_date DESC LIMIT 50.  
**Prompt:** Join return → customer, product, and buy. Return return_id, return_date, reason, full_name, category, unit_price, return quantity. Order by return_date DESC LIMIT 50.  
**Tables:** `ecom_return_products_tbl`, `ecom_customer_tbl`, `ecom_products_tbl`, `ecom_buy_products_tbl`  
**Skills:** 3–4 table JOIN

### I-48 · Conditional aggregation pivot
**Description:** Pivot customer statuses into columns per state.  
**Question:** Pivot customer statuses into columns per state. Specifically: Return state, active_customers, inactive_customers, churned_customers, suspended_customers using SUM(CASE WHEN status = … THEN 1 ELSE 0 END). Order by state.  
**Prompt:** Return state, active_customers, inactive_customers, churned_customers, suspended_customers using SUM(CASE WHEN status = … THEN 1 ELSE 0 END). Order by state.  
**Tables:** `ecom_customer_tbl`  
**Skills:** SUM(CASE WHEN…)

### I-49 · Data quality orphan check
**Description:** Audit that every buy.customer_id exists in customers (should be 0 under FK enforcement).  
**Question:** Audit that every buy.customer_id exists in customers (should be 0 under FK enforcement). Specifically: Return orphan_count = COUNT(*) of buys with no matching customer. Optionally list up to 10 orphan customer_id values if any.  
**Prompt:** Return orphan_count = COUNT(*) of buys with no matching customer. Optionally list up to 10 orphan customer_id values if any.  
**Tables:** `ecom_buy_products_tbl`, `ecom_customer_tbl`  
**Skills:** integrity anti-join

### I-50 · Executive one-pager CTE
**Description:** Produce a single KPI row for leadership using several CTEs.  
**Question:** Produce a single KPI row for leadership using several CTEs. Specifically: One output row with: customers, products, buy_lines, returns, open_product_complaints (status in open/in_progress/escalated), completed_gmv. Use CTEs or subselects; do not hardcode numbers.  
**Prompt:** One output row with: customers, products, buy_lines, returns, open_product_complaints (status in open/in_progress/escalated), completed_gmv. Use CTEs or subselects; do not hardcode numbers.  
**Tables:** `multiple ecom_* tables`  
**Skills:** multi-CTE summary

---

## Suggested practice order

`I-01→I-09` aggregates/joins → `I-10→I-20` anti-joins/returns → `I-21→I-30` warranty/complaints/offers → `I-31→I-42` windows/CTEs → `I-43→I-50` patterns & synthesis.

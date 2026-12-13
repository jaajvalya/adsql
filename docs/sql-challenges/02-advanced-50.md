# Advanced SQL — 50 challenges
**Database:** `datahive` · **Schema:** `public` · **Engine:** PostgreSQL  
Each challenge includes a **Description** (business context), **Question** (detailed ask), **Prompt** (exact deliverable), **Tables**, and **Skills**.
Write one set-based query (CTEs allowed) unless noted. Freeze “today” as `DATE '2026-12-13'` when an as-of date is needed.

---

### A-01 · RFM segmentation
**Description:** Classic CRM segmentation using Recency, Frequency, and Monetary value from completed purchases.  
**Question:** Classic CRM segmentation using Recency, Frequency, and Monetary value from completed purchases. Specifically: As-of DATE '2026-12-13'. For each customer with ≥1 completed buy compute: recency_days = as_of - max(order_date), frequency = count distinct order_id (or count lines—document your choice), monetary = sum(line_total). Score each of R,F,M with NTILE(5) (decide whether high recency_days is bad—invert ranking so recent buyers get high R). Return customer_id, r,f,m, rfm_code text like '543'.  
**Prompt:** As-of DATE '2026-12-13'. For each customer with ≥1 completed buy compute: recency_days = as_of - max(order_date), frequency = count distinct order_id (or count lines—document your choice), monetary = sum(line_total). Score each of R,F,M with NTILE(5) (decide whether high recency_days is bad—invert ranking so recent buyers get high R). Return customer_id, r,f,m, rfm_code text like '543'.  
**Tables:** `ecom_buy_products_tbl`, `ecom_customer_tbl`  
**Skills:** NTILE, multi-metric CTE

### A-02 · Customer cohort retention
**Description:** Classic month cohort retention for completed orders.  
**Question:** Classic month cohort retention for completed orders. Specifically: Cohort_month = date_trunc('month', first completed order_date). For each cohort_month and month_offset 0..11, compute retained_customers / cohort_size. Return cohort_month, month_offset, cohort_size, retained_customers, retention_pct (2 decimals).  
**Prompt:** Cohort_month = date_trunc('month', first completed order_date). For each cohort_month and month_offset 0..11, compute retained_customers / cohort_size. Return cohort_month, month_offset, cohort_size, retained_customers, retention_pct (2 decimals).  
**Tables:** `ecom_buy_products_tbl`  
**Skills:** cohorts, DATE_TRUNC, retention matrix

### A-03 · Month-over-month GMV
**Description:** Track completed GMV by month and MoM change.  
**Question:** Track completed GMV by month and MoM change. Specifically: Aggregate monthly completed GMV. Return month_start, gmv, prev_gmv, mom_delta, mom_pct. Use LAG. Order by month_start.  
**Prompt:** Aggregate monthly completed GMV. Return month_start, gmv, prev_gmv, mom_delta, mom_pct. Use LAG. Order by month_start.  
**Tables:** `ecom_buy_products_tbl`  
**Skills:** LAG, time series

### A-04 · Year-over-year category GMV
**Description:** Compare each category-month to the same month one year earlier.  
**Question:** Compare each category-month to the same month one year earlier. Specifically: Grain: category, year_month. Return category, year_month, gmv, gmv_ly, yoy_pct. Only keep rows where gmv_ly is not null (or show nulls for first year).  
**Prompt:** Grain: category, year_month. Return category, year_month, gmv, gmv_ly, yoy_pct. Only keep rows where gmv_ly is not null (or show nulls for first year).  
**Tables:** `ecom_buy_products_tbl`, `ecom_products_tbl`  
**Skills:** YoY comparison

### A-05 · Moving 7-order average
**Description:** Smoothing spend for a customer using a trailing window of lines.  
**Question:** Smoothing spend for a customer using a trailing window of lines. Specifically: Choose one customer with many lines. Order by order_date, buy_id. Return buy_id, order_date, line_total, moving_avg_7 = AVG(line_total) OVER (ORDER BY … ROWS BETWEEN 6 PRECEDING AND CURRENT ROW).  
**Prompt:** Choose one customer with many lines. Order by order_date, buy_id. Return buy_id, order_date, line_total, moving_avg_7 = AVG(line_total) OVER (ORDER BY … ROWS BETWEEN 6 PRECEDING AND CURRENT ROW).  
**Tables:** `ecom_buy_products_tbl`  
**Skills:** window frame ROWS

### A-06 · Sessionize purchases (gaps & islands)
**Description:** Group a customer’s order dates into bouts separated by gaps > 7 days.  
**Question:** Group a customer’s order dates into bouts separated by gaps > 7 days. Specifically: Per customer, distinct order dates sorted; flag new_bout when gap > 7 or first row; bout_id = cumulative sum of flags. Return customer_id, bout_count and optionally bout-level start/end dates.  
**Prompt:** Per customer, distinct order dates sorted; flag new_bout when gap > 7 or first row; bout_id = cumulative sum of flags. Return customer_id, bout_count and optionally bout-level start/end dates.  
**Tables:** `ecom_buy_products_tbl`  
**Skills:** gaps-and-islands

### A-07 · First and second purchase attributes
**Description:** Characterize the jump from first to second purchase.  
**Question:** Characterize the jump from first to second purchase. Specifically: Per customer with ≥2 completed orders: first_order_date, second_order_date, days_between, first_category, second_category (category from a representative line on that date). Return these columns for such customers.  
**Prompt:** Per customer with ≥2 completed orders: first_order_date, second_order_date, days_between, first_category, second_category (category from a representative line on that date). Return these columns for such customers.  
**Tables:** `ecom_buy_products_tbl`, `ecom_products_tbl`  
**Skills:** ROW_NUMBER / LEAD

### A-08 · Product affinity pairs
**Description:** Find products frequently bought together on the same order_id.  
**Question:** Find products frequently bought together on the same order_id. Specifically: Consider orders with ≥2 distinct product_ids. Emit unordered pairs (product_a < product_b) with support_count. Return top 30 pairs by support_count.  
**Prompt:** Consider orders with ≥2 distinct product_ids. Emit unordered pairs (product_a < product_b) with support_count. Return top 30 pairs by support_count.  
**Tables:** `ecom_buy_products_tbl`  
**Skills:** market basket self-join

### A-09 · Market basket lift (lite)
**Description:** Rough lift for the top pairs from A-08.  
**Question:** Rough lift for the top pairs from A-08. Specifically: Using distinct order_id as transactions: P(A), P(B), P(A∩B), lift = P(A∩B)/(P(A)*P(B)). Return pair, support, lift for top 10 pairs by support (or by lift). Document denominator (orders vs lines).  
**Prompt:** Using distinct order_id as transactions: P(A), P(B), P(A∩B), lift = P(A∩B)/(P(A)*P(B)). Return pair, support, lift for top 10 pairs by support (or by lift). Document denominator (orders vs lines).  
**Tables:** `ecom_buy_products_tbl`  
**Skills:** association lift

### A-10 · Funnel buy→return→complaint
**Description:** Build a crude lifecycle funnel from registration through post-purchase issues.  
**Question:** Build a crude lifecycle funnel from registration through post-purchase issues. Specifically: Stages: (1) all customers, (2) customers with ≥1 buy, (3) with ≥1 return, (4) with ≥1 product complaint. Return stage, customers, conversion_from_previous_pct.  
**Prompt:** Stages: (1) all customers, (2) customers with ≥1 buy, (3) with ≥1 return, (4) with ≥1 product complaint. Return stage, customers, conversion_from_previous_pct.  
**Tables:** `customers`, `buys`, `returns`, `product_complaints`  
**Skills:** funnel conversion

### A-11 · Survival-style warranty
**Description:** Bucket remaining warranty life as of a fixed date.  
**Question:** Bucket remaining warranty life as of a fixed date. Specifically: as_of = DATE '2026-12-13'. remaining_days = end_date - as_of. Band: expired (<0), <30, 30-90, 90-365, 365+. Return band, warranty_count. Order bands logically.  
**Prompt:** as_of = DATE '2026-12-13'. remaining_days = end_date - as_of. Band: expired (<0), <30, 30-90, 90-365, 365+. Return band, warranty_count. Order bands logically.  
**Tables:** `ecom_product_warranty_tbl`  
**Skills:** date banding

### A-12 · Claim hazard by category
**Description:** Which categories see more claimed warranties?  
**Question:** Which categories see more claimed warranties? Specifically: Join warranty to products. Return category, warranties, claimed, claim_rate_pct. Order by claim_rate_pct descending; require warranties >= 100 if volume is huge (adjust threshold if needed).  
**Prompt:** Join warranty to products. Return category, warranties, claimed, claim_rate_pct. Order by claim_rate_pct descending; require warranties >= 100 if volume is huge (adjust threshold if needed).  
**Tables:** `ecom_product_warranty_tbl`, `ecom_products_tbl`  
**Skills:** ratio metrics

### A-13 · Repeat returners
**Description:** Heavy return users and their most common return reason.  
**Question:** Heavy return users and their most common return reason. Specifically: Customers with COUNT(DISTINCT return_id) >= 3. Return customer_id, full_name, returns, total_return_qty, top_reason (modal reason). Use DISTINCT ON or statistical mode pattern.  
**Prompt:** Customers with COUNT(DISTINCT return_id) >= 3. Return customer_id, full_name, returns, total_return_qty, top_reason (modal reason). Use DISTINCT ON or statistical mode pattern.  
**Tables:** `ecom_return_products_tbl`, `ecom_customer_tbl`  
**Skills:** mode via DISTINCT ON / ARRAY_AGG

### A-14 · Return lag distribution
**Description:** How long after purchase do returns happen?  
**Question:** How long after purchase do returns happen? Specifically: lag_days = return_date - order_date. Return p50, p90, p99 using percentile_cont(…) WITHIN GROUP (ORDER BY lag_days). Filter to non-negative lags.  
**Prompt:** lag_days = return_date - order_date. Return p50, p90, p99 using percentile_cont(…) WITHIN GROUP (ORDER BY lag_days). Filter to non-negative lags.  
**Tables:** `ecom_return_products_tbl`, `ecom_buy_products_tbl`  
**Skills:** percentile_cont

### A-15 · Percentage of order value returned
**Description:** Estimate what fraction of an order’s GMV was returned.  
**Question:** Estimate what fraction of an order’s GMV was returned. Specifically: Per order_id: order_gmv = sum buy line_total; returned_value ≈ sum(return.quantity * buy.unit_price) joined via buy_id. Return order_id, order_gmv, returned_value, return_pct. Flag return_pct > 50.  
**Prompt:** Per order_id: order_gmv = sum buy line_total; returned_value ≈ sum(return.quantity * buy.unit_price) joined via buy_id. Return order_id, order_gmv, returned_value, return_pct. Flag return_pct > 50.  
**Tables:** `returns`, `buys`  
**Skills:** dual aggregation

### A-16 · Complaint after return sequence
**Description:** Find purchase lines that were returned and later complained about.  
**Question:** Find purchase lines that were returned and later complained about. Specifically: Join on buy_id where complaint_date >= return_date. Return count of such buy_ids and a sample of 20 rows (buy_id, return_date, complaint_date, complaint_type).  
**Prompt:** Join on buy_id where complaint_date >= return_date. Return count of such buy_ids and a sample of 20 rows (buy_id, return_date, complaint_date, complaint_type).  
**Tables:** `returns`, `product_complaints`  
**Skills:** event sequencing

### A-17 · Service complaint without buy
**Description:** Among untethered service complaints, how often is the customer still a buyer elsewhere?  
**Question:** Among untethered service complaints, how often is the customer still a buyer elsewhere? Specifically: Filter service complaints with buy_id IS NULL. Compute share whose customer_id EXISTS in buys. Return untethered_complaints, with_other_buys, pct.  
**Prompt:** Filter service complaints with buy_id IS NULL. Compute share whose customer_id EXISTS in buys. Return untethered_complaints, with_other_buys, pct.  
**Tables:** `ecom_service_complaints_tbl`, `ecom_buy_products_tbl`  
**Skills:** NULL + EXISTS

### A-18 · Detractor / promoter proxy
**Description:** Proxy NPS-like segments from behavioral signals (not a real NPS survey).  
**Question:** Proxy NPS-like segments from behavioral signals (not a real NPS survey). Specifically: Among customers with ≥1 buy: detractor = any escalated product/service complaint OR ≥2 returns; passive = exactly one return and no escalation; else promoter. Return segment, customers, pct.  
**Prompt:** Among customers with ≥1 buy: detractor = any escalated product/service complaint OR ≥2 returns; passive = exactly one return and no escalation; else promoter. Return segment, customers, pct.  
**Tables:** `buys`, `returns`, `complaints`  
**Skills:** classification CTE

### A-19 · Offer stacking conflict
**Description:** True date-range conflicts for the same product.  
**Question:** True date-range conflicts for the same product. Specifically: Find offer pairs on the same product_id with overlapping [start_date,end_date], offer_id_a < offer_id_b, preferably status in ('active','scheduled'). Return product_id, offer_id_a, offer_id_b, overlap details.  
**Prompt:** Find offer pairs on the same product_id with overlapping [start_date,end_date], offer_id_a < offer_id_b, preferably status in ('active','scheduled'). Return product_id, offer_id_a, offer_id_b, overlap details.  
**Tables:** `ecom_products_offers_tbl`  
**Skills:** interval overlap self-join

### A-20 · Best offer as-of purchase
**Description:** For each buy line, attach the best offer valid on order_date for that product.  
**Question:** For each buy line, attach the best offer valid on order_date for that product. Specifically: Offer valid if start_date <= order_date <= end_date. Prefer highest discount_pct for percent type, or define a comparable score. Return buy_id, product_id, order_date, offer_id (nullable), discount_type, discount fields. Use LATERAL or DISTINCT ON.  
**Prompt:** Offer valid if start_date <= order_date <= end_date. Prefer highest discount_pct for percent type, or define a comparable score. Return buy_id, product_id, order_date, offer_id (nullable), discount_type, discount fields. Use LATERAL or DISTINCT ON.  
**Tables:** `buys`, `offers`  
**Skills:** LATERAL or DISTINCT ON

### A-21 · Discounted GMV estimate
**Description:** Estimate revenue if the best applicable offer had been applied.  
**Question:** Estimate revenue if the best applicable offer had been applied. Specifically: Using completed lines and best offer: for percent, discounted = line_total * (1 - discount_pct/100); for amount, discounted = GREATEST(line_total - discount_amount*quantity, 0) (document assumption). Return raw_gmv, estimated_discounted_gmv, estimated_discount.  
**Prompt:** Using completed lines and best offer: for percent, discounted = line_total * (1 - discount_pct/100); for amount, discounted = GREATEST(line_total - discount_amount*quantity, 0) (document assumption). Return raw_gmv, estimated_discounted_gmv, estimated_discount.  
**Tables:** `buys`, `offers (+ A-20 pattern)`  
**Skills:** pricing logic

### A-22 · Price vs catalog drift
**Description:** Detect selling prices that diverge from catalog price.  
**Question:** Detect selling prices that diverge from catalog price. Specifically: Join buys to products. pct_diff = abs(unit_price - price)/NULLIF(price,0). Return share of lines with pct_diff > 0.05, and average pct_diff.  
**Prompt:** Join buys to products. pct_diff = abs(unit_price - price)/NULLIF(price,0). Return share of lines with pct_diff > 0.05, and average pct_diff.  
**Tables:** `buys`, `products`  
**Skills:** relative difference

### A-23 · Margin leakage
**Description:** Categories with high GMV but weak estimated margin using catalog cost.  
**Question:** Categories with high GMV but weak estimated margin using catalog cost. Specifically: Completed lines: margin = (unit_price - cost)*quantity. Return category, gmv, margin, margin_pct. Order by gmv descending and highlight low margin_pct.  
**Prompt:** Completed lines: margin = (unit_price - cost)*quantity. Return category, gmv, margin, margin_pct. Order by gmv descending and highlight low margin_pct.  
**Tables:** `buys`, `products`  
**Skills:** economic metrics

### A-24 · ABC inventory (revenue)
**Description:** Pareto classify SKUs by completed GMV contribution.  
**Question:** Pareto classify SKUs by completed GMV contribution. Specifically: Per product_id completed GMV; order descending; running_pct = cumulative gmv / total gmv. Label A if running_pct <= 0.80, B if <= 0.95 else C. Return class, product_count, gmv.  
**Prompt:** Per product_id completed GMV; order descending; running_pct = cumulative gmv / total gmv. Label A if running_pct <= 0.80, B if <= 0.95 else C. Return class, product_count, gmv.  
**Tables:** `buys`, `products`  
**Skills:** cumulative window

### A-25 · Slow movers
**Description:** Active, well-stocked products with no recent completed sales.  
**Question:** Active, well-stocked products with no recent completed sales. Specifically: as_of = DATE '2026-12-13'. Active products with stock_qty > 100 and no completed buy with order_date >= as_of - 365. Return product_id, product_name, category, stock_qty.  
**Prompt:** as_of = DATE '2026-12-13'. Active products with stock_qty > 100 and no completed buy with order_date >= as_of - 365. Return product_id, product_name, category, stock_qty.  
**Tables:** `products`, `buys`  
**Skills:** anti-join with date bound

### A-26 · Stock cover proxy
**Description:** Approximate days of cover from recent sell-through.  
**Question:** Approximate days of cover from recent sell-through. Specifically: For each product, avg_daily_qty over completed sales in last 180 days before as_of; days_cover = stock_qty / NULLIF(avg_daily_qty,0). Return top 20 and bottom 20 with finite cover (exclude null/infinite).  
**Prompt:** For each product, avg_daily_qty over completed sales in last 180 days before as_of; days_cover = stock_qty / NULLIF(avg_daily_qty,0). Return top 20 and bottom 20 with finite cover (exclude null/infinite).  
**Tables:** `products`, `buys`  
**Skills:** rate metrics

### A-27 · Simple customer LTV
**Description:** Rough LTV intensity: GMV per day of observed lifespan.  
**Question:** Rough LTV intensity: GMV per day of observed lifespan. Specifically: Completed buys only. lifespan_days = max(order_date)-min(order_date); require lifespan_days >= 30. gmv_per_day = gmv/lifespan_days. Return top 50 customers by gmv_per_day with full_name.  
**Prompt:** Completed buys only. lifespan_days = max(order_date)-min(order_date); require lifespan_days >= 30. gmv_per_day = gmv/lifespan_days. Return top 50 customers by gmv_per_day with full_name.  
**Tables:** `buys`, `customers`  
**Skills:** lifetime metrics

### A-28 · Churn proxy label
**Description:** Compare a behavioral churn rule to the status column.  
**Question:** Compare a behavioral churn rule to the status column. Specifically: Buyer is behaviorally_churned if last completed order < as_of - 365. Compare to status = 'churned'. Return a confusion-style summary: both, behavior_only, status_only, neither.  
**Prompt:** Buyer is behaviorally_churned if last completed order < as_of - 365. Compare to status = 'churned'. Return a confusion-style summary: both, behavior_only, status_only, neither.  
**Tables:** `buys`, `customers`  
**Skills:** label vs stored attribute

### A-29 · State migration inconsistency
**Description:** Churned flag vs recent purchasing activity.  
**Question:** Churned flag vs recent purchasing activity. Specifically: Among status='churned', what fraction still have a completed buy with order_date >= DATE '2025-01-01'? Return churned_customers, with_recent_buy, pct.  
**Prompt:** Among status='churned', what fraction still have a completed buy with order_date >= DATE '2025-01-01'? Return churned_customers, with_recent_buy, pct.  
**Tables:** `customers`, `buys`  
**Skills:** data quality

### A-30 · Payment cancel/refund rate
**Description:** Risk by payment method with a minimum volume filter.  
**Question:** Risk by payment method with a minimum volume filter. Specifically: Per payment_method: lines, cancelled_or_refunded, rate_pct. Keep methods with lines >= 1000. Order by rate_pct descending.  
**Prompt:** Per payment_method: lines, cancelled_or_refunded, rate_pct. Keep methods with lines >= 1000. Order by rate_pct descending.  
**Tables:** `ecom_buy_products_tbl`  
**Skills:** rates + volume floor

### A-31 · Pivot payment × status
**Description:** Crosstab counts for payment_method vs order_status.  
**Question:** Crosstab counts for payment_method vs order_status. Specifically: One row per payment_method; columns for each order_status value using SUM(CASE…). Include a total column.  
**Prompt:** One row per payment_method; columns for each order_status value using SUM(CASE…). Include a total column.  
**Tables:** `ecom_buy_products_tbl`  
**Skills:** wide pivot

### A-32 · JSON order ticket
**Description:** Emit a JSON document per order for API-like consumption.  
**Question:** Emit a JSON document per order for API-like consumption. Specifically: Pick 10 order_ids. For each, return order_id and ticket jsonb containing customer_id and an items array of {buy_id, product_id, quantity, line_total}.  
**Prompt:** Pick 10 order_ids. For each, return order_id and ticket jsonb containing customer_id and an items array of {buy_id, product_id, quantity, line_total}.  
**Tables:** `ecom_buy_products_tbl`  
**Skills:** json_agg / jsonb_build_object

### A-33 · Array agg categories per customer
**Description:** Which customers shop across many categories?  
**Question:** Which customers shop across many categories? Specifically: Completed buys joined to products. Return customer_id, categories (sorted unique array), category_count for category_count >= 5. Order by category_count descending.  
**Prompt:** Completed buys joined to products. Return customer_id, categories (sorted unique array), category_count for category_count >= 5. Order by category_count descending.  
**Tables:** `buys`, `products`  
**Skills:** ARRAY_AGG DISTINCT ORDER BY

### A-34 · Year spine with recursive/series
**Description:** Ensure every year 2000–2026 appears even with zero GMV.  
**Question:** Ensure every year 2000–2026 appears even with zero GMV. Specifically: Build a year spine, left join yearly completed GMV, coalesce to 0. Return year, gmv.  
**Prompt:** Build a year spine, left join yearly completed GMV, coalesce to 0. Return year, gmv.  
**Tables:** `buys`  
**Skills:** recursive CTE or generate_series

### A-35 · Calendar spine daily sales
**Description:** Daily completed GMV for 2024 including zero days.  
**Question:** Daily completed GMV for 2024 including zero days. Specifically: generate_series(DATE '2024-01-01', DATE '2024-12-31', '1 day') left join daily aggregates. Return day, gmv.  
**Prompt:** generate_series(DATE '2024-01-01', DATE '2024-12-31', '1 day') left join daily aggregates. Return day, gmv.  
**Tables:** `ecom_buy_products_tbl`  
**Skills:** generate_series

### A-36 · Median and MAD
**Description:** Robust stats for line_total on completed lines.  
**Question:** Robust stats for line_total on completed lines. Specifically: Return median_line_total and mad = median(|line_total - median|). May need nested subquery/CTE for MAD.  
**Prompt:** Return median_line_total and mad = median(|line_total - median|). May need nested subquery/CTE for MAD.  
**Tables:** `ecom_buy_products_tbl`  
**Skills:** ordered-set aggregates

### A-37 · Outlier lines (3σ)
**Description:** Flag extreme completed line totals.  
**Question:** Flag extreme completed line totals. Specifically: Compute mean and stddev of completed line_total. Outliers where line_total > mean + 3*stddev. Return outlier_count, outlier_gmv, outlier_gmv_pct_of_total.  
**Prompt:** Compute mean and stddev of completed line_total. Outliers where line_total > mean + 3*stddev. Return outlier_count, outlier_gmv, outlier_gmv_pct_of_total.  
**Tables:** `ecom_buy_products_tbl`  
**Skills:** mean/stddev outliers

### A-38 · RANK vs DENSE_RANK vs ROW_NUMBER
**Description:** Demonstrate tie-handling differences on equal prices.  
**Question:** Demonstrate tie-handling differences on equal prices. Specifically: Pick one category that has duplicate prices if possible. Return product_id, price, rank_r, rank_d, row_n side by side ordered by price DESC.  
**Prompt:** Pick one category that has duplicate prices if possible. Return product_id, price, rank_r, rank_d, row_n side by side ordered by price DESC.  
**Tables:** `ecom_products_tbl`  
**Skills:** ranking semantics

### A-39 · Top-N per category
**Description:** Top 3 products by completed GMV inside each category.  
**Question:** Top 3 products by completed GMV inside each category. Specifically: Return category, product_id, product_name, gmv, rn where rn <= 3. Prefer LATERAL or ROW_NUMBER pattern.  
**Prompt:** Return category, product_id, product_name, gmv, rn where rn <= 3. Prefer LATERAL or ROW_NUMBER pattern.  
**Tables:** `buys`, `products`  
**Skills:** LATERAL or window filter

### A-40 · Bought mobile never laptop
**Description:** Customers who bought mobile but never laptop (completed).  
**Question:** Customers who bought mobile but never laptop (completed). Specifically: Return customer_id (and full_name) satisfying the set difference. Use NOT EXISTS or EXCEPT-style logic.  
**Prompt:** Return customer_id (and full_name) satisfying the set difference. Use NOT EXISTS or EXCEPT-style logic.  
**Tables:** `buys`, `products`  
**Skills:** relational exclusion

### A-41 · Bought all of a category set
**Description:** Customers who purchased all of mobile, laptop, and TV at least once (completed).  
**Question:** Customers who purchased all of mobile, laptop, and TV at least once (completed). Specifically: HAVING COUNT(DISTINCT category) FILTER (WHERE category IN (...)) = 3 or equivalent. Return customer_id, full_name.  
**Prompt:** HAVING COUNT(DISTINCT category) FILTER (WHERE category IN (...)) = 3 or equivalent. Return customer_id, full_name.  
**Tables:** `buys`, `products`  
**Skills:** relational division

### A-42 · Return + complaint triangle
**Description:** buy_ids that have both a return and a product complaint.  
**Question:** buy_ids that have both a return and a product complaint. Specifically: Return count of such buy_ids and optionally list buy_id, has_return, has_complaint.  
**Prompt:** Return count of such buy_ids and optionally list buy_id, has_return, has_complaint.  
**Tables:** `buys`, `returns`, `product_complaints`  
**Skills:** multi-presence

### A-43 · Window + FILTER combo
**Description:** Line-grain result with per-customer conditional window counts.  
**Question:** Line-grain result with per-customer conditional window counts. Specifically: Return buy_id, customer_id, order_status, cust_total_lines, cust_completed_lines, cust_refunded_lines using COUNT(*) FILTER (…) OVER (PARTITION BY customer_id). Limit 100 sample rows.  
**Prompt:** Return buy_id, customer_id, order_status, cust_total_lines, cust_completed_lines, cust_refunded_lines using COUNT(*) FILTER (…) OVER (PARTITION BY customer_id). Limit 100 sample rows.  
**Tables:** `ecom_buy_products_tbl`  
**Skills:** window COUNT FILTER

### A-44 · Deduplicate dirty orders
**Description:** Hypothetical duplicate detection on natural key columns.  
**Question:** Hypothetical duplicate detection on natural key columns. Specifically: Define duplicate key: customer_id, product_id, order_date, quantity. rn = ROW_NUMBER() OVER (PARTITION BY key ORDER BY buy_id). Report would_drop = COUNT(*) FILTER (WHERE rn > 1).  
**Prompt:** Define duplicate key: customer_id, product_id, order_date, quantity. rn = ROW_NUMBER() OVER (PARTITION BY key ORDER BY buy_id). Report would_drop = COUNT(*) FILTER (WHERE rn > 1).  
**Tables:** `ecom_buy_products_tbl`  
**Skills:** dedupe with ROW_NUMBER

### A-45 · Two plans for top-10 GMV
**Description:** Write two equivalent approaches for top 10 products by completed GMV and compare plans.  
**Question:** Write two equivalent approaches for top 10 products by completed GMV and compare plans. Specifically: (1) GROUP BY + ORDER BY + LIMIT 10. (2) aggregate then RANK()/ROW_NUMBER filter rn<=10. Include SQL comments on which you prefer. Optionally run EXPLAIN (ANALYZE, BUFFERS).  
**Prompt:** (1) GROUP BY + ORDER BY + LIMIT 10. (2) aggregate then RANK()/ROW_NUMBER filter rn<=10. Include SQL comments on which you prefer. Optionally run EXPLAIN (ANALYZE, BUFFERS).  
**Tables:** `buys`, `products`  
**Skills:** EXPLAIN awareness

### A-46 · Partial index design
**Description:** Design (don’t require applying) a partial index for open-ish complaints by date.  
**Question:** Design (don’t require applying) a partial index for open-ish complaints by date. Specifically: Write: (a) the target query filtering status IN ('open','in_progress','escalated') ordered by complaint_date; (b) a CREATE INDEX … WHERE status IN (…) statement in comments or as a non-executed script.  
**Prompt:** Write: (a) the target query filtering status IN ('open','in_progress','escalated') ordered by complaint_date; (b) a CREATE INDEX … WHERE status IN (…) statement in comments or as a non-executed script.  
**Tables:** `ecom_product_complaints_tbl`  
**Skills:** indexing design

### A-47 · Lost-update stock scenario
**Description:** Demonstrate a safe stock decrement pattern and discuss isolation.  
**Question:** Demonstrate a safe stock decrement pattern and discuss isolation. Specifically: Provide a commented script with BEGIN; UPDATE ecom_products_tbl SET stock_qty = stock_qty - :q WHERE product_id = :id AND stock_qty >= :q RETURNING *; COMMIT; Explain in comments why WHERE stock_qty >= :q matters and which isolation level helps.  
**Prompt:** Provide a commented script with BEGIN; UPDATE ecom_products_tbl SET stock_qty = stock_qty - :q WHERE product_id = :id AND stock_qty >= :q RETURNING *; COMMIT; Explain in comments why WHERE stock_qty >= :q matters and which isolation level helps.  
**Tables:** `ecom_products_tbl`  
**Skills:** concurrency

### A-48 · Offer timeline with LEAD
**Description:** For each product, order offers by start_date and compute effective intervals until the next offer starts.  
**Question:** For each product, order offers by start_date and compute effective intervals until the next offer starts. Specifically: Return product_id, offer_id, start_date, next_start, effective_end = LEAST(end_date, next_start - 1 day) or similar documented rule, days_effective.  
**Prompt:** Return product_id, offer_id, start_date, next_start, effective_end = LEAST(end_date, next_start - 1 day) or similar documented rule, days_effective.  
**Tables:** `ecom_products_offers_tbl`  
**Skills:** SCD-ish timeline

### A-49 · Buy vs order grain reconciliation
**Description:** Prove line-grain GMV equals rolled-up order-grain GMV.  
**Question:** Prove line-grain GMV equals rolled-up order-grain GMV. Specifically: Compute buy_grain_gmv = SUM(line_total) and order_grain_gmv = SUM(order_total) from a per-order subquery. Return both and delta (should be 0).  
**Prompt:** Compute buy_grain_gmv = SUM(line_total) and order_grain_gmv = SUM(order_total) from a per-order subquery. Return both and delta (should be 0).  
**Tables:** `ecom_buy_products_tbl`  
**Skills:** reconciliation

### A-50 · Capstone dashboard SQL
**Description:** Ship a mini executive dashboard as one SQL script with labeled sections.  
**Question:** Ship a mini executive dashboard as one SQL script with labeled sections. Specifically: As-of DATE '2026-12-13'. Output via UNION ALL of section rows OR multiple final SELECTs in one script covering: (a) MTD completed GMV vs prior MTD; (b) top 5 categories by MTD GMV; (c) return rate (returns / buy lines) MTD; (d) open product complaints count; (e) count of active offers. Each section must be clearly labeled.  
**Prompt:** As-of DATE '2026-12-13'. Output via UNION ALL of section rows OR multiple final SELECTs in one script covering: (a) MTD completed GMV vs prior MTD; (b) top 5 categories by MTD GMV; (c) return rate (returns / buy lines) MTD; (d) open product complaints count; (e) count of active offers. Each section must be clearly labeled.  
**Tables:** `multiple tables`  
**Skills:** analytics engineering capstone

---

## Suggested practice order

`A-01→A-07` customer behavior → `A-08→A-18` affinity/funnel/quality → `A-19→A-26` pricing/inventory → `A-27→A-37` LTV/stats → `A-38→A-50` patterns, plans, capstone.

## Notes for this dataset

- `order_id` is **not** unique — always aggregate carefully.
- Service complaints may have **both** `buy_id` and `order_id` null.
- Prefer selective filters while exploring large tables.

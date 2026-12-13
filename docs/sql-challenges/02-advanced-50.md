# Advanced SQL — 50 challenges

**Database:** `datahive` · **Schema:** `public` · **Engine:** PostgreSQL  

Push into windows, cohorts, funnels, gaps/islands, recursion, LATERAL, and performance-conscious patterns. Still one set-based query (CTEs fine) unless noted.

---

### A-01 · RFM segmentation
Build Recency / Frequency / Monetary for each customer from completed buys (recency = days since last order vs a fixed as-of date `2026-12-13`). Score each RFM component 1–5 with `NTILE(5)` and concatenate to an RFM string.  
**Skills:** windows, NTILE, multi-metric CTE

### A-02 · Customer cohort retention
Cohort = month of first completed order. For each cohort month and months-since-first (0..11), compute % of cohort customers who purchased again in that offset month.  
**Skills:** cohorting, date_trunc, retention matrix

### A-03 · Month-over-month GMV
Monthly completed GMV with MoM $ and % change using `LAG`.  
**Skills:** time series, LAG

### A-04 · Year-over-year category GMV
For each category and month, compare to same month previous year (`LAG(…, 12)` or self-join on year-month).  
**Skills:** YoY

### A-05 · Moving 7-order average
Per customer, order lines by date and compute moving average of `line_total` over current row and 6 preceding rows.  
**Skills:** window frame `ROWS BETWEEN`

### A-06 · Sessionize purchases (gaps & islands)
Treat a customer’s orders as one “shopping bout” if consecutive order dates are ≤ 7 days apart. Label bout_id and count bouts per customer.  
**Skills:** gaps-and-islands, LAG + cumulative sum

### A-07 · First and second purchase attributes
Per customer: first order_date, second order_date, days between, first category vs second category.  
**Skills:** ROW_NUMBER / LEAD, conditional joins

### A-08 · Product affinity (pairs)
Among orders with ≥ 2 lines, find top 30 product_id pairs bought together (same `order_id`), unordered pairs (`a < b`), with support count.  
**Skills:** self-join on order_id, combinatorial

### A-09 · Market basket lift (lite)
For the top 10 pairs from A-08, compute approximate lift vs independent frequency (pair_rate / (rate_a * rate_b)).  
**Skills:** probability-style SQL

### A-10 · Funnel: view→buy→return→complaint
Define funnel stages with available data: (1) customer exists, (2) has buy, (3) has return, (4) has product complaint. Counts and conversion rates stage-to-stage.  
**Skills:** funnel, LEFT JOIN aggregates

### A-11 · Survival-style warranty
For warranties, compute remaining days to `end_date` from as-of date; histogram buckets (expired / <30 / 30–90 / 90–365 / 365+).  
**Skills:** CASE banding, date math

### A-12 · Claim hazard by category
Rate of `status = 'claimed'` warranties per category vs all warranties in that category.  
**Skills:** ratio metrics

### A-13 · Repeat returners
Customers with ≥ 3 distinct return_ids; show their top return `reason` (mode) and total returned qty.  
**Skills:** mode via DISTINCT ON or array_agg

### A-14 · Return lag distribution
Days from buy `order_date` to `return_date`; percentiles p50/p90/p99 with `percentile_cont`.  
**Skills:** ordered-set aggregates

### A-15 · Percentage of order value returned
Per `order_id`, sum buy line_totals vs imputed return value (`return.quantity * buy.unit_price`); return rate. Flag orders > 50% returned.  
**Skills:** dual aggregation, careful joins

### A-16 · Complaint after return sequence
Customers who filed a product complaint on a `buy_id` that also has a return, with complaint_date ≥ return_date. Count and sample 20.  
**Skills:** multi-event sequencing

### A-17 · Service complaint without buy — abuse?
Among service complaints with NULL buy_id, what share of those customers still have other buys elsewhere?  
**Skills:** NULL semantics, EXISTS

### A-18 · Net promoter-ish proxy
Define “detractor” = customer with any escalated complaint (product or service) or ≥2 returns; “passive” = exactly one return and no escalation; else “promoter” among buyers. Distribution.  
**Skills:** classification CTE

### A-19 · Offer stacking conflict
True overlap: same `product_id`, two offers with overlapping `[start_date, end_date]` and both in (`active`,`scheduled`). List conflicting offer_id pairs.  
**Skills:** interval overlap self-join

### A-20 · Best offer as-of purchase
For each buy line, find the offer (if any) for that product active on `order_date` with the highest effective discount; break ties by offer_id. Use `LATERAL` or window.  
**Skills:** LATERAL / DISTINCT ON

### A-21 · Discounted GMV estimate
Using A-20 logic, estimate GMV if the best active percent/amount offer applied (cap at line_total). Compare to raw GMV.  
**Skills:** pricing logic in SQL

### A-22 · Price vs catalog drift
Compare buy `unit_price` to product `price`; summarize % of lines where unit_price differs by > 5%.  
**Skills:** relative difference

### A-23 · Margin leakage
Completed lines: `(unit_price - cost) * quantity` as margin using catalog `cost`. Categories with lowest total margin despite high GMV.  
**Skills:** economic metrics

### A-24 · ABC inventory (revenue)
Rank products by completed GMV; cumulative % of GMV; label A (≤80%), B (≤95%), C (rest).  
**Skills:** cumulative window + bands

### A-25 · Slow movers
Active products with no completed sale in the last 365 days before as-of `2026-12-13`, yet `stock_qty > 100`.  
**Skills:** anti-join with date bound

### A-26 · Stock cover proxy
For each product, avg daily completed qty over last 180 days (as-of fixed date); `stock_qty / NULLIF(avg_daily,0)` as days cover. Top/bottom 20.  
**Skills:** rate metrics

### A-27 · Customer lifetime value (simple)
Per customer: lifespan days (first→last completed order), total GMV, GMV per active day. Top 50 by GMV/day with lifespan ≥ 30.  
**Skills:** lifetime metrics

### A-28 · Churn proxy label
Label buyer as churned if last completed order older than 365 days before as-of date and customer.status isn’t already `churned`. Compare SQL label vs `status` column agreement rate.  
**Skills:** labeling vs stored attribute

### A-29 · State migration
Among customers whose status is `churned`, what fraction still have a completed buy after their… (no status history — instead: churned customers who purchased in 2025–2026). Data-quality style insight.  
**Skills:** inconsistent state detection

### A-30 · Payment success proxy
Cancellation/refund rate by `payment_method` with Wilson-style caution: also show volume; require methods with ≥ 1000 lines.  
**Skills:** rates with volume floor

### A-31 · Pivot payment × status
Crosstab counts of payment_method vs order_status (dynamic CASE pivot).  
**Skills:** wide pivot

### A-32 · JSON build for order ticket
For 10 sample `order_id`s, build `jsonb_build_object` / `json_agg` of line items (product_id, qty, line_total).  
**Skills:** JSON aggregation

### A-33 · Array agg categories per customer
Per customer, distinct categories purchased (completed) as a sorted array; customers with ≥ 5 categories.  
**Skills:** `ARRAY_AGG(DISTINCT … ORDER BY …)`

### A-34 · Recursive category rollup (synthetic)
Using `generate_series` or a small recursive CTE that walks year 2000→2026, left join monthly GMV so missing months appear as 0.  
**Skills:** recursive CTE or generate_series spine

### A-35 · Calendar spine sales
Daily completed GMV for 2024 with zeros for days without sales (`generate_series` + LEFT JOIN).  
**Skills:** time spine

### A-36 · Median and MAD of line_total
Overall median line_total and median absolute deviation.  
**Skills:** `percentile_cont`, nested aggregates

### A-37 · Outlier lines
Lines with `line_total` > mean + 3*stddev (completed only). Count and % of GMV they represent.  
**Skills:** sigma outliers

### A-38 · Rank dense vs row_number ties
Demonstrate products with identical price in a category: show `RANK`, `DENSE_RANK`, `ROW_NUMBER` side by side for one category.  
**Skills:** ranking semantics

### A-39 · Top-N per group (lateral)
For each category, top 3 products by completed GMV using `LATERAL` or window filter.  
**Skills:** top-N-per-group

### A-40 · Exclusion — bought A never B
Customers who bought category `mobile` but never `laptop` (completed).  
**Skills:** relational division / anti-pattern

### A-41 · Relational division — bought all of set
Customers who purchased at least one completed line in every one of: `mobile`, `laptop`, `TV`.  
**Skills:** HAVING COUNT DISTINCT = 3

### A-42 · Graph-ish: complaint–return–buy triangle
Count buy_ids that simultaneously have a return and a product complaint.  
**Skills:** multi-presence

### A-43 · Window + FILTER combo
Per customer: total lines, completed lines, refunded lines using window `COUNT(*) FILTER` partitioned by customer (result grain = buy line).  
**Skills:** window FILTER

### A-44 · Deduplicate dirty orders
Assume possible duplicate lines: same customer_id, product_id, order_date, quantity — keep lowest buy_id via window; report how many would be dropped (synthetic check even if few).  
**Skills:** dedupe pattern

### A-45 · Explain-friendly rewrite
Write two equivalent queries for “top 10 products by completed GMV”: (1) GROUP BY + ORDER BY LIMIT, (2) window RANK. Note which you prefer and why (comment in SQL). Run `EXPLAIN (ANALYZE, BUFFERS)` mentally or in UI.  
**Skills:** plan awareness

### A-46 · Partial index hypothetical
Propose (in comments) a partial index supporting “open product complaints by date”. Write the query that would use it and the `CREATE INDEX` statement (do not require applying in prod).  
**Skills:** indexing design

### A-47 · Serializable conflict scenario (reasoning + SQL)
Write a transaction script (comments + SQL) showing two sessions adjusting `stock_qty` for the same product; what isolation level prevents lost updates? Include the safe `UPDATE … WHERE stock_qty >= :qty`.  
**Skills:** concurrency

### A-48 · SCD-ish offer history
Treat offers as versions: for each product, reconstruct timeline of offer status changes ordered by start_date; compute days each offer was the “current” one until next start.  
**Skills:** LEAD timeline

### A-49 · Multi-grain fact validation
Assert that sum of line_total at buy grain equals sum of per-order totals you roll up — write a single query returning `buy_grain_gmv`, `order_grain_gmv`, `delta`.  
**Skills:** reconciliation

### A-50 · Capstone dashboard SQL
One script with multiple CTEs ending in several final SELECTs (or a UNION ALL with `section` labels) covering: (a) MTD GMV vs prior MTD, (b) top 5 categories, (c) return rate, (d) open complaints, (e) active offer count. As-of `2026-12-13`.  
**Skills:** analytics engineering capstone

---

## Suggested practice order

`A-01→A-07` customer behavior → `A-08→A-18` affinity/funnel/quality → `A-19→A-26` pricing/inventory → `A-27→A-37` LTV/stats → `A-38→A-50` patterns, plans, capstone.

## Notes for this dataset

- `order_id` is **not** unique — always aggregate carefully.
- Service complaints may have **both** `buy_id` and `order_id` null.
- Large tables: prefer selective filters and aggregations; use `LIMIT` while exploring.
- Freeze “today” as `DATE '2026-12-13'` for reproducible answers across machines.

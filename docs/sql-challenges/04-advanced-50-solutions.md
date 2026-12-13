# Advanced SQL — 50 solution queries

**Database:** `datahive` · **Schema:** `public`  
Reference challenges: [02-advanced-50.md](02-advanced-50.md)

```sql
SET search_path TO public;
```

As-of date used where needed: `DATE '2026-12-13'`. These are reference solutions; equivalent formulations are fine.

---

### A-01 · RFM segmentation

Frequency uses COUNT(DISTINCT order_id). R is inverted so recent buyers score higher.

```sql
WITH base AS (
  SELECT
    customer_id,
    (DATE '2026-12-13' - MAX(order_date)) AS recency_days,
    COUNT(DISTINCT order_id) AS frequency,
    SUM(line_total) AS monetary
  FROM ecom_buy_products_tbl
  WHERE order_status = 'completed'
  GROUP BY customer_id
),
scored AS (
  SELECT
    customer_id,
    recency_days,
    frequency,
    monetary,
    NTILE(5) OVER (ORDER BY recency_days ASC) AS r,  -- lower recency_days => higher R
    NTILE(5) OVER (ORDER BY frequency DESC) AS f,
    NTILE(5) OVER (ORDER BY monetary DESC) AS m
  FROM base
)
SELECT
  customer_id,
  r,
  f,
  m,
  r::text || f::text || m::text AS rfm_code
FROM scored
ORDER BY rfm_code DESC, customer_id;
```

### A-02 · Customer cohort retention

```sql
WITH first_orders AS (
  SELECT
    customer_id,
    DATE_TRUNC('month', MIN(order_date))::date AS cohort_month
  FROM ecom_buy_products_tbl
  WHERE order_status = 'completed'
  GROUP BY customer_id
),
activity AS (
  SELECT DISTINCT
    b.customer_id,
    DATE_TRUNC('month', b.order_date)::date AS activity_month
  FROM ecom_buy_products_tbl b
  WHERE b.order_status = 'completed'
),
cohort_sizes AS (
  SELECT cohort_month, COUNT(*) AS cohort_size
  FROM first_orders
  GROUP BY cohort_month
),
retained AS (
  SELECT
    f.cohort_month,
    (
      EXTRACT(YEAR FROM age(a.activity_month, f.cohort_month)) * 12
      + EXTRACT(MONTH FROM age(a.activity_month, f.cohort_month))
    )::int AS month_offset,
    COUNT(DISTINCT f.customer_id) AS retained_customers
  FROM first_orders f
  JOIN activity a ON a.customer_id = f.customer_id
  GROUP BY 1, 2
)
SELECT
  r.cohort_month,
  r.month_offset,
  cs.cohort_size,
  r.retained_customers,
  ROUND(100.0 * r.retained_customers / cs.cohort_size, 2) AS retention_pct
FROM retained r
JOIN cohort_sizes cs ON cs.cohort_month = r.cohort_month
WHERE r.month_offset BETWEEN 0 AND 11
ORDER BY r.cohort_month, r.month_offset;
```

### A-03 · Month-over-month GMV

```sql
WITH monthly AS (
  SELECT
    DATE_TRUNC('month', order_date)::date AS month_start,
    SUM(line_total) AS gmv
  FROM ecom_buy_products_tbl
  WHERE order_status = 'completed'
  GROUP BY 1
)
SELECT
  month_start,
  gmv,
  LAG(gmv) OVER (ORDER BY month_start) AS prev_gmv,
  gmv - LAG(gmv) OVER (ORDER BY month_start) AS mom_delta,
  ROUND(
    100.0 * (gmv - LAG(gmv) OVER (ORDER BY month_start))
      / NULLIF(LAG(gmv) OVER (ORDER BY month_start), 0),
    2
  ) AS mom_pct
FROM monthly
ORDER BY month_start;
```

### A-04 · Year-over-year category GMV

Keeps null gmv_ly for the first year of each category; filter `WHERE gmv_ly IS NOT NULL` if desired.

```sql
WITH monthly AS (
  SELECT
    p.category,
    DATE_TRUNC('month', b.order_date)::date AS year_month,
    SUM(b.line_total) AS gmv
  FROM ecom_buy_products_tbl b
  JOIN ecom_products_tbl p ON p.product_id = b.product_id
  WHERE b.order_status = 'completed'
  GROUP BY 1, 2
)
SELECT
  category,
  year_month,
  gmv,
  LAG(gmv, 12) OVER (
    PARTITION BY category
    ORDER BY year_month
  ) AS gmv_ly,
  ROUND(
    100.0 * (gmv - LAG(gmv, 12) OVER (PARTITION BY category ORDER BY year_month))
      / NULLIF(LAG(gmv, 12) OVER (PARTITION BY category ORDER BY year_month), 0),
    2
  ) AS yoy_pct
FROM monthly
ORDER BY category, year_month;
```

### A-05 · Moving 7-order average

```sql
WITH pick AS (
  SELECT customer_id
  FROM ecom_buy_products_tbl
  GROUP BY customer_id
  ORDER BY COUNT(*) DESC
  LIMIT 1
)
SELECT
  b.buy_id,
  b.order_date,
  b.line_total,
  ROUND(
    AVG(b.line_total) OVER (
      ORDER BY b.order_date, b.buy_id
      ROWS BETWEEN 6 PRECEDING AND CURRENT ROW
    ),
    2
  ) AS moving_avg_7
FROM ecom_buy_products_tbl b
JOIN pick p ON p.customer_id = b.customer_id
ORDER BY b.order_date, b.buy_id;
```

### A-06 · Sessionize purchases (gaps & islands)

```sql
WITH order_days AS (
  SELECT DISTINCT customer_id, order_date
  FROM ecom_buy_products_tbl
),
flagged AS (
  SELECT
    customer_id,
    order_date,
    CASE
      WHEN LAG(order_date) OVER (PARTITION BY customer_id ORDER BY order_date) IS NULL THEN 1
      WHEN order_date - LAG(order_date) OVER (PARTITION BY customer_id ORDER BY order_date) > 7 THEN 1
      ELSE 0
    END AS is_new_bout
  FROM order_days
),
bouted AS (
  SELECT
    customer_id,
    order_date,
    SUM(is_new_bout) OVER (
      PARTITION BY customer_id
      ORDER BY order_date
    ) AS bout_id
  FROM flagged
)
SELECT
  customer_id,
  COUNT(DISTINCT bout_id) AS bout_count,
  MIN(order_date) AS first_order_date,
  MAX(order_date) AS last_order_date
FROM bouted
GROUP BY customer_id
ORDER BY bout_count DESC, customer_id;
```

### A-07 · First and second purchase attributes

```sql
WITH completed AS (
  SELECT b.*, p.category
  FROM ecom_buy_products_tbl b
  JOIN ecom_products_tbl p ON p.product_id = b.product_id
  WHERE b.order_status = 'completed'
),
order_level AS (
  SELECT DISTINCT ON (customer_id, order_date)
    customer_id,
    order_date,
    category
  FROM completed
  ORDER BY customer_id, order_date, buy_id
),
ranked AS (
  SELECT
    customer_id,
    order_date,
    category,
    ROW_NUMBER() OVER (PARTITION BY customer_id ORDER BY order_date) AS rn
  FROM order_level
)
SELECT
  f.customer_id,
  f.order_date AS first_order_date,
  s.order_date AS second_order_date,
  (s.order_date - f.order_date) AS days_between,
  f.category AS first_category,
  s.category AS second_category
FROM ranked f
JOIN ranked s
  ON s.customer_id = f.customer_id
 AND f.rn = 1
 AND s.rn = 2
ORDER BY f.customer_id;
```

### A-08 · Product affinity pairs

```sql
WITH multi AS (
  SELECT order_id
  FROM ecom_buy_products_tbl
  GROUP BY order_id
  HAVING COUNT(DISTINCT product_id) >= 2
),
order_products AS (
  SELECT DISTINCT b.order_id, b.product_id
  FROM ecom_buy_products_tbl b
  JOIN multi m ON m.order_id = b.order_id
)
SELECT
  a.product_id AS product_a,
  b.product_id AS product_b,
  COUNT(*) AS support_count
FROM order_products a
JOIN order_products b
  ON a.order_id = b.order_id
 AND a.product_id < b.product_id
GROUP BY a.product_id, b.product_id
ORDER BY support_count DESC, product_a, product_b
LIMIT 30;
```

### A-09 · Market basket lift (lite)

Denominator is distinct order_id (transactions).

```sql
WITH multi AS (
  SELECT order_id
  FROM ecom_buy_products_tbl
  GROUP BY order_id
  HAVING COUNT(DISTINCT product_id) >= 2
),
order_products AS (
  SELECT DISTINCT b.order_id, b.product_id
  FROM ecom_buy_products_tbl b
  JOIN multi m ON m.order_id = b.order_id
),
totals AS (
  SELECT COUNT(DISTINCT order_id)::numeric AS n_orders FROM order_products
),
item_freq AS (
  SELECT product_id, COUNT(DISTINCT order_id)::numeric AS cnt
  FROM order_products
  GROUP BY product_id
),
pairs AS (
  SELECT
    a.product_id AS product_a,
    b.product_id AS product_b,
    COUNT(*)::numeric AS support_count
  FROM order_products a
  JOIN order_products b
    ON a.order_id = b.order_id
   AND a.product_id < b.product_id
  GROUP BY a.product_id, b.product_id
),
top_pairs AS (
  SELECT * FROM pairs
  ORDER BY support_count DESC
  LIMIT 10
)
SELECT
  tp.product_a,
  tp.product_b,
  tp.support_count,
  ROUND(
    (tp.support_count / t.n_orders)
      / NULLIF((fa.cnt / t.n_orders) * (fb.cnt / t.n_orders), 0),
    4
  ) AS lift
FROM top_pairs tp
CROSS JOIN totals t
JOIN item_freq fa ON fa.product_id = tp.product_a
JOIN item_freq fb ON fb.product_id = tp.product_b
ORDER BY tp.support_count DESC;
```

### A-10 · Funnel buy→return→complaint

```sql
WITH stages AS (
  SELECT 1 AS stage_no, 'customers'::text AS stage, COUNT(*) AS customers
  FROM ecom_customer_tbl
  UNION ALL
  SELECT 2, 'with_buy', COUNT(DISTINCT customer_id)
  FROM ecom_buy_products_tbl
  UNION ALL
  SELECT 3, 'with_return', COUNT(DISTINCT customer_id)
  FROM ecom_return_products_tbl
  UNION ALL
  SELECT 4, 'with_product_complaint', COUNT(DISTINCT customer_id)
  FROM ecom_product_complaints_tbl
)
SELECT
  stage_no,
  stage,
  customers,
  ROUND(
    100.0 * customers / NULLIF(LAG(customers) OVER (ORDER BY stage_no), 0),
    2
  ) AS conversion_from_previous_pct
FROM stages
ORDER BY stage_no;
```

### A-11 · Survival-style warranty

```sql
WITH banded AS (
  SELECT
    CASE
      WHEN end_date - DATE '2026-12-13' < 0 THEN 'expired'
      WHEN end_date - DATE '2026-12-13' < 30 THEN '<30'
      WHEN end_date - DATE '2026-12-13' <= 90 THEN '30-90'
      WHEN end_date - DATE '2026-12-13' <= 365 THEN '90-365'
      ELSE '365+'
    END AS band
  FROM ecom_product_warranty_tbl
)
SELECT
  band,
  COUNT(*) AS warranty_count
FROM banded
GROUP BY band
ORDER BY
  CASE band
    WHEN 'expired' THEN 1
    WHEN '<30' THEN 2
    WHEN '30-90' THEN 3
    WHEN '90-365' THEN 4
    ELSE 5
  END;
```

### A-12 · Claim hazard by category

```sql
SELECT
  p.category,
  COUNT(*) AS warranties,
  COUNT(*) FILTER (WHERE w.status = 'claimed') AS claimed,
  ROUND(
    100.0 * COUNT(*) FILTER (WHERE w.status = 'claimed') / COUNT(*),
    2
  ) AS claim_rate_pct
FROM ecom_product_warranty_tbl w
JOIN ecom_products_tbl p ON p.product_id = w.product_id
GROUP BY p.category
HAVING COUNT(*) >= 100
ORDER BY claim_rate_pct DESC;
```

### A-13 · Repeat returners

```sql
WITH heavy AS (
  SELECT
    customer_id,
    COUNT(DISTINCT return_id) AS returns,
    SUM(quantity) AS total_return_qty
  FROM ecom_return_products_tbl
  GROUP BY customer_id
  HAVING COUNT(DISTINCT return_id) >= 3
),
reason_counts AS (
  SELECT
    r.customer_id,
    r.reason,
    COUNT(*) AS reason_cnt,
    ROW_NUMBER() OVER (
      PARTITION BY r.customer_id
      ORDER BY COUNT(*) DESC, r.reason
    ) AS rn
  FROM ecom_return_products_tbl r
  JOIN heavy h ON h.customer_id = r.customer_id
  GROUP BY r.customer_id, r.reason
)
SELECT
  h.customer_id,
  c.full_name,
  h.returns,
  h.total_return_qty,
  rc.reason AS top_reason
FROM heavy h
JOIN ecom_customer_tbl c ON c.customer_id = h.customer_id
JOIN reason_counts rc ON rc.customer_id = h.customer_id AND rc.rn = 1
ORDER BY h.returns DESC, h.customer_id;
```

### A-14 · Return lag distribution

```sql
WITH lags AS (
  SELECT
    (r.return_date - b.order_date) AS lag_days
  FROM ecom_return_products_tbl r
  JOIN ecom_buy_products_tbl b ON b.buy_id = r.buy_id
  WHERE r.return_date >= b.order_date
)
SELECT
  ROUND(percentile_cont(0.50) WITHIN GROUP (ORDER BY lag_days)::numeric, 2) AS p50,
  ROUND(percentile_cont(0.90) WITHIN GROUP (ORDER BY lag_days)::numeric, 2) AS p90,
  ROUND(percentile_cont(0.99) WITHIN GROUP (ORDER BY lag_days)::numeric, 2) AS p99
FROM lags;
```

### A-15 · Percentage of order value returned

```sql
WITH order_gmv AS (
  SELECT
    order_id,
    SUM(line_total) AS order_gmv
  FROM ecom_buy_products_tbl
  GROUP BY order_id
),
returned_value AS (
  SELECT
    r.order_id,
    SUM(r.quantity * b.unit_price) AS returned_value
  FROM ecom_return_products_tbl r
  JOIN ecom_buy_products_tbl b ON b.buy_id = r.buy_id
  GROUP BY r.order_id
)
SELECT
  o.order_id,
  o.order_gmv,
  COALESCE(rv.returned_value, 0) AS returned_value,
  ROUND(
    100.0 * COALESCE(rv.returned_value, 0) / NULLIF(o.order_gmv, 0),
    2
  ) AS return_pct,
  (100.0 * COALESCE(rv.returned_value, 0) / NULLIF(o.order_gmv, 0)) > 50 AS high_return_flag
FROM order_gmv o
LEFT JOIN returned_value rv ON rv.order_id = o.order_id
ORDER BY return_pct DESC NULLS LAST, o.order_id;
```

### A-16 · Complaint after return sequence

```sql
WITH matched AS (
  SELECT
    r.buy_id,
    r.return_date,
    pc.complaint_date,
    pc.complaint_type
  FROM ecom_return_products_tbl r
  JOIN ecom_product_complaints_tbl pc ON pc.buy_id = r.buy_id
  WHERE pc.complaint_date >= r.return_date
)
SELECT COUNT(DISTINCT buy_id) AS buy_ids_with_return_then_complaint
FROM matched;

SELECT
  buy_id,
  return_date,
  complaint_date,
  complaint_type
FROM matched
ORDER BY complaint_date DESC
LIMIT 20;
```

### A-17 · Service complaint without buy

```sql
WITH untethered AS (
  SELECT *
  FROM ecom_service_complaints_tbl
  WHERE buy_id IS NULL
)
SELECT
  COUNT(*) AS untethered_complaints,
  COUNT(*) FILTER (
    WHERE EXISTS (
      SELECT 1
      FROM ecom_buy_products_tbl b
      WHERE b.customer_id = u.customer_id
    )
  ) AS with_other_buys,
  ROUND(
    100.0 * COUNT(*) FILTER (
      WHERE EXISTS (
        SELECT 1 FROM ecom_buy_products_tbl b WHERE b.customer_id = u.customer_id
      )
    ) / NULLIF(COUNT(*), 0),
    2
  ) AS pct
FROM untethered u;
```

### A-18 · Detractor / promoter proxy

```sql
WITH buyers AS (
  SELECT DISTINCT customer_id
  FROM ecom_buy_products_tbl
),
return_counts AS (
  SELECT customer_id, COUNT(DISTINCT return_id) AS returns
  FROM ecom_return_products_tbl
  GROUP BY customer_id
),
escalated AS (
  SELECT DISTINCT customer_id
  FROM ecom_product_complaints_tbl
  WHERE status = 'escalated'
  UNION
  SELECT DISTINCT customer_id
  FROM ecom_service_complaints_tbl
  WHERE status = 'escalated'
),
labeled AS (
  SELECT
    b.customer_id,
    CASE
      WHEN e.customer_id IS NOT NULL OR COALESCE(rc.returns, 0) >= 2 THEN 'detractor'
      WHEN COALESCE(rc.returns, 0) = 1 AND e.customer_id IS NULL THEN 'passive'
      ELSE 'promoter'
    END AS segment
  FROM buyers b
  LEFT JOIN return_counts rc ON rc.customer_id = b.customer_id
  LEFT JOIN escalated e ON e.customer_id = b.customer_id
)
SELECT
  segment,
  COUNT(*) AS customers,
  ROUND(100.0 * COUNT(*) / SUM(COUNT(*)) OVER (), 2) AS pct
FROM labeled
GROUP BY segment
ORDER BY customers DESC;
```

### A-19 · Offer stacking conflict

```sql
SELECT
  a.product_id,
  a.offer_id AS offer_id_a,
  b.offer_id AS offer_id_b,
  a.start_date AS start_a,
  a.end_date AS end_a,
  b.start_date AS start_b,
  b.end_date AS end_b
FROM ecom_products_offers_tbl a
JOIN ecom_products_offers_tbl b
  ON a.product_id = b.product_id
 AND a.offer_id < b.offer_id
 AND a.start_date <= b.end_date
 AND b.start_date <= a.end_date
WHERE a.status IN ('active', 'scheduled')
  AND b.status IN ('active', 'scheduled')
ORDER BY a.product_id, a.offer_id, b.offer_id;
```

### A-20 · Best offer as-of purchase

Sample limited to 1000 rows for exploration; remove LIMIT for full result.

```sql
SELECT
  b.buy_id,
  b.product_id,
  b.order_date,
  o.offer_id,
  o.discount_type,
  o.discount_pct,
  o.discount_amount
FROM ecom_buy_products_tbl b
LEFT JOIN LATERAL (
  SELECT o.*
  FROM ecom_products_offers_tbl o
  WHERE o.product_id = b.product_id
    AND o.start_date <= b.order_date
    AND o.end_date >= b.order_date
  ORDER BY
    CASE
      WHEN o.discount_type = 'percent' THEN o.discount_pct
      ELSE NULL
    END DESC NULLS LAST,
    CASE
      WHEN o.discount_type = 'amount' THEN o.discount_amount
      ELSE NULL
    END DESC NULLS LAST,
    o.offer_id
  LIMIT 1
) o ON TRUE
ORDER BY b.buy_id
LIMIT 1000;
```

### A-21 · Discounted GMV estimate

```sql
WITH lines AS (
  SELECT
    b.buy_id,
    b.quantity,
    b.line_total,
    o.discount_type,
    o.discount_pct,
    o.discount_amount
  FROM ecom_buy_products_tbl b
  LEFT JOIN LATERAL (
    SELECT o.*
    FROM ecom_products_offers_tbl o
    WHERE o.product_id = b.product_id
      AND o.start_date <= b.order_date
      AND o.end_date >= b.order_date
    ORDER BY
      CASE WHEN o.discount_type = 'percent' THEN o.discount_pct END DESC NULLS LAST,
      CASE WHEN o.discount_type = 'amount' THEN o.discount_amount END DESC NULLS LAST,
      o.offer_id
    LIMIT 1
  ) o ON TRUE
  WHERE b.order_status = 'completed'
),
priced AS (
  SELECT
    line_total,
    CASE
      WHEN discount_type = 'percent' THEN line_total * (1 - discount_pct / 100.0)
      WHEN discount_type = 'amount' THEN GREATEST(line_total - discount_amount * quantity, 0)
      ELSE line_total
    END AS discounted_line_total
  FROM lines
)
SELECT
  SUM(line_total) AS raw_gmv,
  SUM(discounted_line_total) AS estimated_discounted_gmv,
  SUM(line_total) - SUM(discounted_line_total) AS estimated_discount
FROM priced;
```

### A-22 · Price vs catalog drift

```sql
WITH diffs AS (
  SELECT
    ABS(b.unit_price - p.price) / NULLIF(p.price, 0) AS pct_diff
  FROM ecom_buy_products_tbl b
  JOIN ecom_products_tbl p ON p.product_id = b.product_id
)
SELECT
  ROUND(100.0 * COUNT(*) FILTER (WHERE pct_diff > 0.05) / COUNT(*), 2) AS pct_lines_over_5pct_diff,
  ROUND(AVG(pct_diff)::numeric, 4) AS avg_pct_diff
FROM diffs;
```

### A-23 · Margin leakage

```sql
SELECT
  p.category,
  SUM(b.line_total) AS gmv,
  SUM((b.unit_price - p.cost) * b.quantity) AS margin,
  ROUND(
    100.0 * SUM((b.unit_price - p.cost) * b.quantity) / NULLIF(SUM(b.line_total), 0),
    2
  ) AS margin_pct
FROM ecom_buy_products_tbl b
JOIN ecom_products_tbl p ON p.product_id = b.product_id
WHERE b.order_status = 'completed'
GROUP BY p.category
ORDER BY gmv DESC;
```

### A-24 · ABC inventory (revenue)

```sql
WITH product_gmv AS (
  SELECT
    b.product_id,
    SUM(b.line_total) AS gmv
  FROM ecom_buy_products_tbl b
  WHERE b.order_status = 'completed'
  GROUP BY b.product_id
),
ranked AS (
  SELECT
    product_id,
    gmv,
    SUM(gmv) OVER () AS total_gmv,
    SUM(gmv) OVER (ORDER BY gmv DESC, product_id) AS running_gmv
  FROM product_gmv
),
labeled AS (
  SELECT
    product_id,
    gmv,
    CASE
      WHEN running_gmv / total_gmv <= 0.80 THEN 'A'
      WHEN running_gmv / total_gmv <= 0.95 THEN 'B'
      ELSE 'C'
    END AS abc_class
  FROM ranked
)
SELECT
  abc_class,
  COUNT(*) AS product_count,
  SUM(gmv) AS gmv
FROM labeled
GROUP BY abc_class
ORDER BY abc_class;
```

### A-25 · Slow movers

```sql
SELECT
  p.product_id,
  p.product_name,
  p.category,
  p.stock_qty
FROM ecom_products_tbl p
WHERE p.status = 'active'
  AND p.stock_qty > 100
  AND NOT EXISTS (
    SELECT 1
    FROM ecom_buy_products_tbl b
    WHERE b.product_id = p.product_id
      AND b.order_status = 'completed'
      AND b.order_date >= DATE '2026-12-13' - 365
  )
ORDER BY p.stock_qty DESC, p.product_id;
```

### A-26 · Stock cover proxy

Top 20 and bottom 20 concatenated; add a `which` label CTE if you want them marked.

```sql
WITH sales AS (
  SELECT
    product_id,
    SUM(quantity)::numeric / 180.0 AS avg_daily_qty
  FROM ecom_buy_products_tbl
  WHERE order_status = 'completed'
    AND order_date >= DATE '2026-12-13' - 180
    AND order_date <= DATE '2026-12-13'
  GROUP BY product_id
),
cover AS (
  SELECT
    p.product_id,
    p.product_name,
    p.stock_qty,
    s.avg_daily_qty,
    p.stock_qty / NULLIF(s.avg_daily_qty, 0) AS days_cover
  FROM ecom_products_tbl p
  JOIN sales s ON s.product_id = p.product_id
  WHERE s.avg_daily_qty > 0
)
(
  SELECT * FROM cover ORDER BY days_cover DESC LIMIT 20
)
UNION ALL
(
  SELECT * FROM cover ORDER BY days_cover ASC LIMIT 20
);
```

### A-27 · Simple customer LTV

```sql
WITH life AS (
  SELECT
    b.customer_id,
    MIN(b.order_date) AS first_dt,
    MAX(b.order_date) AS last_dt,
    SUM(b.line_total) AS gmv
  FROM ecom_buy_products_tbl b
  WHERE b.order_status = 'completed'
  GROUP BY b.customer_id
),
scored AS (
  SELECT
    customer_id,
    gmv,
    (last_dt - first_dt) AS lifespan_days,
    gmv / NULLIF((last_dt - first_dt), 0) AS gmv_per_day
  FROM life
  WHERE (last_dt - first_dt) >= 30
)
SELECT
  s.customer_id,
  c.full_name,
  s.gmv,
  s.lifespan_days,
  ROUND(s.gmv_per_day, 2) AS gmv_per_day
FROM scored s
JOIN ecom_customer_tbl c ON c.customer_id = s.customer_id
ORDER BY s.gmv_per_day DESC
LIMIT 50;
```

### A-28 · Churn proxy label

```sql
WITH last_buy AS (
  SELECT
    customer_id,
    MAX(order_date) AS last_order_date
  FROM ecom_buy_products_tbl
  WHERE order_status = 'completed'
  GROUP BY customer_id
),
labeled AS (
  SELECT
    c.customer_id,
    c.status,
    lb.last_order_date,
    (lb.last_order_date < DATE '2026-12-13' - 365) AS behaviorally_churned,
    (c.status = 'churned') AS status_churned
  FROM ecom_customer_tbl c
  JOIN last_buy lb ON lb.customer_id = c.customer_id
)
SELECT
  COUNT(*) FILTER (WHERE behaviorally_churned AND status_churned) AS both,
  COUNT(*) FILTER (WHERE behaviorally_churned AND NOT status_churned) AS behavior_only,
  COUNT(*) FILTER (WHERE NOT behaviorally_churned AND status_churned) AS status_only,
  COUNT(*) FILTER (WHERE NOT behaviorally_churned AND NOT status_churned) AS neither
FROM labeled;
```

### A-29 · State migration inconsistency

```sql
WITH churned AS (
  SELECT customer_id
  FROM ecom_customer_tbl
  WHERE status = 'churned'
)
SELECT
  COUNT(*) AS churned_customers,
  COUNT(*) FILTER (
    WHERE EXISTS (
      SELECT 1
      FROM ecom_buy_products_tbl b
      WHERE b.customer_id = c.customer_id
        AND b.order_status = 'completed'
        AND b.order_date >= DATE '2025-01-01'
    )
  ) AS with_recent_buy,
  ROUND(
    100.0 * COUNT(*) FILTER (
      WHERE EXISTS (
        SELECT 1
        FROM ecom_buy_products_tbl b
        WHERE b.customer_id = c.customer_id
          AND b.order_status = 'completed'
          AND b.order_date >= DATE '2025-01-01'
      )
    ) / NULLIF(COUNT(*), 0),
    2
  ) AS pct
FROM churned c;
```

### A-30 · Payment cancel/refund rate

```sql
SELECT
  payment_method,
  COUNT(*) AS lines,
  COUNT(*) FILTER (WHERE order_status IN ('cancelled', 'refunded')) AS cancelled_or_refunded,
  ROUND(
    100.0 * COUNT(*) FILTER (WHERE order_status IN ('cancelled', 'refunded')) / COUNT(*),
    2
  ) AS rate_pct
FROM ecom_buy_products_tbl
GROUP BY payment_method
HAVING COUNT(*) >= 1000
ORDER BY rate_pct DESC;
```

### A-31 · Pivot payment × status

```sql
SELECT
  payment_method,
  COUNT(*) FILTER (WHERE order_status = 'processing') AS processing,
  COUNT(*) FILTER (WHERE order_status = 'shipped') AS shipped,
  COUNT(*) FILTER (WHERE order_status = 'completed') AS completed,
  COUNT(*) FILTER (WHERE order_status = 'cancelled') AS cancelled,
  COUNT(*) FILTER (WHERE order_status = 'refunded') AS refunded,
  COUNT(*) AS total
FROM ecom_buy_products_tbl
GROUP BY payment_method
ORDER BY payment_method;
```

### A-32 · JSON order ticket

```sql
WITH sample_orders AS (
  SELECT order_id
  FROM ecom_buy_products_tbl
  GROUP BY order_id
  ORDER BY order_id
  LIMIT 10
)
SELECT
  b.order_id,
  jsonb_build_object(
    'customer_id', MIN(b.customer_id),
    'items', jsonb_agg(
      jsonb_build_object(
        'buy_id', b.buy_id,
        'product_id', b.product_id,
        'quantity', b.quantity,
        'line_total', b.line_total
      )
      ORDER BY b.buy_id
    )
  ) AS ticket
FROM ecom_buy_products_tbl b
JOIN sample_orders s ON s.order_id = b.order_id
GROUP BY b.order_id
ORDER BY b.order_id;
```

### A-33 · Array agg categories per customer

```sql
SELECT
  b.customer_id,
  ARRAY_AGG(DISTINCT p.category ORDER BY p.category) AS categories,
  COUNT(DISTINCT p.category) AS category_count
FROM ecom_buy_products_tbl b
JOIN ecom_products_tbl p ON p.product_id = b.product_id
WHERE b.order_status = 'completed'
GROUP BY b.customer_id
HAVING COUNT(DISTINCT p.category) >= 5
ORDER BY category_count DESC, b.customer_id;
```

### A-34 · Year spine with recursive/series

```sql
WITH years AS (
  SELECT generate_series(2000, 2026) AS year
),
yearly AS (
  SELECT
    EXTRACT(YEAR FROM order_date)::int AS year,
    SUM(line_total) AS gmv
  FROM ecom_buy_products_tbl
  WHERE order_status = 'completed'
  GROUP BY 1
)
SELECT
  y.year,
  COALESCE(yy.gmv, 0) AS gmv
FROM years y
LEFT JOIN yearly yy ON yy.year = y.year
ORDER BY y.year;
```

### A-35 · Calendar spine daily sales

```sql
WITH days AS (
  SELECT generate_series(DATE '2024-01-01', DATE '2024-12-31', INTERVAL '1 day')::date AS day
),
daily AS (
  SELECT
    order_date AS day,
    SUM(line_total) AS gmv
  FROM ecom_buy_products_tbl
  WHERE order_status = 'completed'
    AND order_date BETWEEN DATE '2024-01-01' AND DATE '2024-12-31'
  GROUP BY order_date
)
SELECT
  d.day,
  COALESCE(g.gmv, 0) AS gmv
FROM days d
LEFT JOIN daily g ON g.day = d.day
ORDER BY d.day;
```

### A-36 · Median and MAD

```sql
WITH completed AS (
  SELECT line_total
  FROM ecom_buy_products_tbl
  WHERE order_status = 'completed'
),
med AS (
  SELECT percentile_cont(0.5) WITHIN GROUP (ORDER BY line_total) AS median_line_total
  FROM completed
)
SELECT
  ROUND(m.median_line_total::numeric, 2) AS median_line_total,
  ROUND(
    (
      SELECT percentile_cont(0.5) WITHIN GROUP (ORDER BY ABS(c.line_total - m.median_line_total))
      FROM completed c
    )::numeric,
    2
  ) AS mad
FROM med m;
```

### A-37 · Outlier lines (3σ)

```sql
WITH completed AS (
  SELECT *
  FROM ecom_buy_products_tbl
  WHERE order_status = 'completed'
),
stats AS (
  SELECT
    AVG(line_total) AS mean_lt,
    STDDEV_SAMP(line_total) AS sd_lt,
    SUM(line_total) AS total_gmv
  FROM completed
),
outliers AS (
  SELECT c.*
  FROM completed c
  CROSS JOIN stats s
  WHERE c.line_total > s.mean_lt + 3 * s.sd_lt
)
SELECT
  (SELECT COUNT(*) FROM outliers) AS outlier_count,
  (SELECT COALESCE(SUM(line_total), 0) FROM outliers) AS outlier_gmv,
  ROUND(
    100.0 * (SELECT COALESCE(SUM(line_total), 0) FROM outliers)
      / NULLIF((SELECT total_gmv FROM stats), 0),
    2
  ) AS outlier_gmv_pct_of_total;
```

### A-38 · RANK vs DENSE_RANK vs ROW_NUMBER

```sql
WITH pick AS (
  SELECT category
  FROM ecom_products_tbl
  GROUP BY category
  ORDER BY COUNT(*) DESC
  LIMIT 1
)
SELECT
  p.product_id,
  p.price,
  RANK() OVER (ORDER BY p.price DESC) AS rank_r,
  DENSE_RANK() OVER (ORDER BY p.price DESC) AS rank_d,
  ROW_NUMBER() OVER (ORDER BY p.price DESC, p.product_id) AS row_n
FROM ecom_products_tbl p
JOIN pick c ON c.category = p.category
ORDER BY p.price DESC, p.product_id
LIMIT 50;
```

### A-39 · Top-N per category

```sql
WITH product_gmv AS (
  SELECT
    p.category,
    p.product_id,
    p.product_name,
    SUM(b.line_total) AS gmv
  FROM ecom_buy_products_tbl b
  JOIN ecom_products_tbl p ON p.product_id = b.product_id
  WHERE b.order_status = 'completed'
  GROUP BY p.category, p.product_id, p.product_name
),
ranked AS (
  SELECT
    *,
    ROW_NUMBER() OVER (
      PARTITION BY category
      ORDER BY gmv DESC, product_id
    ) AS rn
  FROM product_gmv
)
SELECT category, product_id, product_name, gmv, rn
FROM ranked
WHERE rn <= 3
ORDER BY category, rn;
```

### A-40 · Bought mobile never laptop

```sql
SELECT
  c.customer_id,
  c.full_name
FROM ecom_customer_tbl c
WHERE EXISTS (
  SELECT 1
  FROM ecom_buy_products_tbl b
  JOIN ecom_products_tbl p ON p.product_id = b.product_id
  WHERE b.customer_id = c.customer_id
    AND b.order_status = 'completed'
    AND p.category = 'mobile'
)
AND NOT EXISTS (
  SELECT 1
  FROM ecom_buy_products_tbl b
  JOIN ecom_products_tbl p ON p.product_id = b.product_id
  WHERE b.customer_id = c.customer_id
    AND b.order_status = 'completed'
    AND p.category = 'laptop'
)
ORDER BY c.customer_id;
```

### A-41 · Bought all of a category set

```sql
SELECT
  c.customer_id,
  c.full_name
FROM ecom_customer_tbl c
JOIN ecom_buy_products_tbl b ON b.customer_id = c.customer_id
JOIN ecom_products_tbl p ON p.product_id = b.product_id
WHERE b.order_status = 'completed'
  AND p.category IN ('mobile', 'laptop', 'TV')
GROUP BY c.customer_id, c.full_name
HAVING COUNT(DISTINCT p.category) = 3
ORDER BY c.customer_id;
```

### A-42 · Return + complaint triangle

```sql
SELECT COUNT(*) AS buy_ids_with_return_and_complaint
FROM (
  SELECT r.buy_id
  FROM ecom_return_products_tbl r
  INTERSECT
  SELECT pc.buy_id
  FROM ecom_product_complaints_tbl pc
) x;

SELECT
  r.buy_id,
  TRUE AS has_return,
  TRUE AS has_complaint
FROM ecom_return_products_tbl r
JOIN ecom_product_complaints_tbl pc ON pc.buy_id = r.buy_id
GROUP BY r.buy_id
ORDER BY r.buy_id
LIMIT 50;
```

### A-43 · Window + FILTER combo

```sql
SELECT
  buy_id,
  customer_id,
  order_status,
  COUNT(*) OVER (PARTITION BY customer_id) AS cust_total_lines,
  COUNT(*) FILTER (WHERE order_status = 'completed') OVER (PARTITION BY customer_id) AS cust_completed_lines,
  COUNT(*) FILTER (WHERE order_status = 'refunded') OVER (PARTITION BY customer_id) AS cust_refunded_lines
FROM ecom_buy_products_tbl
ORDER BY customer_id, buy_id
LIMIT 100;
```

### A-44 · Deduplicate dirty orders

```sql
WITH ranked AS (
  SELECT
    buy_id,
    ROW_NUMBER() OVER (
      PARTITION BY customer_id, product_id, order_date, quantity
      ORDER BY buy_id
    ) AS rn
  FROM ecom_buy_products_tbl
)
SELECT
  COUNT(*) FILTER (WHERE rn > 1) AS would_drop
FROM ranked;
```

### A-45 · Two plans for top-10 GMV

Prefer approach 1 for a simple global top-N; approach 2 generalizes better to top-N-per-group.

```sql
-- Approach 1: GROUP BY + ORDER BY + LIMIT
SELECT
  b.product_id,
  SUM(b.line_total) AS gmv
FROM ecom_buy_products_tbl b
WHERE b.order_status = 'completed'
GROUP BY b.product_id
ORDER BY gmv DESC
LIMIT 10;

-- Approach 2: window rank then filter
WITH agg AS (
  SELECT
    product_id,
    SUM(line_total) AS gmv
  FROM ecom_buy_products_tbl
  WHERE order_status = 'completed'
  GROUP BY product_id
),
ranked AS (
  SELECT
    product_id,
    gmv,
    ROW_NUMBER() OVER (ORDER BY gmv DESC, product_id) AS rn
  FROM agg
)
SELECT product_id, gmv
FROM ranked
WHERE rn <= 10
ORDER BY rn;

-- Optional:
-- EXPLAIN (ANALYZE, BUFFERS)
-- <paste either query>
```

### A-46 · Partial index design

```sql
-- Target query
SELECT
  complaint_id,
  customer_id,
  product_id,
  complaint_date,
  complaint_type,
  status
FROM ecom_product_complaints_tbl
WHERE status IN ('open', 'in_progress', 'escalated')
ORDER BY complaint_date DESC;

-- Suggested partial index (run only if you intend to create it)
-- CREATE INDEX CONCURRENTLY ix_prod_complaints_openish_date
--   ON ecom_product_complaints_tbl (complaint_date DESC)
--   WHERE status IN ('open', 'in_progress', 'escalated');
```

### A-47 · Lost-update stock scenario

```sql
-- Session-safe decrement pattern (example values)
BEGIN;

UPDATE ecom_products_tbl
SET stock_qty = stock_qty - 1
WHERE product_id = 1
  AND stock_qty >= 1
RETURNING product_id, stock_qty;

-- If RETURNING is empty, another session consumed the last units.
COMMIT;

-- Notes:
-- * The AND stock_qty >= :qty predicate prevents negative stock under concurrent updates.
-- * READ COMMITTED is usually enough with this conditional UPDATE.
-- * SERIALIZABLE can abort one transaction on write skew; still keep the predicate.
```

### A-48 · Offer timeline with LEAD

```sql
WITH ordered AS (
  SELECT
    product_id,
    offer_id,
    start_date,
    end_date,
    LEAD(start_date) OVER (
      PARTITION BY product_id
      ORDER BY start_date, offer_id
    ) AS next_start
  FROM ecom_products_offers_tbl
)
SELECT
  product_id,
  offer_id,
  start_date,
  next_start,
  LEAST(end_date, COALESCE(next_start - 1, end_date)) AS effective_end,
  (
    LEAST(end_date, COALESCE(next_start - 1, end_date)) - start_date + 1
  ) AS days_effective
FROM ordered
ORDER BY product_id, start_date, offer_id;
```

### A-49 · Buy vs order grain reconciliation

```sql
WITH buy_grain AS (
  SELECT SUM(line_total) AS buy_grain_gmv
  FROM ecom_buy_products_tbl
),
order_grain AS (
  SELECT SUM(order_total) AS order_grain_gmv
  FROM (
    SELECT order_id, SUM(line_total) AS order_total
    FROM ecom_buy_products_tbl
    GROUP BY order_id
  ) o
)
SELECT
  b.buy_grain_gmv,
  o.order_grain_gmv,
  b.buy_grain_gmv - o.order_grain_gmv AS delta
FROM buy_grain b
CROSS JOIN order_grain o;
```

### A-50 · Capstone dashboard SQL

```sql
WITH
params AS (
  SELECT DATE '2026-12-13' AS as_of
),
mtd AS (
  SELECT
    DATE_TRUNC('month', p.as_of)::date AS month_start,
    COALESCE(SUM(b.line_total), 0) AS mtd_gmv
  FROM params p
  LEFT JOIN ecom_buy_products_tbl b
    ON b.order_status = 'completed'
   AND b.order_date >= DATE_TRUNC('month', p.as_of)
   AND b.order_date <= p.as_of
  GROUP BY 1
),
prior_mtd AS (
  SELECT
    COALESCE(SUM(b.line_total), 0) AS prior_mtd_gmv
  FROM params p
  JOIN ecom_buy_products_tbl b
    ON b.order_status = 'completed'
   AND b.order_date >= DATE_TRUNC('month', p.as_of) - INTERVAL '1 month'
   AND b.order_date < DATE_TRUNC('month', p.as_of)
),
top_cats AS (
  SELECT
    pr.category,
    SUM(b.line_total) AS gmv
  FROM params p
  JOIN ecom_buy_products_tbl b
    ON b.order_status = 'completed'
   AND b.order_date >= DATE_TRUNC('month', p.as_of)
   AND b.order_date <= p.as_of
  JOIN ecom_products_tbl pr ON pr.product_id = b.product_id
  GROUP BY pr.category
  ORDER BY gmv DESC
  LIMIT 5
),
return_rate AS (
  SELECT
    ROUND(
      100.0 * (SELECT COUNT(*) FROM ecom_return_products_tbl r
               JOIN params p ON r.return_date >= DATE_TRUNC('month', p.as_of)
                            AND r.return_date <= p.as_of)
        / NULLIF((
          SELECT COUNT(*) FROM ecom_buy_products_tbl b
          JOIN params p ON b.order_date >= DATE_TRUNC('month', p.as_of)
                       AND b.order_date <= p.as_of
        ), 0),
      2
    ) AS mtd_return_rate_pct
),
open_complaints AS (
  SELECT COUNT(*) AS open_product_complaints
  FROM ecom_product_complaints_tbl
  WHERE status IN ('open', 'in_progress', 'escalated')
),
active_offers AS (
  SELECT COUNT(*) AS active_offer_count
  FROM ecom_products_offers_tbl
  WHERE status = 'active'
)
SELECT 'a_mtd_vs_prior' AS section,
       jsonb_build_object(
         'mtd_gmv', m.mtd_gmv,
         'prior_mtd_gmv', pm.prior_mtd_gmv
       ) AS payload
FROM mtd m CROSS JOIN prior_mtd pm
UNION ALL
SELECT 'b_top5_categories',
       jsonb_agg(jsonb_build_object('category', category, 'gmv', gmv) ORDER BY gmv DESC)
FROM top_cats
UNION ALL
SELECT 'c_return_rate', jsonb_build_object('mtd_return_rate_pct', mtd_return_rate_pct)
FROM return_rate
UNION ALL
SELECT 'd_open_complaints', jsonb_build_object('open_product_complaints', open_product_complaints)
FROM open_complaints
UNION ALL
SELECT 'e_active_offers', jsonb_build_object('active_offer_count', active_offer_count)
FROM active_offers;
```


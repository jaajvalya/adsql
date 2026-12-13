# Intermediate SQL — 50 solution queries

**Database:** `datahive` · **Schema:** `public`  
Reference challenges: [01-intermediate-50.md](01-intermediate-50.md)

```sql
SET search_path TO public;
```

These are reference solutions. Equivalent formulations (e.g. `NOT EXISTS` vs `LEFT JOIN`) are fine.

---

### I-01 · Active customers by city

```sql
SELECT
  city,
  COUNT(*) AS active_customers
FROM ecom_customer_tbl
WHERE status = 'active'
GROUP BY city
ORDER BY active_customers DESC, city ASC;
```

### I-02 · Category catalog mix

```sql
SELECT
  category,
  COUNT(*) AS product_count,
  ROUND(AVG(price), 2) AS avg_price
FROM ecom_products_tbl
GROUP BY category
ORDER BY product_count DESC;
```

### I-03 · Brand margin snapshot

```sql
SELECT
  brand,
  COUNT(*) AS product_count,
  ROUND(AVG(price - cost), 2) AS avg_unit_margin
FROM ecom_products_tbl
GROUP BY brand
HAVING COUNT(*) >= 100
ORDER BY avg_unit_margin DESC;
```

### I-04 · Low-stock actives

```sql
SELECT
  product_id,
  product_name,
  category,
  stock_qty
FROM ecom_products_tbl
WHERE status = 'active'
  AND stock_qty < 50
ORDER BY stock_qty ASC, product_id ASC;
```

### I-05 · Signups in a year window

```sql
SELECT
  EXTRACT(YEAR FROM signup_date)::int AS signup_year,
  COUNT(*) AS customer_count
FROM ecom_customer_tbl
WHERE signup_date BETWEEN DATE '2020-01-01' AND DATE '2024-12-31'
GROUP BY EXTRACT(YEAR FROM signup_date)
ORDER BY signup_year;
```

### I-06 · Orders vs line items

```sql
SELECT
  COUNT(DISTINCT order_id) AS distinct_orders,
  COUNT(*) AS line_items
FROM ecom_buy_products_tbl;
```

### I-07 · Payment method mix

```sql
SELECT
  payment_method,
  COUNT(*) AS line_count,
  ROUND(100.0 * COUNT(*) / SUM(COUNT(*)) OVER (), 2) AS pct_of_lines
FROM ecom_buy_products_tbl
GROUP BY payment_method
ORDER BY line_count DESC;
```

### I-08 · Completed GMV by category

```sql
SELECT
  p.category,
  SUM(b.line_total) AS gmv
FROM ecom_buy_products_tbl b
JOIN ecom_products_tbl p ON p.product_id = b.product_id
WHERE b.order_status = 'completed'
GROUP BY p.category
ORDER BY gmv DESC;
```

### I-09 · Top 20 customers by spend

```sql
SELECT
  c.customer_id,
  c.full_name,
  SUM(b.line_total) AS gmv
FROM ecom_buy_products_tbl b
JOIN ecom_customer_tbl c ON c.customer_id = b.customer_id
WHERE b.order_status = 'completed'
GROUP BY c.customer_id, c.full_name
ORDER BY gmv DESC
LIMIT 20;
```

### I-10 · Customers with no purchases

```sql
SELECT
  c.customer_id,
  c.full_name,
  c.email,
  c.signup_date,
  c.status
FROM ecom_customer_tbl c
WHERE NOT EXISTS (
  SELECT 1
  FROM ecom_buy_products_tbl b
  WHERE b.customer_id = c.customer_id
);
```

### I-11 · Products never sold

```sql
SELECT
  p.product_id,
  p.product_name,
  p.category,
  p.brand,
  p.status
FROM ecom_products_tbl p
WHERE NOT EXISTS (
  SELECT 1
  FROM ecom_buy_products_tbl b
  WHERE b.product_id = p.product_id
)
ORDER BY p.category, p.product_id;
```

### I-12 · Multi-line orders

```sql
SELECT
  order_id,
  COUNT(*) AS line_count
FROM ecom_buy_products_tbl
GROUP BY order_id
HAVING COUNT(*) > 1
ORDER BY line_count DESC, order_id;
```

### I-13 · Order header rollup

```sql
SELECT
  order_id,
  MIN(customer_id) AS customer_id,
  MIN(order_date) AS order_date,
  COUNT(*) AS line_count,
  SUM(line_total) AS order_gmv
FROM ecom_buy_products_tbl
GROUP BY order_id
ORDER BY order_date DESC, order_id;
```

### I-14 · CASE status buckets

```sql
SELECT
  CASE
    WHEN order_status IN ('completed', 'shipped') THEN 'good'
    WHEN order_status IN ('cancelled', 'refunded') THEN 'bad'
    ELSE 'other'
  END AS bucket,
  COUNT(*) AS line_count
FROM ecom_buy_products_tbl
GROUP BY 1
ORDER BY line_count DESC;
```

### I-15 · Quantity bands

```sql
WITH bands AS (
  SELECT
    CASE
      WHEN quantity = 1 THEN '1'
      WHEN quantity BETWEEN 2 AND 3 THEN '2-3'
      ELSE '4+'
    END AS qty_band
  FROM ecom_buy_products_tbl
)
SELECT
  qty_band,
  COUNT(*) AS line_count
FROM bands
GROUP BY qty_band
ORDER BY
  CASE qty_band
    WHEN '1' THEN 1
    WHEN '2-3' THEN 2
    ELSE 3
  END;
```

### I-16 · City × payment heatmap counts

```sql
SELECT
  c.city,
  b.payment_method,
  COUNT(*) AS line_count
FROM ecom_buy_products_tbl b
JOIN ecom_customer_tbl c ON c.customer_id = b.customer_id
WHERE b.order_status = 'completed'
GROUP BY c.city, b.payment_method
ORDER BY c.city, line_count DESC;
```

### I-17 · Return rate by reason

```sql
SELECT
  reason,
  COUNT(*) AS return_count
FROM ecom_return_products_tbl
GROUP BY reason
ORDER BY return_count DESC;
```

### I-18 · Returns by product category

```sql
SELECT
  p.category,
  COUNT(*) AS return_count
FROM ecom_return_products_tbl r
JOIN ecom_products_tbl p ON p.product_id = r.product_id
GROUP BY p.category
ORDER BY return_count DESC;
```

### I-19 · Buyers who also returned

```sql
SELECT
  c.customer_id,
  c.full_name
FROM ecom_customer_tbl c
WHERE EXISTS (
  SELECT 1 FROM ecom_buy_products_tbl b WHERE b.customer_id = c.customer_id
)
AND EXISTS (
  SELECT 1 FROM ecom_return_products_tbl r WHERE r.customer_id = c.customer_id
)
ORDER BY c.customer_id;
```

### I-20 · Return qty vs buy qty

```sql
SELECT
  r.return_id,
  r.buy_id,
  b.quantity AS buy_qty,
  r.quantity AS return_qty
FROM ecom_return_products_tbl r
JOIN ecom_buy_products_tbl b ON b.buy_id = r.buy_id
WHERE r.quantity > b.quantity
ORDER BY r.return_id;
```

### I-21 · Warranty length distribution

```sql
SELECT
  warranty_months,
  COUNT(*) AS warranty_count
FROM ecom_product_warranty_tbl
GROUP BY warranty_months
ORDER BY warranty_months;
```

### I-22 · Active warranties as-of today

```sql
SELECT
  warranty_id,
  customer_id,
  product_id,
  start_date,
  end_date,
  warranty_months
FROM ecom_product_warranty_tbl
WHERE status = 'active'
  AND end_date >= DATE '2026-12-13'
ORDER BY end_date;
```

### I-23 · Warranty coverage after purchase

```sql
SELECT
  MIN(w.start_date - b.order_date) AS min_days,
  ROUND(AVG(w.start_date - b.order_date), 2) AS avg_days,
  MAX(w.start_date - b.order_date) AS max_days
FROM ecom_product_warranty_tbl w
JOIN ecom_buy_products_tbl b ON b.buy_id = w.buy_id;
```

### I-24 · Product complaints by type

```sql
SELECT
  complaint_type,
  status,
  COUNT(*) AS complaint_count
FROM ecom_product_complaints_tbl
GROUP BY complaint_type, status
ORDER BY complaint_count DESC;
```

### I-25 · Open escalations

```sql
SELECT
  pc.complaint_id,
  pc.complaint_date,
  pc.complaint_type,
  pc.status,
  c.email,
  p.product_name
FROM ecom_product_complaints_tbl pc
JOIN ecom_customer_tbl c ON c.customer_id = pc.customer_id
JOIN ecom_products_tbl p ON p.product_id = pc.product_id
WHERE pc.status IN ('open', 'escalated')
ORDER BY pc.complaint_date DESC;
```

### I-26 · Service complaints without purchase

```sql
SELECT
  COUNT(*) FILTER (WHERE buy_id IS NULL) AS untethered_count,
  ROUND(
    100.0 * COUNT(*) FILTER (WHERE buy_id IS NULL) / NULLIF(COUNT(*), 0),
    2
  ) AS untethered_pct
FROM ecom_service_complaints_tbl;
```

### I-27 · Service vs product complaint volume

```sql
SELECT source, COUNT(*) AS complaint_count
FROM (
  SELECT 'product'::text AS source FROM ecom_product_complaints_tbl
  UNION ALL
  SELECT 'service'::text AS source FROM ecom_service_complaints_tbl
) u
GROUP BY source
ORDER BY complaint_count DESC;
```

### I-28 · Offer type mix

```sql
SELECT
  discount_type,
  status,
  COUNT(*) AS offer_count
FROM ecom_products_offers_tbl
GROUP BY discount_type, status
ORDER BY offer_count DESC;
```

### I-29 · Effective discount amount

```sql
SELECT
  offer_id,
  product_id,
  discount_type,
  CASE
    WHEN discount_type = 'percent' THEN discount_pct
    ELSE discount_amount
  END AS discount_value,
  CASE
    WHEN discount_type = 'percent' THEN 'percent'
    ELSE 'amount'
  END AS value_unit
FROM ecom_products_offers_tbl
ORDER BY offer_id;
```

### I-30 · Products with active offers

```sql
SELECT DISTINCT
  p.product_id,
  p.product_name,
  p.category
FROM ecom_products_tbl p
WHERE EXISTS (
  SELECT 1
  FROM ecom_products_offers_tbl o
  WHERE o.product_id = p.product_id
    AND o.status = 'active'
)
ORDER BY p.category, p.product_id;
```

### I-31 · Overlapping offer windows

Includes both the starter aggregate and the stretch overlap self-join.

```sql
-- Starter: products with multiple active/scheduled offers
SELECT
  product_id,
  COUNT(*) AS active_like_offer_count
FROM ecom_products_offers_tbl
WHERE status IN ('active', 'scheduled')
GROUP BY product_id
HAVING COUNT(*) > 1
ORDER BY active_like_offer_count DESC, product_id;

-- Stretch: true date-range overlaps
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

### I-32 · COALESCE address display

```sql
SELECT
  customer_id,
  CASE
    WHEN address_line2 IS NULL OR BTRIM(address_line2) = '' THEN address_line1
    ELSE address_line1 || ', ' || address_line2
  END AS display_address
FROM ecom_customer_tbl
ORDER BY customer_id
LIMIT 20;
```

### I-33 · FILTER clause aggregates

```sql
SELECT
  COUNT(*) AS total_lines,
  COUNT(*) FILTER (WHERE order_status = 'completed') AS completed_lines,
  COUNT(*) FILTER (WHERE order_status = 'cancelled') AS cancelled_lines,
  COUNT(*) FILTER (WHERE order_status = 'refunded') AS refunded_lines
FROM ecom_buy_products_tbl;
```

### I-34 · Subquery in SELECT

```sql
SELECT
  category,
  COUNT(*) AS product_count,
  ROUND((SELECT AVG(price) FROM ecom_products_tbl), 2) AS global_avg_price
FROM ecom_products_tbl
GROUP BY category
ORDER BY product_count DESC;
```

### I-35 · Correlated subquery

```sql
SELECT
  p1.product_id,
  p1.product_name,
  p1.category,
  p1.price,
  ROUND((
    SELECT AVG(p2.price)
    FROM ecom_products_tbl p2
    WHERE p2.category = p1.category
  ), 2) AS category_avg_price
FROM ecom_products_tbl p1
WHERE p1.price > (
  SELECT AVG(p2.price)
  FROM ecom_products_tbl p2
  WHERE p2.category = p1.category
)
ORDER BY p1.category, p1.price DESC;
```

### I-36 · CTE basics — top categories

```sql
WITH completed AS (
  SELECT *
  FROM ecom_buy_products_tbl
  WHERE order_status = 'completed'
)
SELECT
  p.category,
  SUM(c.line_total) AS gmv
FROM completed c
JOIN ecom_products_tbl p ON p.product_id = c.product_id
GROUP BY p.category
ORDER BY gmv DESC
LIMIT 10;
```

### I-37 · ROW_NUMBER first purchase

```sql
WITH ranked AS (
  SELECT
    customer_id,
    buy_id,
    order_id,
    order_date,
    line_total,
    ROW_NUMBER() OVER (
      PARTITION BY customer_id
      ORDER BY order_date, buy_id
    ) AS rn
  FROM ecom_buy_products_tbl
)
SELECT
  customer_id,
  buy_id,
  order_id,
  order_date,
  line_total
FROM ranked
WHERE rn = 1
ORDER BY customer_id;
```

### I-38 · RANK within category

```sql
WITH ranked AS (
  SELECT
    category,
    product_id,
    product_name,
    price,
    RANK() OVER (
      PARTITION BY category
      ORDER BY price DESC
    ) AS price_rank
  FROM ecom_products_tbl
)
SELECT *
FROM ranked
WHERE price_rank <= 5
ORDER BY category, price_rank, product_id;
```

### I-39 · Running total spend

```sql
WITH pick AS (
  SELECT customer_id
  FROM ecom_buy_products_tbl
  GROUP BY customer_id
  ORDER BY COUNT(*) DESC
  LIMIT 1
)
SELECT
  b.order_date,
  b.buy_id,
  b.line_total,
  SUM(b.line_total) OVER (
    ORDER BY b.order_date, b.buy_id
  ) AS running_gmv
FROM ecom_buy_products_tbl b
JOIN pick p ON p.customer_id = b.customer_id
ORDER BY b.order_date, b.buy_id;
```

### I-40 · LAG repeat gap

```sql
WITH order_days AS (
  SELECT DISTINCT
    customer_id,
    order_date
  FROM ecom_buy_products_tbl
),
gaps AS (
  SELECT
    customer_id,
    order_date,
    order_date - LAG(order_date) OVER (
      PARTITION BY customer_id
      ORDER BY order_date
    ) AS gap_days
  FROM order_days
)
SELECT
  ROUND(AVG(gap_days), 2) AS avg_gap_days
FROM gaps
WHERE gap_days IS NOT NULL;
```

### I-41 · NTILE spend quartiles

```sql
WITH cust_gmv AS (
  SELECT
    customer_id,
    SUM(line_total) AS gmv
  FROM ecom_buy_products_tbl
  WHERE order_status = 'completed'
  GROUP BY customer_id
),
scored AS (
  SELECT
    customer_id,
    gmv,
    NTILE(4) OVER (ORDER BY gmv) AS spend_quartile
  FROM cust_gmv
)
SELECT
  spend_quartile,
  COUNT(*) AS customer_count,
  MIN(gmv) AS min_gmv,
  MAX(gmv) AS max_gmv
FROM scored
GROUP BY spend_quartile
ORDER BY spend_quartile;
```

### I-42 · DISTINCT ON latest buy

```sql
SELECT DISTINCT ON (customer_id)
  customer_id,
  buy_id,
  order_date,
  line_total,
  order_status
FROM ecom_buy_products_tbl
ORDER BY customer_id, order_date DESC, buy_id DESC;
```

### I-43 · IN-list categories stock

```sql
-- Single total
SELECT SUM(stock_qty) AS total_stock
FROM ecom_products_tbl
WHERE category IN ('mobile', 'laptop', 'TV');

-- Optional breakdown
SELECT
  category,
  SUM(stock_qty) AS stock_sum
FROM ecom_products_tbl
WHERE category IN ('mobile', 'laptop', 'TV')
GROUP BY category
ORDER BY category;
```

### I-44 · BETWEEN date sales

```sql
SELECT
  SUM(line_total) AS gmv
FROM ecom_buy_products_tbl
WHERE order_status = 'completed'
  AND order_date BETWEEN DATE '2023-01-01' AND DATE '2023-12-31';
```

### I-45 · ILIKE product search

```sql
SELECT
  product_id,
  product_name,
  category,
  brand
FROM ecom_products_tbl
WHERE product_name ILIKE '%SKU 1%'
ORDER BY product_id
LIMIT 50;
```

### I-46 · Self-join same order

```sql
SELECT
  a.order_id,
  a.buy_id AS buy_id_a,
  b.buy_id AS buy_id_b
FROM ecom_buy_products_tbl a
JOIN ecom_buy_products_tbl b
  ON a.order_id = b.order_id
 AND a.buy_id < b.buy_id
ORDER BY a.order_id, a.buy_id, b.buy_id
LIMIT 100;
```

### I-47 · Triple join return story

```sql
SELECT
  r.return_id,
  r.return_date,
  r.reason,
  c.full_name,
  p.category,
  b.unit_price,
  r.quantity
FROM ecom_return_products_tbl r
JOIN ecom_customer_tbl c ON c.customer_id = r.customer_id
JOIN ecom_products_tbl p ON p.product_id = r.product_id
JOIN ecom_buy_products_tbl b ON b.buy_id = r.buy_id
ORDER BY r.return_date DESC
LIMIT 50;
```

### I-48 · Conditional aggregation pivot

```sql
SELECT
  state,
  SUM(CASE WHEN status = 'active' THEN 1 ELSE 0 END) AS active_customers,
  SUM(CASE WHEN status = 'inactive' THEN 1 ELSE 0 END) AS inactive_customers,
  SUM(CASE WHEN status = 'churned' THEN 1 ELSE 0 END) AS churned_customers,
  SUM(CASE WHEN status = 'suspended' THEN 1 ELSE 0 END) AS suspended_customers
FROM ecom_customer_tbl
GROUP BY state
ORDER BY state;
```

### I-49 · Data quality orphan check

```sql
SELECT
  COUNT(*) AS orphan_count
FROM ecom_buy_products_tbl b
WHERE NOT EXISTS (
  SELECT 1
  FROM ecom_customer_tbl c
  WHERE c.customer_id = b.customer_id
);
```

### I-50 · Executive one-pager CTE

```sql
WITH
cust AS (SELECT COUNT(*) AS customers FROM ecom_customer_tbl),
prod AS (SELECT COUNT(*) AS products FROM ecom_products_tbl),
buys AS (SELECT COUNT(*) AS buy_lines FROM ecom_buy_products_tbl),
rets AS (SELECT COUNT(*) AS returns FROM ecom_return_products_tbl),
open_pc AS (
  SELECT COUNT(*) AS open_product_complaints
  FROM ecom_product_complaints_tbl
  WHERE status IN ('open', 'in_progress', 'escalated')
),
gmv AS (
  SELECT COALESCE(SUM(line_total), 0) AS completed_gmv
  FROM ecom_buy_products_tbl
  WHERE order_status = 'completed'
)
SELECT
  cust.customers,
  prod.products,
  buys.buy_lines,
  rets.returns,
  open_pc.open_product_complaints,
  gmv.completed_gmv
FROM cust, prod, buys, rets, open_pc, gmv;
```


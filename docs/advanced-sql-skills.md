# Advanced SQL Skills

A practical reference for ten advanced SQL topics you will use in analytics, application backends, and warehouse work. Prefer portable standard SQL; Postgres or warehouse variants are noted where they matter.

---

## 1. Window functions

### Definition

Window functions compute a value for each row using a related set of rows (the *window*) without collapsing those rows the way `GROUP BY` does. They power rankings, running totals, moving averages, and “previous/next row” comparisons while keeping detail grain intact.

### Syntax

```sql
<window_function>([expr])
  OVER (
    [PARTITION BY col, ...]
    [ORDER BY col [ASC|DESC], ...]
    [ROWS | RANGE | GROUPS BETWEEN <frame_start> AND <frame_end>]
  )
```

Common functions: `ROW_NUMBER()`, `RANK()`, `DENSE_RANK()`, `LAG()`, `LEAD()`, `SUM()`, `AVG()`, `FIRST_VALUE()`, `NTILE(n)`.

### Example

```sql
-- Monthly revenue by store with prior month and 3-month rolling average
SELECT
  store_id,
  month_start,
  revenue,
  LAG(revenue) OVER (
    PARTITION BY store_id ORDER BY month_start
  ) AS prior_month_revenue,
  AVG(revenue) OVER (
    PARTITION BY store_id
    ORDER BY month_start
    ROWS BETWEEN 2 PRECEDING AND CURRENT ROW
  ) AS rolling_3mo_avg,
  RANK() OVER (
    PARTITION BY month_start ORDER BY revenue DESC
  ) AS revenue_rank_that_month
FROM store_monthly_revenue;
```

Expected result notes: one row per store-month; `prior_month_revenue` is NULL for the first month of each store; `rolling_3mo_avg` uses up to three months ending at the current row; ranks restart each month.

---

## 2. CTEs & recursion

### Definition

A Common Table Expression (`WITH`) names a temporary result you can reference in the rest of the statement. Recursive CTEs repeatedly union a *seed* (anchor) with a *recursive* member that reads the CTE itself—ideal for hierarchies, graphs, and sequence generation (within recursion / cycle limits).

### Syntax

```sql
WITH [RECURSIVE] cte_name [(col1, col2, ...)] AS (
  -- anchor
  SELECT ...
  UNION ALL   -- or UNION to dedupe
  -- recursive member: SELECT ... FROM cte_name ...
  SELECT ...
  FROM cte_name
  WHERE <termination_condition>
)
SELECT ... FROM cte_name;
```

Postgres: `CYCLE` / `SEARCH` clauses (SQL:2011+) help detect cycles and control traversal order. Many warehouses support recursive CTEs with engine-specific depth caps.

### Example

```sql
-- Org chart: employee → manager chain up to the CEO
WITH RECURSIVE reports AS (
  SELECT
    employee_id,
    full_name,
    manager_id,
    0 AS depth,
    CAST(full_name AS VARCHAR(500)) AS path
  FROM employees
  WHERE employee_id = 42          -- starting person

  UNION ALL

  SELECT
    e.employee_id,
    e.full_name,
    e.manager_id,
    r.depth + 1,
    CAST(r.path || ' > ' || e.full_name AS VARCHAR(500))
  FROM employees e
  INNER JOIN reports r ON e.employee_id = r.manager_id
  WHERE r.depth < 20              -- safety bound
)
SELECT employee_id, full_name, depth, path
FROM reports
ORDER BY depth;
```

Expected result notes: depth 0 is employee 42; subsequent rows walk managers toward the root; `path` shows the chain; recursion stops at the CEO (`manager_id` NULL) or the depth bound.

---

## 3. Complex joins & set logic

### Definition

Beyond simple equi-joins: outer joins preserve unmatched rows; self-joins compare a table to itself; anti-joins find rows with no match; semi-joins find rows with at least one match. Set operators (`UNION`, `INTERSECT`, `EXCEPT` / `MINUS`) combine result sets of compatible shapes.

### Syntax

```sql
-- Join forms
FROM a INNER JOIN b ON a.key = b.key
FROM a LEFT  JOIN b ON a.key = b.key
FROM a FULL  JOIN b ON a.key = b.key   -- not on all engines (e.g. MySQL)

-- Anti-join (no match in b)
FROM a LEFT JOIN b ON a.key = b.key WHERE b.key IS NULL
-- or: WHERE NOT EXISTS (SELECT 1 FROM b WHERE b.key = a.key)

-- Semi-join
WHERE EXISTS (SELECT 1 FROM b WHERE b.key = a.key)

-- Set ops (same column count/types; UNION removes dupes, UNION ALL keeps them)
SELECT ... FROM q1
UNION [ALL] | INTERSECT [ALL] | EXCEPT [ALL]
SELECT ... FROM q2;
```

Oracle often uses `MINUS` instead of `EXCEPT`. Prefer `EXISTS` / `NOT EXISTS` over `IN` / `NOT IN` when NULLs may appear in the subquery.

### Example

```sql
-- Customers who ordered in 2024 but never in 2025,
-- plus customers who appear in both loyalty and premium lists
WITH ordered_2024 AS (
  SELECT DISTINCT customer_id FROM orders WHERE order_year = 2024
),
ordered_2025 AS (
  SELECT DISTINCT customer_id FROM orders WHERE order_year = 2025
),
churn_risk AS (
  SELECT customer_id FROM ordered_2024
  EXCEPT
  SELECT customer_id FROM ordered_2025
),
elite AS (
  SELECT customer_id FROM loyalty_members
  INTERSECT
  SELECT customer_id FROM premium_tier
)
SELECT
  c.customer_id,
  c.email,
  CASE WHEN e.customer_id IS NOT NULL THEN 'elite' ELSE 'standard' END AS segment
FROM churn_risk c
LEFT JOIN elite e ON e.customer_id = c.customer_id;
```

Expected result notes: only 2024-only customers; `segment` is `elite` when the customer is in both loyalty and premium; otherwise `standard`.

---

## 4. Aggregations that scale

### Definition

Aggregation collapses many rows into summaries. At scale you combine grouping sets, filtered aggregates, approximate distincts, and staged rollups so you scan once (or less) instead of running many separate queries. Warehouses add approximate functions and materialized aggregates for large fact tables.

### Syntax

```sql
SELECT
  dim1,
  dim2,
  COUNT(*) AS n,
  COUNT(DISTINCT user_id) AS users,          -- exact; can be expensive
  SUM(amount) FILTER (WHERE status = 'paid') AS paid_amount,  -- SQL:2003; Postgres
  -- GROUPING SETS / CUBE / ROLLUP
  GROUPING(dim1) AS is_dim1_total
FROM fact
GROUP BY GROUPING SETS (
  (dim1, dim2),
  (dim1),
  ()
);
-- Approx distinct (warehouse / Postgres variants):
-- BigQuery: APPROX_COUNT_DISTINCT(user_id)
-- Postgres: COUNT(DISTINCT ...) or approx_count_distinct (extensions / PG15+ planning)
```

`FILTER (WHERE ...)` is portable on Postgres and many warehouses; elsewhere use `SUM(CASE WHEN ... THEN amount END)`.

### Example

```sql
-- One pass: daily and monthly paid GMV plus order counts
SELECT
  DATE_TRUNC('month', order_ts) AS month_bucket,
  DATE_TRUNC('day',   order_ts) AS day_bucket,
  COUNT(*) FILTER (WHERE status = 'paid') AS paid_orders,
  SUM(amount) FILTER (WHERE status = 'paid') AS paid_gmv,
  COUNT(DISTINCT customer_id) FILTER (WHERE status = 'paid') AS paid_customers,
  GROUPING(DATE_TRUNC('day', order_ts)) AS is_month_only_total
FROM orders
WHERE order_ts >= TIMESTAMP '2025-01-01'
  AND order_ts <  TIMESTAMP '2026-01-01'
GROUP BY GROUPING SETS (
  (DATE_TRUNC('month', order_ts), DATE_TRUNC('day', order_ts)),
  (DATE_TRUNC('month', order_ts))
)
ORDER BY month_bucket, is_month_only_total, day_bucket;
```

Expected result notes: detail rows have a real `day_bucket` and `is_month_only_total = 0`; month rollup rows have NULL `day_bucket` and `is_month_only_total = 1`. On BigQuery, swap `DATE_TRUNC` for `DATE_TRUNC(order_ts, MONTH)` / `DAY` and consider `APPROX_COUNT_DISTINCT` for huge tables.

---

## 5. Query performance

### Definition

Performance work means reducing scanned bytes, avoiding bad join/filter plans, and matching physical layout (indexes, partitions, clustering) to access patterns. Measure with `EXPLAIN` / `EXPLAIN ANALYZE` (or warehouse query profiles), then fix selectivity, predicates, and join order—not premature micro-optimizations.

### Syntax

```sql
-- Postgres
EXPLAIN (ANALYZE, BUFFERS, FORMAT TEXT)
SELECT ...;

-- Typical levers (conceptual)
-- 1) Sargable predicates: col = :v  /  col >= :start AND col < :end
--    Avoid: WHERE YEAR(col) = 2025  (often disables index/partition prune)
-- 2) Covering indexes: CREATE INDEX ON t (filter_cols) INCLUDE (select_cols);  -- PG
-- 3) Partition prune: filter on partition key
-- 4) Statistics: ANALYZE t;  (or warehouse equivalent)
```

Warehouses: prefer partition/cluster keys in `WHERE`; avoid `SELECT *`; push filters before heavy joins; materialize hot aggregations.

### Example

```sql
-- Before: non-sargable date filter + late filter on huge fact
-- WHERE EXTRACT(YEAR FROM order_ts) = 2025 AND status = 'paid'

-- After: range on partition/index key + selective filters first
EXPLAIN (ANALYZE, BUFFERS)
SELECT
  o.order_id,
  o.customer_id,
  o.amount
FROM orders o
INNER JOIN customers c
  ON c.customer_id = o.customer_id
 AND c.region = 'APAC'
WHERE o.order_ts >= TIMESTAMP '2025-01-01'
  AND o.order_ts <  TIMESTAMP '2026-01-01'
  AND o.status = 'paid'
  AND o.amount >= 100;
```

Expected result notes: plan should show index or partition pruning on `order_ts` (and ideally `status` if indexed/clustered); join starts from the smaller filtered customer set when stats support it. Re-run `EXPLAIN ANALYZE` after index or stats changes and compare actual rows vs estimates.

---

## 6. Data modeling for queries

### Definition

Physical and logical design that makes the queries you actually run cheap and correct: star/snowflake schemas for analytics, normalized OLTP for write integrity, grain clarity, surrogate vs natural keys, and denormalization where read patterns dominate. Modeling for queries means designing tables around access paths, not only around entities.

### Syntax

```sql
-- Star-schema sketch (analytics)
CREATE TABLE dim_customer (
  customer_sk   BIGINT PRIMARY KEY,
  customer_nk   VARCHAR(64) NOT NULL,  -- business key
  region        VARCHAR(32),
  valid_from    TIMESTAMP NOT NULL,
  valid_to      TIMESTAMP,             -- SCD Type 2 window
  is_current    BOOLEAN NOT NULL
);

CREATE TABLE fact_orders (
  order_id      BIGINT,
  order_date_sk INT NOT NULL,          -- FK → dim_date
  customer_sk   BIGINT NOT NULL,       -- FK → dim_customer
  product_sk    BIGINT NOT NULL,
  amount        NUMERIC(18, 2) NOT NULL,
  PRIMARY KEY (order_id)
);

-- Helpful constraints / indexes for query shape
CREATE INDEX fact_orders_date_cust
  ON fact_orders (order_date_sk, customer_sk);
```

### Example

```sql
-- Query-friendly grain: one row per order line in the fact,
-- attributes live in dims (avoid repeating region on every fact row)
SELECT
  d.calendar_month,
  c.region,
  SUM(f.amount) AS gmv
FROM fact_orders f
JOIN dim_date d
  ON d.date_sk = f.order_date_sk
JOIN dim_customer c
  ON c.customer_sk = f.customer_sk
 AND c.is_current = TRUE
WHERE d.calendar_year = 2025
GROUP BY d.calendar_month, c.region
ORDER BY d.calendar_month, c.region;
```

Expected result notes: month × region GMV for 2025 using current customer attributes; SCD2 dims keep history via `customer_sk` / validity windows when you need “as-of” reporting instead of `is_current`.

---

## 7. Transactions & concurrency

### Definition

A transaction groups statements into an atomic unit (commit or rollback). Isolation levels control what concurrent transactions see (dirty reads, non-repeatable reads, phantoms). Engines implement locking and/or MVCC; understanding anomalies and retry patterns prevents lost updates and write skew.

### Syntax

```sql
BEGIN;                    -- START TRANSACTION
  -- DML here
  SAVEPOINT sp1;          -- optional nested rollback point
  -- more DML
  ROLLBACK TO SAVEPOINT sp1;
COMMIT;                   -- or ROLLBACK;

SET TRANSACTION ISOLATION LEVEL
  READ UNCOMMITTED      -- rarely useful; often upgraded by engine
  | READ COMMITTED      -- common default (Postgres, many OLTP)
  | REPEATABLE READ
  | SERIALIZABLE;

-- Postgres advisory / row locks
SELECT * FROM accounts WHERE id = 1 FOR UPDATE;           -- exclusive row lock
SELECT * FROM accounts WHERE id = 1 FOR UPDATE SKIP LOCKED; -- queue workers
```

Warehouse note: many cloud warehouses treat each statement as auto-commit and offer limited multi-statement transactional DML compared to OLTP databases.

### Example

```sql
-- Transfer funds safely under READ COMMITTED + row locks
BEGIN;
SET TRANSACTION ISOLATION LEVEL READ COMMITTED;

SELECT balance INTO STRICT v_from
FROM accounts
WHERE account_id = 1001
FOR UPDATE;

SELECT balance INTO STRICT v_to
FROM accounts
WHERE account_id = 2002
FOR UPDATE;

UPDATE accounts
SET balance = balance - 50.00,
    updated_at = CURRENT_TIMESTAMP
WHERE account_id = 1001
  AND balance >= 50.00;

-- If no row updated, rollback (insufficient funds)
UPDATE accounts
SET balance = balance + 50.00,
    updated_at = CURRENT_TIMESTAMP
WHERE account_id = 2002;

INSERT INTO ledger (from_id, to_id, amount, created_at)
VALUES (1001, 2002, 50.00, CURRENT_TIMESTAMP);

COMMIT;
```

Expected result notes: both account rows are locked for the duration of the transaction so a concurrent transfer cannot interleave mid-update; on conflict under `SERIALIZABLE`, retry the whole transaction. In application SQL (without PL/pgSQL `INTO`), check `ROW_COUNT` after the debit `UPDATE` before committing.

---

## 8. Advanced DML

### Definition

Beyond single-table `INSERT`/`UPDATE`/`DELETE`: upserts (`MERGE` / `ON CONFLICT`), multi-table patterns, `RETURNING` for post-write values, bulk staging loads, and idempotent write designs. Advanced DML keeps pipelines restartable and APIs free of read-after-write races.

### Syntax

```sql
-- Upsert (Postgres)
INSERT INTO target AS t (id, payload, version)
VALUES (1, '{"x":1}', 1)
ON CONFLICT (id) DO UPDATE
SET payload = EXCLUDED.payload,
    version = t.version + 1
WHERE t.version < EXCLUDED.version;   -- conditional update

-- MERGE (SQL standard; Postgres 15+, BigQuery, Snowflake, SQL Server, Oracle)
MERGE INTO target t
USING source s
ON t.id = s.id
WHEN MATCHED AND s.deleted THEN DELETE
WHEN MATCHED THEN UPDATE SET payload = s.payload
WHEN NOT MATCHED THEN INSERT (id, payload) VALUES (s.id, s.payload);

-- RETURNING (Postgres, some others)
UPDATE orders
SET status = 'shipped'
WHERE order_id = 9
RETURNING order_id, status, shipped_at;
```

### Example

```sql
-- Idempotent nightly load from staging: insert new, update changed, soft-delete missing
MERGE INTO dim_product AS d
USING (
  SELECT product_nk, name, category, is_active
  FROM staging_product
) AS s
ON d.product_nk = s.product_nk
WHEN MATCHED AND (
     d.name IS DISTINCT FROM s.name
  OR d.category IS DISTINCT FROM s.category
  OR d.is_active IS DISTINCT FROM s.is_active
) THEN UPDATE SET
  name = s.name,
  category = s.category,
  is_active = s.is_active,
  updated_at = CURRENT_TIMESTAMP
WHEN NOT MATCHED THEN INSERT (product_nk, name, category, is_active, updated_at)
VALUES (s.product_nk, s.name, s.category, s.is_active, CURRENT_TIMESTAMP);

-- Soft-delete products absent from this feed (separate pass)
UPDATE dim_product d
SET is_active = FALSE,
    updated_at = CURRENT_TIMESTAMP
WHERE d.is_active = TRUE
  AND NOT EXISTS (
    SELECT 1 FROM staging_product s WHERE s.product_nk = d.product_nk
  );
```

Expected result notes: rerunning the same staging file should change zero (or few) rows after the first apply; missing keys become inactive rather than hard-deleted; use `IS DISTINCT FROM` so NULL-safe comparisons work.

---

## 9. Temporal & analytic patterns

### Definition

Patterns that treat time as a first-class dimension: as-of / point-in-time joins, slowly changing dimensions, sessionization, cohort retention, period-over-period, and gaps-and-islands. Analytic SQL answers “what was true then?” and “how did this evolve?”—not only “what is true now?”

### Syntax

```sql
-- As-of join (SCD2 attribute as of event time)
FROM events e
JOIN dim_customer c
  ON c.customer_nk = e.customer_nk
 AND e.event_ts >= c.valid_from
 AND (c.valid_to IS NULL OR e.event_ts < c.valid_to);

-- Gaps & islands sketch: island id via row_number differences
-- Sessionization: new session when gap > interval
LAG(event_ts) OVER (PARTITION BY user_id ORDER BY event_ts)
```

### Example

```sql
-- Sessionize clicks (30-minute inactivity timeout), then count sessions per day
WITH ordered AS (
  SELECT
    user_id,
    event_ts,
    LAG(event_ts) OVER (
      PARTITION BY user_id ORDER BY event_ts
    ) AS prev_ts
  FROM clicks
),
flagged AS (
  SELECT
    user_id,
    event_ts,
    CASE
      WHEN prev_ts IS NULL THEN 1
      WHEN event_ts - prev_ts > INTERVAL '30 minutes' THEN 1
      ELSE 0
    END AS is_new_session
  FROM ordered
),
sessionized AS (
  SELECT
    user_id,
    event_ts,
    SUM(is_new_session) OVER (
      PARTITION BY user_id
      ORDER BY event_ts
      ROWS UNBOUNDED PRECEDING
    ) AS session_nbr
  FROM flagged
)
SELECT
  CAST(event_ts AS DATE) AS click_date,
  COUNT(DISTINCT (user_id, session_nbr)) AS sessions
FROM sessionized
GROUP BY CAST(event_ts AS DATE)
ORDER BY click_date;
```

Expected result notes: a new `session_nbr` starts after a 30+ minute gap (or at the user’s first event); daily `sessions` counts distinct user-session pairs. For as-of customer attributes, join SCD2 dims with the validity predicate above instead of `is_current`.

---

## 10. Engine-specific depth

### Definition

Portable SQL gets you far; production systems lean on engine strengths—Postgres JSON/arrays and GIN indexes for semi-structured OLTP, or warehouse partitioning/clustering for petabyte scans. Use these features deliberately where standards stop.

### Syntax

```sql
-- Postgres: JSONB + array + GIN
CREATE TABLE events (
  id         BIGSERIAL PRIMARY KEY,
  payload    JSONB NOT NULL,
  tags       TEXT[] NOT NULL DEFAULT '{}'
);

CREATE INDEX events_payload_gin ON events USING GIN (payload);
CREATE INDEX events_tags_gin    ON events USING GIN (tags);

-- Containment / path queries
SELECT * FROM events
WHERE payload @> '{"type":"purchase"}'::jsonb
  AND tags @> ARRAY['mobile', 'checkout'];

-- BigQuery / Snowflake (warehouse) layout — conceptual DDL
-- BigQuery:
--   CREATE TABLE ... PARTITION BY DATE(event_ts) CLUSTER BY user_id, event_type AS ...
-- Snowflake:
--   CREATE TABLE ... CLUSTER BY (DATE(event_ts), user_id) ...
--   ALTER TABLE ... RESUME RECLUSTER;  -- as needed
```

### Example

```sql
-- Postgres: extract purchase totals from JSONB with index-friendly filter
SELECT
  id,
  payload->>'currency' AS currency,
  (payload->'totals'->>'amount')::NUMERIC AS amount
FROM events
WHERE payload @> '{"type":"purchase","channel":"mobile"}'::jsonb
  AND payload->'totals'->>'amount' IS NOT NULL
ORDER BY amount DESC
LIMIT 50;

-- Warehouse note (BigQuery-style): prune partitions + prune clusters
SELECT
  user_id,
  COUNT(*) AS purchases,
  SUM(amount) AS gmv
FROM `proj.analytics.events`
WHERE event_date BETWEEN '2025-11-01' AND '2025-11-30'  -- partition key
  AND event_type = 'purchase'                            -- cluster-friendly filter
GROUP BY user_id
ORDER BY gmv DESC
LIMIT 100;
```

Expected result notes (Postgres): GIN on `payload` accelerates `@>` containment; expression lookups like `(payload->'totals'->>'amount')` may still need an expression index if filtered often. Expected result notes (warehouse): restricting `event_date` (partition) and `event_type` (cluster) cuts scanned bytes vs a full table scan; confirm in the job’s bytes-processed / partition stats.

---

*Prefer measuring with real plans and data volumes; syntax above is illustrative and may need small dialect tweaks for your engine.*

# Advanced challenges — 50 PySpark solutions

Reference challenges: [02-advanced-50.md](02-advanced-50.md)  
SQL solutions: [04-advanced-50-solutions.md](04-advanced-50-solutions.md)

DataFrame API solutions. As-of date: `AS_OF = "2026-12-13"`.

## Shared setup

Use the same JDBC bootstrap as in [05-intermediate-50-pyspark-solutions.md](05-intermediate-50-pyspark-solutions.md)
(`customers`, `products`, `buys`, `returns`, `warranty`, `prod_complaints`, `svc_complaints`, `offers`, and `AS_OF = "2026-12-13"`).

---

### A-01 · RFM segmentation

R is inverted (lower recency_days => higher score). Frequency = distinct order_id.

```python
completed = buys.filter(F.col("order_status") == "completed")
base = (
    completed.groupBy("customer_id")
    .agg(
        F.datediff(F.lit(AS_OF).cast("date"), F.max("order_date")).alias("recency_days"),
        F.countDistinct("order_id").alias("frequency"),
        F.sum("line_total").alias("monetary"),
    )
)
(
    base
    .withColumn("r", F.ntile(5).over(Window.orderBy(F.col("recency_days").asc())))
    .withColumn("f", F.ntile(5).over(Window.orderBy(F.col("frequency").desc())))
    .withColumn("m", F.ntile(5).over(Window.orderBy(F.col("monetary").desc())))
    .select(
        "customer_id", "r", "f", "m",
        F.concat(F.col("r").cast("string"), F.col("f").cast("string"), F.col("m").cast("string")).alias("rfm_code"),
    )
    .orderBy(F.col("rfm_code").desc(), F.col("customer_id"))
).show()
```

### A-02 · Customer cohort retention

```python
completed = buys.filter(F.col("order_status") == "completed")
first_orders = (
    completed.groupBy("customer_id")
    .agg(F.date_trunc("month", F.min("order_date")).cast("date").alias("cohort_month"))
)
activity = (
    completed.select(
        "customer_id",
        F.date_trunc("month", F.col("order_date")).cast("date").alias("activity_month"),
    ).distinct()
)
cohort_sizes = first_orders.groupBy("cohort_month").agg(F.count(F.lit(1)).alias("cohort_size"))
retained = (
    first_orders.alias("f")
    .join(activity.alias("a"), "customer_id")
    .withColumn(
        "month_offset",
        F.months_between(F.col("a.activity_month"), F.col("f.cohort_month")).cast("int"),
    )
    .filter(F.col("month_offset").between(0, 11))
    .groupBy("f.cohort_month", "month_offset")
    .agg(F.countDistinct("f.customer_id").alias("retained_customers"))
)
(
    retained.alias("r")
    .join(cohort_sizes.alias("cs"), "cohort_month")
    .select(
        "cohort_month", "month_offset", "cohort_size", "retained_customers",
        F.round(100.0 * F.col("retained_customers") / F.col("cohort_size"), 2).alias("retention_pct"),
    )
    .orderBy("cohort_month", "month_offset")
).show()
```

### A-03 · Month-over-month GMV

```python
monthly = (
    buys.filter(F.col("order_status") == "completed")
    .groupBy(F.date_trunc("month", F.col("order_date")).cast("date").alias("month_start"))
    .agg(F.sum("line_total").alias("gmv"))
)
w = Window.orderBy("month_start")
(
    monthly
    .withColumn("prev_gmv", F.lag("gmv").over(w))
    .withColumn("mom_delta", F.col("gmv") - F.col("prev_gmv"))
    .withColumn(
        "mom_pct",
        F.round(100.0 * (F.col("gmv") - F.col("prev_gmv")) / F.when(F.col("prev_gmv") == 0, F.lit(None)).otherwise(F.col("prev_gmv")), 2),
    )
    .orderBy("month_start")
).show()
```

### A-04 · Year-over-year category GMV

```python
monthly = (
    buys.alias("b")
    .join(products.alias("p"), "product_id")
    .filter(F.col("b.order_status") == "completed")
    .groupBy(
        F.col("p.category"),
        F.date_trunc("month", F.col("b.order_date")).cast("date").alias("year_month"),
    )
    .agg(F.sum("b.line_total").alias("gmv"))
)
w = Window.partitionBy("category").orderBy("year_month")
(
    monthly
    .withColumn("gmv_ly", F.lag("gmv", 12).over(w))
    .withColumn(
        "yoy_pct",
        F.round(100.0 * (F.col("gmv") - F.col("gmv_ly")) / F.when(F.col("gmv_ly") == 0, F.lit(None)).otherwise(F.col("gmv_ly")), 2),
    )
    .orderBy("category", "year_month")
).show()
```

### A-05 · Moving 7-order average

```python
pick_id = buys.groupBy("customer_id").count().orderBy(F.col("count").desc()).limit(1).collect()[0][0]
w = Window.orderBy("order_date", "buy_id").rowsBetween(-6, 0)
(
    buys.filter(F.col("customer_id") == pick_id)
    .select(
        "buy_id", "order_date", "line_total",
        F.round(F.avg("line_total").over(w), 2).alias("moving_avg_7"),
    )
    .orderBy("order_date", "buy_id")
).show()
```

### A-06 · Sessionize purchases (gaps & islands)

```python
order_days = buys.select("customer_id", "order_date").distinct()
w = Window.partitionBy("customer_id").orderBy("order_date")
flagged = (
    order_days
    .withColumn("prev_date", F.lag("order_date").over(w))
    .withColumn(
        "is_new_bout",
        F.when(F.col("prev_date").isNull(), 1)
         .when(F.datediff(F.col("order_date"), F.col("prev_date")) > 7, 1)
         .otherwise(0),
    )
)
bouted = flagged.withColumn(
    "bout_id",
    F.sum("is_new_bout").over(w.rowsBetween(Window.unboundedPreceding, Window.currentRow)),
)
(
    bouted.groupBy("customer_id")
    .agg(
        F.countDistinct("bout_id").alias("bout_count"),
        F.min("order_date").alias("first_order_date"),
        F.max("order_date").alias("last_order_date"),
    )
    .orderBy(F.col("bout_count").desc(), F.col("customer_id"))
).show()
```

### A-07 · First and second purchase attributes

```python
completed = (
    buys.filter(F.col("order_status") == "completed")
    .join(products.select("product_id", "category"), "product_id")
)
# one representative category per customer/order_date
w_od = Window.partitionBy("customer_id", "order_date").orderBy("buy_id")
order_level = (
    completed.withColumn("rn0", F.row_number().over(w_od))
    .filter(F.col("rn0") == 1)
    .select("customer_id", "order_date", "category")
)
w = Window.partitionBy("customer_id").orderBy("order_date")
ranked = order_level.withColumn("rn", F.row_number().over(w))
first = ranked.filter(F.col("rn") == 1).alias("f")
second = ranked.filter(F.col("rn") == 2).alias("s")
(
    first.join(second, F.col("f.customer_id") == F.col("s.customer_id"))
    .select(
        F.col("f.customer_id"),
        F.col("f.order_date").alias("first_order_date"),
        F.col("s.order_date").alias("second_order_date"),
        F.datediff(F.col("s.order_date"), F.col("f.order_date")).alias("days_between"),
        F.col("f.category").alias("first_category"),
        F.col("s.category").alias("second_category"),
    )
    .orderBy("customer_id")
).show()
```

### A-08 · Product affinity pairs

```python
multi = buys.groupBy("order_id").agg(F.countDistinct("product_id").alias("n")).filter(F.col("n") >= 2).select("order_id")
order_products = buys.join(multi, "order_id").select("order_id", "product_id").distinct()
a = order_products.alias("a")
b = order_products.alias("b")
(
    a.join(b, (F.col("a.order_id") == F.col("b.order_id")) & (F.col("a.product_id") < F.col("b.product_id")))
    .groupBy(F.col("a.product_id").alias("product_a"), F.col("b.product_id").alias("product_b"))
    .agg(F.count(F.lit(1)).alias("support_count"))
    .orderBy(F.col("support_count").desc(), F.col("product_a"), F.col("product_b"))
    .limit(30)
).show()
```

### A-09 · Market basket lift (lite)

Transaction grain = distinct order_id.

```python
multi = buys.groupBy("order_id").agg(F.countDistinct("product_id").alias("n")).filter(F.col("n") >= 2).select("order_id")
order_products = buys.join(multi, "order_id").select("order_id", "product_id").distinct()
n_orders = order_products.select("order_id").distinct().count()
item_freq = order_products.groupBy("product_id").agg(F.countDistinct("order_id").alias("cnt"))
a = order_products.alias("a"); b = order_products.alias("b")
pairs = (
    a.join(b, (F.col("a.order_id") == F.col("b.order_id")) & (F.col("a.product_id") < F.col("b.product_id")))
    .groupBy(F.col("a.product_id").alias("product_a"), F.col("b.product_id").alias("product_b"))
    .agg(F.count(F.lit(1)).alias("support_count"))
)
top_pairs = pairs.orderBy(F.col("support_count").desc()).limit(10)
(
    top_pairs.alias("tp")
    .join(item_freq.alias("fa"), F.col("tp.product_a") == F.col("fa.product_id"))
    .join(item_freq.alias("fb"), F.col("tp.product_b") == F.col("fb.product_id"))
    .select(
        "tp.product_a", "tp.product_b", "tp.support_count",
        F.round(
            (F.col("tp.support_count") / F.lit(n_orders))
            / ((F.col("fa.cnt") / F.lit(n_orders)) * (F.col("fb.cnt") / F.lit(n_orders))),
            4,
        ).alias("lift"),
    )
    .orderBy(F.col("support_count").desc())
).show()
```

### A-10 · Funnel buy→return→complaint

```python
s1 = spark.createDataFrame([(1, "customers", customers.count())], "stage_no INT, stage STRING, customers LONG")
s2 = spark.createDataFrame([(2, "with_buy", buys.select("customer_id").distinct().count())], s1.schema)
s3 = spark.createDataFrame([(3, "with_return", returns.select("customer_id").distinct().count())], s1.schema)
s4 = spark.createDataFrame([(4, "with_product_complaint", prod_complaints.select("customer_id").distinct().count())], s1.schema)
stages = s1.unionByName(s2).unionByName(s3).unionByName(s4)
w = Window.orderBy("stage_no")
(
    stages
    .withColumn("prev", F.lag("customers").over(w))
    .withColumn(
        "conversion_from_previous_pct",
        F.round(100.0 * F.col("customers") / F.when(F.col("prev") == 0, F.lit(None)).otherwise(F.col("prev")), 2),
    )
    .drop("prev")
    .orderBy("stage_no")
).show()
```

### A-11 · Survival-style warranty

```python
banded = warranty.withColumn(
    "remaining",
    F.datediff(F.col("end_date"), F.lit(AS_OF).cast("date")),
).withColumn(
    "band",
    F.when(F.col("remaining") < 0, "expired")
     .when(F.col("remaining") < 30, "<30")
     .when(F.col("remaining") <= 90, "30-90")
     .when(F.col("remaining") <= 365, "90-365")
     .otherwise("365+"),
)
(
    banded.groupBy("band").agg(F.count(F.lit(1)).alias("warranty_count"))
    .withColumn(
        "ord",
        F.when(F.col("band") == "expired", 1)
         .when(F.col("band") == "<30", 2)
         .when(F.col("band") == "30-90", 3)
         .when(F.col("band") == "90-365", 4)
         .otherwise(5),
    )
    .orderBy("ord").drop("ord")
).show()
```

### A-12 · Claim hazard by category

```python
(
    warranty.alias("w")
    .join(products.alias("p"), "product_id")
    .groupBy("category")
    .agg(
        F.count(F.lit(1)).alias("warranties"),
        F.count(F.when(F.col("w.status") == "claimed", 1)).alias("claimed"),
    )
    .filter(F.col("warranties") >= 100)
    .withColumn("claim_rate_pct", F.round(100.0 * F.col("claimed") / F.col("warranties"), 2))
    .orderBy(F.col("claim_rate_pct").desc())
).show()
```

### A-13 · Repeat returners

```python
heavy = (
    returns.groupBy("customer_id")
    .agg(
        F.countDistinct("return_id").alias("returns"),
        F.sum("quantity").alias("total_return_qty"),
    )
    .filter(F.col("returns") >= 3)
)
w = Window.partitionBy("customer_id").orderBy(F.col("reason_cnt").desc(), F.col("reason"))
top_reason = (
    returns.alias("r")
    .join(heavy.alias("h"), "customer_id")
    .groupBy("r.customer_id", "r.reason")
    .agg(F.count(F.lit(1)).alias("reason_cnt"))
    .withColumn("rn", F.row_number().over(w))
    .filter(F.col("rn") == 1)
    .select(F.col("customer_id"), F.col("reason").alias("top_reason"))
)
(
    heavy.alias("h")
    .join(customers.alias("c"), "customer_id")
    .join(top_reason.alias("t"), "customer_id")
    .select("customer_id", "full_name", "returns", "total_return_qty", "top_reason")
    .orderBy(F.col("returns").desc(), F.col("customer_id"))
).show()
```

### A-14 · Return lag distribution

Uses `percentile_approx` (Spark). For exact percentiles, `spark.sql` + Postgres-style ordered-set aggs are not available; use higher accuracy if needed.

```python
lags = (
    returns.alias("r")
    .join(buys.alias("b"), "buy_id")
    .select(F.datediff(F.col("r.return_date"), F.col("b.order_date")).alias("lag_days"))
    .filter(F.col("lag_days") >= 0)
)
# approx quantiles (exact percentile_cont is SQL-only; use percentile_approx)
lags.agg(
    F.round(F.expr("percentile_approx(lag_days, 0.50)"), 2).alias("p50"),
    F.round(F.expr("percentile_approx(lag_days, 0.90)"), 2).alias("p90"),
    F.round(F.expr("percentile_approx(lag_days, 0.99)"), 2).alias("p99"),
).show()
```

### A-15 · Percentage of order value returned

```python
order_gmv = buys.groupBy("order_id").agg(F.sum("line_total").alias("order_gmv"))
returned_value = (
    returns.alias("r")
    .join(buys.alias("b"), "buy_id")
    .groupBy("r.order_id")
    .agg(F.sum(F.col("r.quantity") * F.col("b.unit_price")).alias("returned_value"))
)
(
    order_gmv.alias("o")
    .join(returned_value.alias("rv"), F.col("o.order_id") == F.col("rv.order_id"), "left")
    .select(
        F.col("o.order_id"),
        F.col("o.order_gmv"),
        F.coalesce(F.col("rv.returned_value"), F.lit(0)).alias("returned_value"),
        F.round(
            100.0 * F.coalesce(F.col("rv.returned_value"), F.lit(0)) / F.when(F.col("o.order_gmv") == 0, F.lit(None)).otherwise(F.col("o.order_gmv")),
            2,
        ).alias("return_pct"),
    )
    .withColumn("high_return_flag", F.col("return_pct") > 50)
    .orderBy(F.col("return_pct").desc_nulls_last(), F.col("order_id"))
).show()
```

### A-16 · Complaint after return sequence

```python
matched = (
    returns.alias("r")
    .join(prod_complaints.alias("pc"), "buy_id")
    .filter(F.col("pc.complaint_date") >= F.col("r.return_date"))
    .select("buy_id", "return_date", "complaint_date", "complaint_type")
)
matched.agg(F.countDistinct("buy_id").alias("buy_ids_with_return_then_complaint")).show()
matched.orderBy(F.col("complaint_date").desc()).limit(20).show()
```

### A-17 · Service complaint without buy

```python
untethered = svc_complaints.filter(F.col("buy_id").isNull())
buyer_ids = buys.select("customer_id").distinct()
(
    untethered.alias("u")
    .join(buyer_ids.alias("b"), "customer_id", "left")
    .agg(
        F.count(F.lit(1)).alias("untethered_complaints"),
        F.count(F.when(F.col("b.customer_id").isNotNull(), 1)).alias("with_other_buys"),
    )
    .withColumn(
        "pct",
        F.round(100.0 * F.col("with_other_buys") / F.when(F.col("untethered_complaints") == 0, F.lit(None)).otherwise(F.col("untethered_complaints")), 2),
    )
).show()
```

### A-18 · Detractor / promoter proxy

```python
buyers = buys.select("customer_id").distinct()
return_counts = returns.groupBy("customer_id").agg(F.countDistinct("return_id").alias("returns"))
escalated = (
    prod_complaints.filter(F.col("status") == "escalated").select("customer_id")
    .union(svc_complaints.filter(F.col("status") == "escalated").select("customer_id"))
    .distinct()
)
labeled = (
    buyers.alias("b")
    .join(return_counts.alias("rc"), "customer_id", "left")
    .join(escalated.withColumn("is_esc", F.lit(True)).alias("e"), "customer_id", "left")
    .withColumn(
        "segment",
        F.when(F.col("is_esc").isNotNull() | (F.coalesce(F.col("returns"), F.lit(0)) >= 2), "detractor")
         .when((F.coalesce(F.col("returns"), F.lit(0)) == 1) & F.col("is_esc").isNull(), "passive")
         .otherwise("promoter"),
    )
)
total = labeled.count()
(
    labeled.groupBy("segment")
    .agg(F.count(F.lit(1)).alias("customers"))
    .withColumn("pct", F.round(100.0 * F.col("customers") / F.lit(total), 2))
    .orderBy(F.col("customers").desc())
).show()
```

### A-19 · Offer stacking conflict

```python
a = offers.filter(F.col("status").isin("active", "scheduled")).alias("a")
b = offers.filter(F.col("status").isin("active", "scheduled")).alias("b")
(
    a.join(
        b,
        (F.col("a.product_id") == F.col("b.product_id"))
        & (F.col("a.offer_id") < F.col("b.offer_id"))
        & (F.col("a.start_date") <= F.col("b.end_date"))
        & (F.col("b.start_date") <= F.col("a.end_date")),
    )
    .select(
        F.col("a.product_id"),
        F.col("a.offer_id").alias("offer_id_a"),
        F.col("b.offer_id").alias("offer_id_b"),
        F.col("a.start_date").alias("start_a"),
        F.col("a.end_date").alias("end_a"),
        F.col("b.start_date").alias("start_b"),
        F.col("b.end_date").alias("end_b"),
    )
    .orderBy("product_id", "offer_id_a", "offer_id_b")
).show()
```

### A-20 · Best offer as-of purchase

Spark has no LATERAL; use left join + row_number per buy_id.

```python
# Broadcast-friendly approach: join then rank offers per buy
cand = (
    buys.alias("b")
    .join(
        offers.alias("o"),
        (F.col("b.product_id") == F.col("o.product_id"))
        & (F.col("o.start_date") <= F.col("b.order_date"))
        & (F.col("o.end_date") >= F.col("b.order_date")),
        "left",
    )
)
w = Window.partitionBy("b.buy_id").orderBy(
    F.col("o.discount_pct").desc_nulls_last(),
    F.col("o.discount_amount").desc_nulls_last(),
    F.col("o.offer_id").asc_nulls_last(),
)
(
    cand.withColumn("rn", F.row_number().over(w))
    .filter(F.col("rn") == 1)
    .select(
        F.col("b.buy_id"), F.col("b.product_id"), F.col("b.order_date"),
        F.col("o.offer_id"), F.col("o.discount_type"), F.col("o.discount_pct"), F.col("o.discount_amount"),
    )
    .orderBy("buy_id")
    .limit(1000)
).show()
```

### A-21 · Discounted GMV estimate

```python
cand = (
    buys.filter(F.col("order_status") == "completed").alias("b")
    .join(
        offers.alias("o"),
        (F.col("b.product_id") == F.col("o.product_id"))
        & (F.col("o.start_date") <= F.col("b.order_date"))
        & (F.col("o.end_date") >= F.col("b.order_date")),
        "left",
    )
)
w = Window.partitionBy("b.buy_id").orderBy(
    F.col("o.discount_pct").desc_nulls_last(),
    F.col("o.discount_amount").desc_nulls_last(),
    F.col("o.offer_id").asc_nulls_last(),
)
best = cand.withColumn("rn", F.row_number().over(w)).filter(F.col("rn") == 1)
priced = best.select(
    F.col("b.line_total").alias("line_total"),
    F.when(F.col("o.discount_type") == "percent", F.col("b.line_total") * (1 - F.col("o.discount_pct") / 100.0))
     .when(
         F.col("o.discount_type") == "amount",
         F.greatest(F.col("b.line_total") - F.col("o.discount_amount") * F.col("b.quantity"), F.lit(0)),
     )
     .otherwise(F.col("b.line_total"))
     .alias("discounted_line_total"),
)
(
    priced.agg(
        F.sum("line_total").alias("raw_gmv"),
        F.sum("discounted_line_total").alias("estimated_discounted_gmv"),
    )
    .withColumn("estimated_discount", F.col("raw_gmv") - F.col("estimated_discounted_gmv"))
).show()
```

### A-22 · Price vs catalog drift

```python
diffs = (
    buys.alias("b")
    .join(products.alias("p"), "product_id")
    .select(
        (F.abs(F.col("b.unit_price") - F.col("p.price")) / F.when(F.col("p.price") == 0, F.lit(None)).otherwise(F.col("p.price"))).alias("pct_diff")
    )
)
(
    diffs.agg(
        F.round(100.0 * F.count(F.when(F.col("pct_diff") > 0.05, 1)) / F.count(F.lit(1)), 2).alias("pct_lines_over_5pct_diff"),
        F.round(F.avg("pct_diff"), 4).alias("avg_pct_diff"),
    )
).show()
```

### A-23 · Margin leakage

```python
(
    buys.alias("b")
    .join(products.alias("p"), "product_id")
    .filter(F.col("b.order_status") == "completed")
    .groupBy("p.category")
    .agg(
        F.sum("b.line_total").alias("gmv"),
        F.sum((F.col("b.unit_price") - F.col("p.cost")) * F.col("b.quantity")).alias("margin"),
    )
    .withColumn("margin_pct", F.round(100.0 * F.col("margin") / F.when(F.col("gmv") == 0, F.lit(None)).otherwise(F.col("gmv")), 2))
    .orderBy(F.col("gmv").desc())
).show()
```

### A-24 · ABC inventory (revenue)

```python
product_gmv = (
    buys.filter(F.col("order_status") == "completed")
    .groupBy("product_id")
    .agg(F.sum("line_total").alias("gmv"))
)
w = Window.orderBy(F.col("gmv").desc(), F.col("product_id"))
ranked = (
    product_gmv
    .withColumn("total_gmv", F.sum("gmv").over(Window.rowsBetween(Window.unboundedPreceding, Window.unboundedFollowing)))
    .withColumn("running_gmv", F.sum("gmv").over(w.rowsBetween(Window.unboundedPreceding, Window.currentRow)))
)
labeled = ranked.withColumn(
    "abc_class",
    F.when(F.col("running_gmv") / F.col("total_gmv") <= 0.80, "A")
     .when(F.col("running_gmv") / F.col("total_gmv") <= 0.95, "B")
     .otherwise("C"),
)
(
    labeled.groupBy("abc_class")
    .agg(F.count(F.lit(1)).alias("product_count"), F.sum("gmv").alias("gmv"))
    .orderBy("abc_class")
).show()
```

### A-25 · Slow movers

```python
recent = (
    buys.filter(
        (F.col("order_status") == "completed")
        & (F.col("order_date") >= F.date_sub(F.lit(AS_OF).cast("date"), 365))
    ).select("product_id").distinct()
)
(
    products.alias("p")
    .filter((F.col("status") == "active") & (F.col("stock_qty") > 100))
    .join(recent.alias("r"), "product_id", "left_anti")
    .select("product_id", "product_name", "category", "stock_qty")
    .orderBy(F.col("stock_qty").desc(), F.col("product_id"))
).show()
```

### A-26 · Stock cover proxy

```python
sales = (
    buys.filter(
        (F.col("order_status") == "completed")
        & (F.col("order_date") >= F.date_sub(F.lit(AS_OF).cast("date"), 180))
        & (F.col("order_date") <= F.lit(AS_OF).cast("date"))
    )
    .groupBy("product_id")
    .agg((F.sum("quantity") / F.lit(180.0)).alias("avg_daily_qty"))
    .filter(F.col("avg_daily_qty") > 0)
)
cover = (
    products.join(sales, "product_id")
    .select(
        "product_id", "product_name", "stock_qty", "avg_daily_qty",
        (F.col("stock_qty") / F.col("avg_daily_qty")).alias("days_cover"),
    )
)
print("Top 20 cover")
cover.orderBy(F.col("days_cover").desc()).limit(20).show()
print("Bottom 20 cover")
cover.orderBy(F.col("days_cover").asc()).limit(20).show()
```

### A-27 · Simple customer LTV

```python
life = (
    buys.filter(F.col("order_status") == "completed")
    .groupBy("customer_id")
    .agg(
        F.min("order_date").alias("first_dt"),
        F.max("order_date").alias("last_dt"),
        F.sum("line_total").alias("gmv"),
    )
    .withColumn("lifespan_days", F.datediff(F.col("last_dt"), F.col("first_dt")))
    .filter(F.col("lifespan_days") >= 30)
    .withColumn("gmv_per_day", F.col("gmv") / F.col("lifespan_days"))
)
(
    life.join(customers, "customer_id")
    .select("customer_id", "full_name", "gmv", "lifespan_days", F.round("gmv_per_day", 2).alias("gmv_per_day"))
    .orderBy(F.col("gmv_per_day").desc())
    .limit(50)
).show()
```

### A-28 · Churn proxy label

```python
last_buy = (
    buys.filter(F.col("order_status") == "completed")
    .groupBy("customer_id")
    .agg(F.max("order_date").alias("last_order_date"))
)
labeled = (
    customers.join(last_buy, "customer_id")
    .withColumn("behaviorally_churned", F.col("last_order_date") < F.date_sub(F.lit(AS_OF).cast("date"), 365))
    .withColumn("status_churned", F.col("status") == "churned")
)
(
    labeled.agg(
        F.count(F.when(F.col("behaviorally_churned") & F.col("status_churned"), 1)).alias("both"),
        F.count(F.when(F.col("behaviorally_churned") & ~F.col("status_churned"), 1)).alias("behavior_only"),
        F.count(F.when(~F.col("behaviorally_churned") & F.col("status_churned"), 1)).alias("status_only"),
        F.count(F.when(~F.col("behaviorally_churned") & ~F.col("status_churned"), 1)).alias("neither"),
    )
).show()
```

### A-29 · State migration inconsistency

```python
churned = customers.filter(F.col("status") == "churned").select("customer_id")
recent_buyers = (
    buys.filter(
        (F.col("order_status") == "completed")
        & (F.col("order_date") >= F.lit("2025-01-01"))
    ).select("customer_id").distinct()
)
(
    churned.alias("c")
    .join(recent_buyers.alias("r"), "customer_id", "left")
    .agg(
        F.count(F.lit(1)).alias("churned_customers"),
        F.count(F.when(F.col("r.customer_id").isNotNull(), 1)).alias("with_recent_buy"),
    )
    .withColumn(
        "pct",
        F.round(100.0 * F.col("with_recent_buy") / F.when(F.col("churned_customers") == 0, F.lit(None)).otherwise(F.col("churned_customers")), 2),
    )
).show()
```

### A-30 · Payment cancel/refund rate

```python
(
    buys.groupBy("payment_method")
    .agg(
        F.count(F.lit(1)).alias("lines"),
        F.count(F.when(F.col("order_status").isin("cancelled", "refunded"), 1)).alias("cancelled_or_refunded"),
    )
    .filter(F.col("lines") >= 1000)
    .withColumn("rate_pct", F.round(100.0 * F.col("cancelled_or_refunded") / F.col("lines"), 2))
    .orderBy(F.col("rate_pct").desc())
).show()
```

### A-31 · Pivot payment × status

```python
(
    buys.groupBy("payment_method")
    .agg(
        F.count(F.when(F.col("order_status") == "processing", 1)).alias("processing"),
        F.count(F.when(F.col("order_status") == "shipped", 1)).alias("shipped"),
        F.count(F.when(F.col("order_status") == "completed", 1)).alias("completed"),
        F.count(F.when(F.col("order_status") == "cancelled", 1)).alias("cancelled"),
        F.count(F.when(F.col("order_status") == "refunded", 1)).alias("refunded"),
        F.count(F.lit(1)).alias("total"),
    )
    .orderBy("payment_method")
).show()
```

### A-32 · JSON order ticket

```python
sample_orders = buys.groupBy("order_id").count().orderBy("order_id").limit(10).select("order_id")
(
    buys.join(sample_orders, "order_id")
    .groupBy("order_id")
    .agg(
        F.min("customer_id").alias("customer_id"),
        F.collect_list(
            F.struct("buy_id", "product_id", "quantity", "line_total")
        ).alias("items"),
    )
    .select(
        "order_id",
        F.to_json(F.struct(F.col("customer_id"), F.col("items"))).alias("ticket"),
    )
    .orderBy("order_id")
).show(truncate=False)
```

### A-33 · Array agg categories per customer

```python
(
    buys.filter(F.col("order_status") == "completed")
    .join(products.select("product_id", "category"), "product_id")
    .groupBy("customer_id")
    .agg(
        F.sort_array(F.collect_set("category")).alias("categories"),
        F.countDistinct("category").alias("category_count"),
    )
    .filter(F.col("category_count") >= 5)
    .orderBy(F.col("category_count").desc(), F.col("customer_id"))
).show(truncate=False)
```

### A-34 · Year spine with recursive/series

```python
years = spark.range(2000, 2027).toDF("year")
yearly = (
    buys.filter(F.col("order_status") == "completed")
    .groupBy(F.year("order_date").alias("year"))
    .agg(F.sum("line_total").alias("gmv"))
)
(
    years.join(yearly, "year", "left")
    .select("year", F.coalesce(F.col("gmv"), F.lit(0)).alias("gmv"))
    .orderBy("year")
).show()
```

### A-35 · Calendar spine daily sales

```python
days = (
    spark.sql("SELECT explode(sequence(to_date('2024-01-01'), to_date('2024-12-31'), interval 1 day)) AS day")
)
daily = (
    buys.filter(
        (F.col("order_status") == "completed")
        & F.col("order_date").between(F.lit("2024-01-01"), F.lit("2024-12-31"))
    )
    .groupBy(F.col("order_date").alias("day"))
    .agg(F.sum("line_total").alias("gmv"))
)
(
    days.join(daily, "day", "left")
    .select("day", F.coalesce(F.col("gmv"), F.lit(0)).alias("gmv"))
    .orderBy("day")
).show()
```

### A-36 · Median and MAD

Uses approxQuantile; increase accuracy by lowering relativeError.

```python
completed = buys.filter(F.col("order_status") == "completed").select("line_total")
median = completed.approxQuantile("line_total", [0.5], 0.001)[0]
mad_df = completed.select(F.abs(F.col("line_total") - F.lit(median)).alias("dev"))
mad = mad_df.approxQuantile("dev", [0.5], 0.001)[0]
spark.createDataFrame(
    [(round(median, 2), round(mad, 2))],
    "median_line_total DOUBLE, mad DOUBLE",
).show()
```

### A-37 · Outlier lines (3σ)

```python
completed = buys.filter(F.col("order_status") == "completed")
stats = completed.agg(
    F.avg("line_total").alias("mean_lt"),
    F.stddev_samp("line_total").alias("sd_lt"),
    F.sum("line_total").alias("total_gmv"),
).collect()[0]
outliers = completed.filter(F.col("line_total") > stats["mean_lt"] + 3 * stats["sd_lt"])
outlier_gmv = outliers.agg(F.coalesce(F.sum("line_total"), F.lit(0)).alias("g")).collect()[0]["g"]
spark.createDataFrame(
    [(
        outliers.count(),
        float(outlier_gmv),
        round(100.0 * float(outlier_gmv) / float(stats["total_gmv"]), 2) if stats["total_gmv"] else None,
    )],
    "outlier_count LONG, outlier_gmv DOUBLE, outlier_gmv_pct_of_total DOUBLE",
).show()
```

### A-38 · RANK vs DENSE_RANK vs ROW_NUMBER

```python
pick = products.groupBy("category").count().orderBy(F.col("count").desc()).limit(1).collect()[0]["category"]
w = Window.orderBy(F.col("price").desc())
w2 = Window.orderBy(F.col("price").desc(), F.col("product_id"))
(
    products.filter(F.col("category") == pick)
    .select(
        "product_id", "price",
        F.rank().over(w).alias("rank_r"),
        F.dense_rank().over(w).alias("rank_d"),
        F.row_number().over(w2).alias("row_n"),
    )
    .orderBy(F.col("price").desc(), F.col("product_id"))
    .limit(50)
).show()
```

### A-39 · Top-N per category

```python
product_gmv = (
    buys.filter(F.col("order_status") == "completed")
    .join(products.select("product_id", "category", "product_name"), "product_id")
    .groupBy("category", "product_id", "product_name")
    .agg(F.sum("line_total").alias("gmv"))
)
w = Window.partitionBy("category").orderBy(F.col("gmv").desc(), F.col("product_id"))
(
    product_gmv.withColumn("rn", F.row_number().over(w))
    .filter(F.col("rn") <= 3)
    .orderBy("category", "rn")
).show()
```

### A-40 · Bought mobile never laptop

```python
mobile_buyers = (
    buys.filter(F.col("order_status") == "completed")
    .join(products.filter(F.col("category") == "mobile").select("product_id"), "product_id")
    .select("customer_id").distinct()
)
laptop_buyers = (
    buys.filter(F.col("order_status") == "completed")
    .join(products.filter(F.col("category") == "laptop").select("product_id"), "product_id")
    .select("customer_id").distinct()
)
(
    customers.join(mobile_buyers, "customer_id")
    .join(laptop_buyers, "customer_id", "left_anti")
    .select("customer_id", "full_name")
    .orderBy("customer_id")
).show()
```

### A-41 · Bought all of a category set

```python
(
    buys.filter(F.col("order_status") == "completed")
    .join(products.select("product_id", "category"), "product_id")
    .filter(F.col("category").isin("mobile", "laptop", "TV"))
    .groupBy("customer_id")
    .agg(F.countDistinct("category").alias("n_cats"))
    .filter(F.col("n_cats") == 3)
    .join(customers, "customer_id")
    .select("customer_id", "full_name")
    .orderBy("customer_id")
).show()
```

### A-42 · Return + complaint triangle

```python
both = returns.select("buy_id").distinct().intersect(prod_complaints.select("buy_id").distinct())
both.agg(F.count(F.lit(1)).alias("buy_ids_with_return_and_complaint")).show()
both.limit(50).withColumn("has_return", F.lit(True)).withColumn("has_complaint", F.lit(True)).show()
```

### A-43 · Window + FILTER combo

```python
w = Window.partitionBy("customer_id")
(
    buys.select(
        "buy_id", "customer_id", "order_status",
        F.count(F.lit(1)).over(w).alias("cust_total_lines"),
        F.count(F.when(F.col("order_status") == "completed", 1)).over(w).alias("cust_completed_lines"),
        F.count(F.when(F.col("order_status") == "refunded", 1)).over(w).alias("cust_refunded_lines"),
    )
    .orderBy("customer_id", "buy_id")
    .limit(100)
).show()
```

### A-44 · Deduplicate dirty orders

```python
w = Window.partitionBy("customer_id", "product_id", "order_date", "quantity").orderBy("buy_id")
ranked = buys.withColumn("rn", F.row_number().over(w))
ranked.agg(F.count(F.when(F.col("rn") > 1, 1)).alias("would_drop")).show()
```

### A-45 · Two plans for top-10 GMV

Prefer approach 1 for global top-N; approach 2 generalizes to top-N-per-group.

```python
# Approach 1
(
    buys.filter(F.col("order_status") == "completed")
    .groupBy("product_id")
    .agg(F.sum("line_total").alias("gmv"))
    .orderBy(F.col("gmv").desc())
    .limit(10)
).show()

# Approach 2
agg = (
    buys.filter(F.col("order_status") == "completed")
    .groupBy("product_id")
    .agg(F.sum("line_total").alias("gmv"))
)
w = Window.orderBy(F.col("gmv").desc(), F.col("product_id"))
(
    agg.withColumn("rn", F.row_number().over(w))
    .filter(F.col("rn") <= 10)
    .orderBy("rn")
).show()
# Optional: df.explain(True)
```

### A-46 · Partial index design

```python
# Spark query equivalent (indexes are a Postgres concern)
(
    prod_complaints
    .filter(F.col("status").isin("open", "in_progress", "escalated"))
    .select("complaint_id", "customer_id", "product_id", "complaint_date", "complaint_type", "status")
    .orderBy(F.col("complaint_date").desc())
).show()

# On Postgres (not Spark), suggested partial index:
# CREATE INDEX CONCURRENTLY ix_prod_complaints_openish_date
#   ON ecom_product_complaints_tbl (complaint_date DESC)
#   WHERE status IN ('open', 'in_progress', 'escalated');
```

### A-47 · Lost-update stock scenario

True lost-update control belongs in the database transaction; Spark example shows the predicate pattern only.

```python
# Spark batch jobs are not OLTP. Prefer conditional updates in Postgres:
# UPDATE ecom_products_tbl
# SET stock_qty = stock_qty - :q
# WHERE product_id = :id AND stock_qty >= :q
# RETURNING product_id, stock_qty;
#
# In Spark streaming/ETL, enforce non-negative stock in transformations:
delta_q = 1
product_id = 1
(
    products
    .filter((F.col("product_id") == product_id) & (F.col("stock_qty") >= delta_q))
    .withColumn("stock_qty", F.col("stock_qty") - F.lit(delta_q))
    .select("product_id", "stock_qty")
).show()
```

### A-48 · Offer timeline with LEAD

```python
w = Window.partitionBy("product_id").orderBy("start_date", "offer_id")
(
    offers
    .withColumn("next_start", F.lead("start_date").over(w))
    .withColumn(
        "effective_end",
        F.least(
            F.col("end_date"),
            F.coalesce(F.date_sub(F.col("next_start"), 1), F.col("end_date")),
        ),
    )
    .withColumn(
        "days_effective",
        F.datediff(F.col("effective_end"), F.col("start_date")) + 1,
    )
    .select("product_id", "offer_id", "start_date", "next_start", "effective_end", "days_effective")
    .orderBy("product_id", "start_date", "offer_id")
).show()
```

### A-49 · Buy vs order grain reconciliation

```python
buy_grain_gmv = buys.agg(F.sum("line_total").alias("buy_grain_gmv"))
order_grain_gmv = (
    buys.groupBy("order_id").agg(F.sum("line_total").alias("order_total"))
    .agg(F.sum("order_total").alias("order_grain_gmv"))
)
(
    buy_grain_gmv.crossJoin(order_grain_gmv)
    .withColumn("delta", F.col("buy_grain_gmv") - F.col("order_grain_gmv"))
).show()
```

### A-50 · Capstone dashboard SQL

```python
as_of = F.lit(AS_OF).cast("date")
month_start = F.date_trunc("month", as_of).cast("date")
prior_month_start = F.add_months(month_start, -1)

mtd_gmv = (
    buys.filter(
        (F.col("order_status") == "completed")
        & (F.col("order_date") >= month_start)
        & (F.col("order_date") <= as_of)
    ).agg(F.coalesce(F.sum("line_total"), F.lit(0)).alias("mtd_gmv")).collect()[0][0]
)
prior_mtd_gmv = (
    buys.filter(
        (F.col("order_status") == "completed")
        & (F.col("order_date") >= prior_month_start)
        & (F.col("order_date") < month_start)
    ).agg(F.coalesce(F.sum("line_total"), F.lit(0)).alias("prior_mtd_gmv")).collect()[0][0]
)
top_cats = (
    buys.filter(
        (F.col("order_status") == "completed")
        & (F.col("order_date") >= month_start)
        & (F.col("order_date") <= as_of)
    )
    .join(products.select("product_id", "category"), "product_id")
    .groupBy("category")
    .agg(F.sum("line_total").alias("gmv"))
    .orderBy(F.col("gmv").desc())
    .limit(5)
)
mtd_returns = returns.filter(
    (F.col("return_date") >= month_start) & (F.col("return_date") <= as_of)
).count()
mtd_buy_lines = buys.filter(
    (F.col("order_date") >= month_start) & (F.col("order_date") <= as_of)
).count()
mtd_return_rate_pct = round(100.0 * mtd_returns / mtd_buy_lines, 2) if mtd_buy_lines else None
open_pc = prod_complaints.filter(F.col("status").isin("open", "in_progress", "escalated")).count()
active_offer_count = offers.filter(F.col("status") == "active").count()

print("a_mtd_vs_prior", {"mtd_gmv": mtd_gmv, "prior_mtd_gmv": prior_mtd_gmv})
print("b_top5_categories"); top_cats.show()
print("c_return_rate", {"mtd_return_rate_pct": mtd_return_rate_pct})
print("d_open_complaints", open_pc)
print("e_active_offers", active_offer_count)
```


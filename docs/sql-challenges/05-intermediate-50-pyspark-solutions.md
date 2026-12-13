# Intermediate challenges — 50 PySpark solutions

Reference challenges: [01-intermediate-50.md](01-intermediate-50.md)  
SQL solutions: [03-intermediate-50-solutions.md](03-intermediate-50-solutions.md)

DataFrame API solutions against tables loaded from Postgres `datahive.public`.

## Shared setup

```python
from pyspark.sql import SparkSession, Window
from pyspark.sql import functions as F

spark = (
    SparkSession.builder
    .appName("ecommerce-sql-challenges")
    .getOrCreate()
)

jdbc_url = "jdbc:postgresql://localhost:5432/datahive"
props = {
    "user": "postgres",          # or from os.environ / .env
    "password": "YOUR_PASSWORD", # prefer env: os.environ["PGPASSWORD"]
    "driver": "org.postgresql.Driver",
}

def load(table: str):
    return spark.read.jdbc(jdbc_url, f"public.{table}", properties=props)

customers = load("ecom_customer_tbl")
products = load("ecom_products_tbl")
buys = load("ecom_buy_products_tbl")
returns = load("ecom_return_products_tbl")
warranty = load("ecom_product_warranty_tbl")
prod_complaints = load("ecom_product_complaints_tbl")
svc_complaints = load("ecom_service_complaints_tbl")
offers = load("ecom_products_offers_tbl")

# Optional: register temp views if you prefer spark.sql(...)
for name, df in {
    "ecom_customer_tbl": customers,
    "ecom_products_tbl": products,
    "ecom_buy_products_tbl": buys,
    "ecom_return_products_tbl": returns,
    "ecom_product_warranty_tbl": warranty,
    "ecom_product_complaints_tbl": prod_complaints,
    "ecom_service_complaints_tbl": svc_complaints,
    "ecom_products_offers_tbl": offers,
}.items():
    df.createOrReplaceTempView(name)

AS_OF = "2026-12-13"
```

Need the Postgres JDBC jar on the Spark classpath (e.g. `--packages org.postgresql:postgresql:42.7.4`).

---

### I-01 · Active customers by city

```python
(
    customers
    .filter(F.col("status") == "active")
    .groupBy("city")
    .agg(F.count(F.lit(1)).alias("active_customers"))
    .orderBy(F.col("active_customers").desc(), F.col("city").asc())
).show()
```

### I-02 · Category catalog mix

```python
(
    products
    .groupBy("category")
    .agg(
        F.count(F.lit(1)).alias("product_count"),
        F.round(F.avg("price"), 2).alias("avg_price"),
    )
    .orderBy(F.col("product_count").desc())
).show()
```

### I-03 · Brand margin snapshot

```python
(
    products
    .groupBy("brand")
    .agg(
        F.count(F.lit(1)).alias("product_count"),
        F.round(F.avg(F.col("price") - F.col("cost")), 2).alias("avg_unit_margin"),
    )
    .filter(F.col("product_count") >= 100)
    .orderBy(F.col("avg_unit_margin").desc())
).show()
```

### I-04 · Low-stock actives

```python
(
    products
    .filter((F.col("status") == "active") & (F.col("stock_qty") < 50))
    .select("product_id", "product_name", "category", "stock_qty")
    .orderBy(F.col("stock_qty").asc(), F.col("product_id").asc())
).show()
```

### I-05 · Signups in a year window

```python
(
    customers
    .filter(F.col("signup_date").between(F.lit("2020-01-01"), F.lit("2024-12-31")))
    .groupBy(F.year("signup_date").alias("signup_year"))
    .agg(F.count(F.lit(1)).alias("customer_count"))
    .orderBy("signup_year")
).show()
```

### I-06 · Orders vs line items

```python
(
    buys.agg(
        F.countDistinct("order_id").alias("distinct_orders"),
        F.count(F.lit(1)).alias("line_items"),
    )
).show()
```

### I-07 · Payment method mix

```python
total = buys.count()
(
    buys
    .groupBy("payment_method")
    .agg(F.count(F.lit(1)).alias("line_count"))
    .withColumn("pct_of_lines", F.round(100.0 * F.col("line_count") / F.lit(total), 2))
    .orderBy(F.col("line_count").desc())
).show()
```

### I-08 · Completed GMV by category

```python
(
    buys.alias("b")
    .join(products.alias("p"), F.col("b.product_id") == F.col("p.product_id"))
    .filter(F.col("b.order_status") == "completed")
    .groupBy("p.category")
    .agg(F.sum("b.line_total").alias("gmv"))
    .orderBy(F.col("gmv").desc())
).show()
```

### I-09 · Top 20 customers by spend

```python
(
    buys.alias("b")
    .join(customers.alias("c"), F.col("b.customer_id") == F.col("c.customer_id"))
    .filter(F.col("b.order_status") == "completed")
    .groupBy("c.customer_id", "c.full_name")
    .agg(F.sum("b.line_total").alias("gmv"))
    .orderBy(F.col("gmv").desc())
    .limit(20)
).show()
```

### I-10 · Customers with no purchases

```python
(
    customers.alias("c")
    .join(buys.alias("b"), F.col("c.customer_id") == F.col("b.customer_id"), "left_anti")
    .select("customer_id", "full_name", "email", "signup_date", "status")
).show()
```

### I-11 · Products never sold

```python
(
    products.alias("p")
    .join(buys.alias("b"), F.col("p.product_id") == F.col("b.product_id"), "left_anti")
    .select("product_id", "product_name", "category", "brand", "status")
    .orderBy("category", "product_id")
).show()
```

### I-12 · Multi-line orders

```python
(
    buys
    .groupBy("order_id")
    .agg(F.count(F.lit(1)).alias("line_count"))
    .filter(F.col("line_count") > 1)
    .orderBy(F.col("line_count").desc(), F.col("order_id"))
).show()
```

### I-13 · Order header rollup

```python
(
    buys
    .groupBy("order_id")
    .agg(
        F.min("customer_id").alias("customer_id"),
        F.min("order_date").alias("order_date"),
        F.count(F.lit(1)).alias("line_count"),
        F.sum("line_total").alias("order_gmv"),
    )
    .orderBy(F.col("order_date").desc(), F.col("order_id"))
).show()
```

### I-14 · CASE status buckets

```python
(
    buys
    .withColumn(
        "bucket",
        F.when(F.col("order_status").isin("completed", "shipped"), "good")
         .when(F.col("order_status").isin("cancelled", "refunded"), "bad")
         .otherwise("other"),
    )
    .groupBy("bucket")
    .agg(F.count(F.lit(1)).alias("line_count"))
    .orderBy(F.col("line_count").desc())
).show()
```

### I-15 · Quantity bands

```python
bands = buys.withColumn(
    "qty_band",
    F.when(F.col("quantity") == 1, "1")
     .when(F.col("quantity").between(2, 3), "2-3")
     .otherwise("4+"),
)
(
    bands
    .groupBy("qty_band")
    .agg(F.count(F.lit(1)).alias("line_count"))
    .withColumn(
        "ord",
        F.when(F.col("qty_band") == "1", 1)
         .when(F.col("qty_band") == "2-3", 2)
         .otherwise(3),
    )
    .orderBy("ord")
    .drop("ord")
).show()
```

### I-16 · City × payment heatmap counts

```python
(
    buys.alias("b")
    .join(customers.alias("c"), F.col("b.customer_id") == F.col("c.customer_id"))
    .filter(F.col("b.order_status") == "completed")
    .groupBy("c.city", "b.payment_method")
    .agg(F.count(F.lit(1)).alias("line_count"))
    .orderBy(F.col("city"), F.col("line_count").desc())
).show()
```

### I-17 · Return rate by reason

```python
(
    returns
    .groupBy("reason")
    .agg(F.count(F.lit(1)).alias("return_count"))
    .orderBy(F.col("return_count").desc())
).show()
```

### I-18 · Returns by product category

```python
(
    returns.alias("r")
    .join(products.alias("p"), F.col("r.product_id") == F.col("p.product_id"))
    .groupBy("p.category")
    .agg(F.count(F.lit(1)).alias("return_count"))
    .orderBy(F.col("return_count").desc())
).show()
```

### I-19 · Buyers who also returned

```python
buyer_ids = buys.select("customer_id").distinct()
returner_ids = returns.select("customer_id").distinct()
(
    customers.alias("c")
    .join(buyer_ids.alias("b"), "customer_id")
    .join(returner_ids.alias("r"), "customer_id")
    .select("c.customer_id", "c.full_name")
    .orderBy("customer_id")
).show()
```

### I-20 · Return qty vs buy qty

```python
(
    returns.alias("r")
    .join(buys.alias("b"), F.col("r.buy_id") == F.col("b.buy_id"))
    .filter(F.col("r.quantity") > F.col("b.quantity"))
    .select(
        F.col("r.return_id"),
        F.col("r.buy_id"),
        F.col("b.quantity").alias("buy_qty"),
        F.col("r.quantity").alias("return_qty"),
    )
    .orderBy("return_id")
).show()
```

### I-21 · Warranty length distribution

```python
(
    warranty
    .groupBy("warranty_months")
    .agg(F.count(F.lit(1)).alias("warranty_count"))
    .orderBy("warranty_months")
).show()
```

### I-22 · Active warranties as-of today

```python
(
    warranty
    .filter(
        (F.col("status") == "active")
        & (F.col("end_date") >= F.lit(AS_OF).cast("date"))
    )
    .select(
        "warranty_id", "customer_id", "product_id",
        "start_date", "end_date", "warranty_months",
    )
    .orderBy("end_date")
).show()
```

### I-23 · Warranty coverage after purchase

```python
days = (
    warranty.alias("w")
    .join(buys.alias("b"), F.col("w.buy_id") == F.col("b.buy_id"))
    .select((F.datediff(F.col("w.start_date"), F.col("b.order_date"))).alias("days_to_start"))
)
(
    days.agg(
        F.min("days_to_start").alias("min_days"),
        F.round(F.avg("days_to_start"), 2).alias("avg_days"),
        F.max("days_to_start").alias("max_days"),
    )
).show()
```

### I-24 · Product complaints by type

```python
(
    prod_complaints
    .groupBy("complaint_type", "status")
    .agg(F.count(F.lit(1)).alias("complaint_count"))
    .orderBy(F.col("complaint_count").desc())
).show()
```

### I-25 · Open escalations

```python
(
    prod_complaints.alias("pc")
    .join(customers.alias("c"), F.col("pc.customer_id") == F.col("c.customer_id"))
    .join(products.alias("p"), F.col("pc.product_id") == F.col("p.product_id"))
    .filter(F.col("pc.status").isin("open", "escalated"))
    .select(
        "pc.complaint_id", "pc.complaint_date", "pc.complaint_type", "pc.status",
        "c.email", "p.product_name",
    )
    .orderBy(F.col("complaint_date").desc())
).show()
```

### I-26 · Service complaints without purchase

```python
(
    svc_complaints.agg(
        F.count(F.when(F.col("buy_id").isNull(), 1)).alias("untethered_count"),
        F.round(
            100.0 * F.count(F.when(F.col("buy_id").isNull(), 1)) / F.count(F.lit(1)),
            2,
        ).alias("untethered_pct"),
    )
).show()
```

### I-27 · Service vs product complaint volume

```python
prod = prod_complaints.select(F.lit("product").alias("source"))
svc = svc_complaints.select(F.lit("service").alias("source"))
(
    prod.unionByName(svc)
    .groupBy("source")
    .agg(F.count(F.lit(1)).alias("complaint_count"))
    .orderBy(F.col("complaint_count").desc())
).show()
```

### I-28 · Offer type mix

```python
(
    offers
    .groupBy("discount_type", "status")
    .agg(F.count(F.lit(1)).alias("offer_count"))
    .orderBy(F.col("offer_count").desc())
).show()
```

### I-29 · Effective discount amount

```python
(
    offers
    .select(
        "offer_id",
        "product_id",
        "discount_type",
        F.when(F.col("discount_type") == "percent", F.col("discount_pct"))
         .otherwise(F.col("discount_amount"))
         .alias("discount_value"),
        F.when(F.col("discount_type") == "percent", F.lit("percent"))
         .otherwise(F.lit("amount"))
         .alias("value_unit"),
    )
    .orderBy("offer_id")
).show()
```

### I-30 · Products with active offers

```python
active_offer_products = (
    offers.filter(F.col("status") == "active").select("product_id").distinct()
)
(
    products.alias("p")
    .join(active_offer_products.alias("o"), "product_id")
    .select("product_id", "product_name", "category")
    .orderBy("category", "product_id")
).show()
```

### I-31 · Overlapping offer windows

```python
# Starter: multiple active/scheduled offers per product
starter = (
    offers
    .filter(F.col("status").isin("active", "scheduled"))
    .groupBy("product_id")
    .agg(F.count(F.lit(1)).alias("active_like_offer_count"))
    .filter(F.col("active_like_offer_count") > 1)
    .orderBy(F.col("active_like_offer_count").desc(), F.col("product_id"))
)
starter.show()

# Stretch: true date-range overlaps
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

### I-32 · COALESCE address display

```python
(
    customers
    .select(
        "customer_id",
        F.when(
            F.col("address_line2").isNull() | (F.trim(F.col("address_line2")) == ""),
            F.col("address_line1"),
        )
        .otherwise(F.concat_ws(", ", F.col("address_line1"), F.col("address_line2")))
        .alias("display_address"),
    )
    .orderBy("customer_id")
    .limit(20)
).show(truncate=False)
```

### I-33 · FILTER clause aggregates

```python
(
    buys.agg(
        F.count(F.lit(1)).alias("total_lines"),
        F.count(F.when(F.col("order_status") == "completed", 1)).alias("completed_lines"),
        F.count(F.when(F.col("order_status") == "cancelled", 1)).alias("cancelled_lines"),
        F.count(F.when(F.col("order_status") == "refunded", 1)).alias("refunded_lines"),
    )
).show()
```

### I-34 · Subquery in SELECT

```python
global_avg = products.agg(F.round(F.avg("price"), 2).alias("global_avg_price")).collect()[0][0]
(
    products
    .groupBy("category")
    .agg(F.count(F.lit(1)).alias("product_count"))
    .withColumn("global_avg_price", F.lit(global_avg))
    .orderBy(F.col("product_count").desc())
).show()
```

### I-35 · Correlated subquery

```python
cat_avg = products.groupBy("category").agg(F.avg("price").alias("category_avg_price"))
(
    products.alias("p")
    .join(cat_avg.alias("c"), "category")
    .filter(F.col("p.price") > F.col("c.category_avg_price"))
    .select(
        "p.product_id", "p.product_name", "p.category", "p.price",
        F.round("c.category_avg_price", 2).alias("category_avg_price"),
    )
    .orderBy("category", F.col("price").desc())
).show()
```

### I-36 · CTE basics — top categories

```python
completed = buys.filter(F.col("order_status") == "completed")
(
    completed.alias("b")
    .join(products.alias("p"), "product_id")
    .groupBy("category")
    .agg(F.sum("line_total").alias("gmv"))
    .orderBy(F.col("gmv").desc())
    .limit(10)
).show()
```

### I-37 · ROW_NUMBER first purchase

```python
w = Window.partitionBy("customer_id").orderBy("order_date", "buy_id")
(
    buys
    .withColumn("rn", F.row_number().over(w))
    .filter(F.col("rn") == 1)
    .select("customer_id", "buy_id", "order_id", "order_date", "line_total")
    .orderBy("customer_id")
).show()
```

### I-38 · RANK within category

```python
w = Window.partitionBy("category").orderBy(F.col("price").desc())
(
    products
    .withColumn("price_rank", F.rank().over(w))
    .filter(F.col("price_rank") <= 5)
    .select("category", "product_id", "product_name", "price", "price_rank")
    .orderBy("category", "price_rank", "product_id")
).show()
```

### I-39 · Running total spend

```python
pick_id = (
    buys.groupBy("customer_id").count()
    .orderBy(F.col("count").desc())
    .limit(1)
    .collect()[0]["customer_id"]
)
w = Window.orderBy("order_date", "buy_id").rowsBetween(Window.unboundedPreceding, Window.currentRow)
(
    buys.filter(F.col("customer_id") == pick_id)
    .select(
        "order_date", "buy_id", "line_total",
        F.sum("line_total").over(w).alias("running_gmv"),
    )
    .orderBy("order_date", "buy_id")
).show()
```

### I-40 · LAG repeat gap

```python
order_days = buys.select("customer_id", "order_date").distinct()
w = Window.partitionBy("customer_id").orderBy("order_date")
gaps = (
    order_days
    .withColumn("prev_date", F.lag("order_date").over(w))
    .withColumn("gap_days", F.datediff(F.col("order_date"), F.col("prev_date")))
    .filter(F.col("gap_days").isNotNull())
)
gaps.agg(F.round(F.avg("gap_days"), 2).alias("avg_gap_days")).show()
```

### I-41 · NTILE spend quartiles

```python
cust_gmv = (
    buys.filter(F.col("order_status") == "completed")
    .groupBy("customer_id")
    .agg(F.sum("line_total").alias("gmv"))
)
w = Window.orderBy("gmv")
(
    cust_gmv
    .withColumn("spend_quartile", F.ntile(4).over(w))
    .groupBy("spend_quartile")
    .agg(
        F.count(F.lit(1)).alias("customer_count"),
        F.min("gmv").alias("min_gmv"),
        F.max("gmv").alias("max_gmv"),
    )
    .orderBy("spend_quartile")
).show()
```

### I-42 · DISTINCT ON latest buy

Spark has no DISTINCT ON; `row_number()` over a descending window is the equivalent.

```python
w = Window.partitionBy("customer_id").orderBy(F.col("order_date").desc(), F.col("buy_id").desc())
(
    buys
    .withColumn("rn", F.row_number().over(w))
    .filter(F.col("rn") == 1)
    .select("customer_id", "buy_id", "order_date", "line_total", "order_status")
).show()
```

### I-43 · IN-list categories stock

```python
subset = products.filter(F.col("category").isin("mobile", "laptop", "TV"))
subset.agg(F.sum("stock_qty").alias("total_stock")).show()
(
    subset.groupBy("category")
    .agg(F.sum("stock_qty").alias("stock_sum"))
    .orderBy("category")
).show()
```

### I-44 · BETWEEN date sales

```python
(
    buys
    .filter(
        (F.col("order_status") == "completed")
        & F.col("order_date").between(F.lit("2023-01-01"), F.lit("2023-12-31"))
    )
    .agg(F.sum("line_total").alias("gmv"))
).show()
```

### I-45 · ILIKE product search

```python
(
    products
    .filter(F.lower(F.col("product_name")).like("%sku 1%"))
    .select("product_id", "product_name", "category", "brand")
    .orderBy("product_id")
    .limit(50)
).show()
```

### I-46 · Self-join same order

```python
a = buys.alias("a")
b = buys.alias("b")
(
    a.join(
        b,
        (F.col("a.order_id") == F.col("b.order_id"))
        & (F.col("a.buy_id") < F.col("b.buy_id")),
    )
    .select(
        F.col("a.order_id"),
        F.col("a.buy_id").alias("buy_id_a"),
        F.col("b.buy_id").alias("buy_id_b"),
    )
    .orderBy("order_id", "buy_id_a", "buy_id_b")
    .limit(100)
).show()
```

### I-47 · Triple join return story

```python
(
    returns.alias("r")
    .join(customers.alias("c"), F.col("r.customer_id") == F.col("c.customer_id"))
    .join(products.alias("p"), F.col("r.product_id") == F.col("p.product_id"))
    .join(buys.alias("b"), F.col("r.buy_id") == F.col("b.buy_id"))
    .select(
        "r.return_id", "r.return_date", "r.reason", "c.full_name",
        "p.category", "b.unit_price", "r.quantity",
    )
    .orderBy(F.col("return_date").desc())
    .limit(50)
).show()
```

### I-48 · Conditional aggregation pivot

```python
(
    customers
    .groupBy("state")
    .agg(
        F.sum(F.when(F.col("status") == "active", 1).otherwise(0)).alias("active_customers"),
        F.sum(F.when(F.col("status") == "inactive", 1).otherwise(0)).alias("inactive_customers"),
        F.sum(F.when(F.col("status") == "churned", 1).otherwise(0)).alias("churned_customers"),
        F.sum(F.when(F.col("status") == "suspended", 1).otherwise(0)).alias("suspended_customers"),
    )
    .orderBy("state")
).show()
```

### I-49 · Data quality orphan check

```python
(
    buys.alias("b")
    .join(customers.alias("c"), F.col("b.customer_id") == F.col("c.customer_id"), "left_anti")
    .agg(F.count(F.lit(1)).alias("orphan_count"))
).show()
```

### I-50 · Executive one-pager CTE

```python
customers_n = customers.count()
products_n = products.count()
buy_lines = buys.count()
returns_n = returns.count()
open_pc = prod_complaints.filter(
    F.col("status").isin("open", "in_progress", "escalated")
).count()
completed_gmv = (
    buys.filter(F.col("order_status") == "completed")
    .agg(F.coalesce(F.sum("line_total"), F.lit(0)).alias("gmv"))
    .collect()[0]["gmv"]
)
spark.createDataFrame(
    [(customers_n, products_n, buy_lines, returns_n, open_pc, float(completed_gmv))],
    "customers LONG, products LONG, buy_lines LONG, returns LONG, open_product_complaints LONG, completed_gmv DOUBLE",
).show()
```


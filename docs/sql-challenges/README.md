# Ecommerce SQL / PySpark challenges (intermediate & advanced)

Practice against the live Postgres ecommerce schema on **vidvan**:

| Item | Value |
|------|-------|
| Database | `datahive` (also mirrored in `adsql_ecom`) |
| Schema | `public` |
| Host / port | `localhost:5432` |

```sql
\c datahive
SET search_path TO public;
```

## Tables

| Table | Role |
|-------|------|
| `ecom_customer_tbl` | Customers |
| `ecom_products_tbl` | Catalog (12 categories) |
| `ecom_buy_products_tbl` | Order **line items** (`buy_id` PK; `order_id` is **not** unique) |
| `ecom_return_products_tbl` | Returns |
| `ecom_product_warranty_tbl` | Warranties |
| `ecom_product_complaints_tbl` | Product complaints |
| `ecom_service_complaints_tbl` | Service complaints (`buy_id` / `order_id` nullable together) |
| `ecom_products_offers_tbl` | Offers (`percent` ↔ `discount_pct`, `amount` ↔ `discount_amount`) |

## Files

| File | Contents |
|------|----------|
| [01-intermediate-50.md](01-intermediate-50.md) | 50 intermediate challenges |
| [02-advanced-50.md](02-advanced-50.md) | 50 advanced challenges |
| [03-intermediate-50-solutions.md](03-intermediate-50-solutions.md) | Reference **SQL** for I-01…I-50 |
| [04-advanced-50-solutions.md](04-advanced-50-solutions.md) | Reference **SQL** for A-01…A-50 |
| [05-intermediate-50-pyspark-solutions.md](05-intermediate-50-pyspark-solutions.md) | Reference **PySpark** for I-01…I-50 |
| [06-advanced-50-pyspark-solutions.md](06-advanced-50-pyspark-solutions.md) | Reference **PySpark** for A-01…A-50 |

Each challenge has **Description**, **Question**, **Prompt**, **Tables**, and **Skills**. Try the challenge first, then check SQL and/or PySpark solutions.

## How to practice

1. Read **Description** then **Prompt**.
2. Solve in SQL (`psql` / DataGrip) and/or PySpark (DataFrame API).
3. Compare with the matching solution file (equivalent formulations are OK).
4. Freeze as-of dates as `DATE '2026-12-13'` / `AS_OF = "2026-12-13"` when needed.

### PySpark notes

- Load tables over JDBC from `datahive` (see setup block in the PySpark solution files).
- Add the Postgres JDBC driver, e.g. `--packages org.postgresql:postgresql:42.7.4`.
- Prefer reading credentials from env / `.env` (`PGUSER`, `PGPASSWORD`) — never commit secrets.

# Ecommerce SQL challenges (intermediate & advanced)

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

Each challenge has:

| Field | Meaning |
|-------|---------|
| **Description** | Business context — why the query matters |
| **Prompt** | Exact deliverable (columns, filters, ordering) |
| **Tables** | Relations to use |
| **Skills** | SQL techniques practiced |

## How to practice

1. Read **Description** then **Prompt**.
2. Write SQL in DataGrip / `psql` against `datahive.public`.
3. Check NULLs, cancelled orders, multi-line `order_id`, and as-of `DATE '2026-12-13'`.
4. Prefer set-based SQL.

Solutions are omitted by default — ask if you want a solution key.

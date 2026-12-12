# Ecommerce CSV load order

Load **parents before children** so foreign keys succeed. Run `01_create_ecommerce_tables.sql` first, then load CSVs in the numbered sequence below.

CSV paths are relative to `docs/ecommerce-data/` (same filenames in the Project store).

## Numbered upload sequence

| Step | File | Table | Why this position |
|------|------|-------|-------------------|
| 1 | `ecom_customer_tbl.csv` | `ecom_customer_tbl` | Root parent. Referenced by buys, returns, warranty, both complaint tables. |
| 2 | `ecom_products_tbl.csv` | `ecom_products_tbl` | Root parent. Referenced by buys, returns, warranty, product complaints, offers. |
| 3 | `ecom_buy_products_tbl.csv` | `ecom_buy_products_tbl` | Needs `customer_id` → customers and `product_id` → products. Parent of returns, warranty, product complaints, and (optional) service complaints. |
| 4 | `ecom_return_products_tbl.csv` | `ecom_return_products_tbl` | Needs `buy_id` → buys, plus `customer_id` / `product_id`. |
| 5 | `ecom_product_warranty_tbl.csv` | `ecom_product_warranty_tbl` | Needs `buy_id`, `customer_id`, `product_id`. |
| 6 | `ecom_product_complaints_tbl.csv` | `ecom_product_complaints_tbl` | Needs `buy_id`, `customer_id`, `product_id`. |
| 7 | `ecom_service_complaints_tbl.csv` | `ecom_service_complaints_tbl` | Needs `customer_id`; optional `buy_id` FK when present (~15% of rows have both `buy_id` and `order_id` empty). |
| 8 | `ecom_products_offers_tbl.csv` | `ecom_products_offers_tbl` | Needs `product_id` only (independent of buys). Can run any time after step 2; listed last for a single linear checklist. |

Steps **4–8** may be reordered among themselves as long as step 3 (buys) is done before 4–7, and step 2 (products) before step 8.

## FK dependency summary

```
ecom_customer_tbl  ──┐
                     ├──► ecom_buy_products_tbl ──► returns / warranty / product_complaints
ecom_products_tbl  ──┘         │                        / service_complaints (buy_id optional)
                               │
ecom_products_tbl  ────────────┴──────────────────────► ecom_products_offers_tbl
```

- **Required FKs:** every child row’s non-null FK columns must already exist in the parent table.
- **`order_id`:** present on buys, returns, and (when filled) service complaints, but **not** a unique key on buys, so there is no formal FK on `order_id`. Prefer joining children to buys via `buy_id`.
- **Nullable FKs:** `ecom_service_complaints_tbl.buy_id` (and paired `order_id`) may be empty in the CSV → load as SQL `NULL`.
- **Offers:** `discount_pct` empty when `discount_type = amount`; `discount_amount` empty when `discount_type = percent` → load empties as `NULL`.
- **Customers:** `address_line2` may be empty → `NULL`.

## Optional `psql` / `COPY` hints

From the directory that contains the CSV files (header row present; columns already match table order):

```bash
# After connecting: \c your_database
# Ensure 01_create_ecommerce_tables.sql has been applied.

\copy ecom_customer_tbl FROM 'ecom_customer_tbl.csv' WITH (FORMAT csv, HEADER true, NULL '')
\copy ecom_products_tbl FROM 'ecom_products_tbl.csv' WITH (FORMAT csv, HEADER true, NULL '')
\copy ecom_buy_products_tbl FROM 'ecom_buy_products_tbl.csv' WITH (FORMAT csv, HEADER true, NULL '')
\copy ecom_return_products_tbl FROM 'ecom_return_products_tbl.csv' WITH (FORMAT csv, HEADER true, NULL '')
\copy ecom_product_warranty_tbl FROM 'ecom_product_warranty_tbl.csv' WITH (FORMAT csv, HEADER true, NULL '')
\copy ecom_product_complaints_tbl FROM 'ecom_product_complaints_tbl.csv' WITH (FORMAT csv, HEADER true, NULL '')
\copy ecom_service_complaints_tbl FROM 'ecom_service_complaints_tbl.csv' WITH (FORMAT csv, HEADER true, NULL '')
\copy ecom_products_offers_tbl FROM 'ecom_products_offers_tbl.csv' WITH (FORMAT csv, HEADER true, NULL '')
```

Server-side equivalent (files must be readable by the Postgres OS user):

```sql
COPY ecom_customer_tbl FROM '/absolute/path/ecom_customer_tbl.csv'
  WITH (FORMAT csv, HEADER true, NULL '');
-- …same order for the remaining seven files…
```

`NULL ''` turns empty CSV fields into SQL `NULL` (needed for `address_line2`, offer discount columns, and optional service `buy_id` / `order_id`).

### Column order (matches CSV headers / CREATE TABLE)

1. **customer:** `customer_id, full_name, email, phone, address_line1, address_line2, city, state, postal_code, country, signup_date, status`
2. **products:** `product_id, product_name, category, brand, price, cost, stock_qty, created_at, status`
3. **buy:** `buy_id, order_id, customer_id, product_id, quantity, unit_price, line_total, order_date, payment_method, order_status`
4. **return:** `return_id, buy_id, order_id, customer_id, product_id, return_date, quantity, reason, status`
5. **warranty:** `warranty_id, product_id, customer_id, buy_id, start_date, end_date, warranty_months, status`
6. **product complaints:** `complaint_id, customer_id, product_id, buy_id, complaint_date, complaint_type, description, status`
7. **service complaints:** `complaint_id, customer_id, buy_id, order_id, complaint_date, service_type, description, status`
8. **offers:** `offer_id, product_id, offer_name, discount_type, discount_pct, discount_amount, start_date, end_date, status`

Do not alter the CSV data; if a load fails, fix the DDL or load options, not the source files.

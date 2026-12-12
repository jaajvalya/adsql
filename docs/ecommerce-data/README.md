# Ecommerce synthetic CSV data

UTF-8 CSVs with header rows. Integer primary keys; foreign keys reference valid parent rows. Event/business dates fall between **2000-01-01** and **2026-12-13** (inclusive), spread across years.

## Row counts (data rows, excluding header)

| File | Rows |
|------|------|
| `ecom_customer_tbl.csv` | 10,000 |
| `ecom_products_tbl.csv` | 1,200 |
| `ecom_buy_products_tbl.csv` | 10,000 |
| `ecom_return_products_tbl.csv` | 10,000 |
| `ecom_product_warranty_tbl.csv` | 10,000 |
| `ecom_product_complaints_tbl.csv` | 10,000 |
| `ecom_service_complaints_tbl.csv` | 10,000 |
| `ecom_products_offers_tbl.csv` | 10,000 |

Products use 1,200 unique SKUs (100 per category) so transactional tables can reuse realistic catalog FKs.

## Product categories (all present)

`mobile`, `laptop`, `electronics`, `clothing`, `accessories`, `home decor`, `stationaries`, `furniture`, `TV`, `washing machine`, `cosmetics`, `perfumes`

## Columns

### `ecom_customer_tbl.csv`
`customer_id`, `full_name`, `email`, `phone`, `address_line1`, `address_line2`, `city`, `state`, `postal_code`, `country`, `signup_date`, `status`

### `ecom_products_tbl.csv`
`product_id`, `product_name`, `category`, `brand`, `price`, `cost`, `stock_qty`, `created_at`, `status`

### `ecom_buy_products_tbl.csv`
`buy_id`, `order_id`, `customer_id`, `product_id`, `quantity`, `unit_price`, `line_total`, `order_date`, `payment_method`, `order_status`

### `ecom_return_products_tbl.csv`
`return_id`, `buy_id`, `order_id`, `customer_id`, `product_id`, `return_date`, `quantity`, `reason`, `status`

### `ecom_product_warranty_tbl.csv`
`warranty_id`, `product_id`, `customer_id`, `buy_id`, `start_date`, `end_date`, `warranty_months`, `status`

### `ecom_product_complaints_tbl.csv`
`complaint_id`, `customer_id`, `product_id`, `buy_id`, `complaint_date`, `complaint_type`, `description`, `status`

### `ecom_service_complaints_tbl.csv`
`complaint_id`, `customer_id`, `buy_id`, `order_id`, `complaint_date`, `service_type`, `description`, `status`

(`buy_id` / `order_id` may be empty when the complaint is not tied to a purchase.)

### `ecom_products_offers_tbl.csv`
`offer_id`, `product_id`, `offer_name`, `discount_type`, `discount_pct`, `discount_amount`, `start_date`, `end_date`, `status`

(`discount_type` is `percent` or `amount`; the matching discount column is populated.)

## Foreign key relationships

```
ecom_customer_tbl.customer_id
  ← ecom_buy_products_tbl.customer_id
  ← ecom_return_products_tbl.customer_id
  ← ecom_product_warranty_tbl.customer_id
  ← ecom_product_complaints_tbl.customer_id
  ← ecom_service_complaints_tbl.customer_id

ecom_products_tbl.product_id
  ← ecom_buy_products_tbl.product_id
  ← ecom_return_products_tbl.product_id
  ← ecom_product_warranty_tbl.product_id
  ← ecom_product_complaints_tbl.product_id
  ← ecom_products_offers_tbl.product_id

ecom_buy_products_tbl.buy_id
  ← ecom_return_products_tbl.buy_id
  ← ecom_product_warranty_tbl.buy_id
  ← ecom_product_complaints_tbl.buy_id
  ← ecom_service_complaints_tbl.buy_id (optional)

ecom_buy_products_tbl.order_id
  ← ecom_return_products_tbl.order_id
  ← ecom_service_complaints_tbl.order_id (optional)
```

Temporal consistency: buy `order_date` is on/after customer `signup_date` and product `created_at`; returns/complaints/warranty starts are on/after the related buy date; offer windows start on/after product `created_at`. Warranty `end_date` may extend past 2026-12-13 for still-active coverage.

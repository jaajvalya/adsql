-- Bulk load synthetic ecommerce data aiming for >= 1 GiB per table.
-- Run as: psql -v ON_ERROR_STOP=1 -d datahive -f load_1gb_generate.sql
-- (or -d adsql_ecom). Requires real TABLES in search_path — not views.
--
-- Tip: if DataGrip/schema browser is set to a non-public schema, either
-- switch to public or run: SET search_path TO public;

\timing on
SET search_path TO public;
SET synchronous_commit = off;
SET maintenance_work_mem = '2GB';
SET work_mem = '256MB';
SET temp_buffers = '256MB';

-- -------------------------------------------------------------------------
-- Reset schema (fresh load)
-- -------------------------------------------------------------------------
\echo === Applying fresh DDL ===
\i ../ddl/01_create_ecommerce_tables.sql

-- -------------------------------------------------------------------------
-- Drop FKs and non-PK indexes for bulk speed
-- -------------------------------------------------------------------------
\echo === Dropping FKs and secondary indexes ===
ALTER TABLE ecom_buy_products_tbl DROP CONSTRAINT IF EXISTS fk_buy_customer;
ALTER TABLE ecom_buy_products_tbl DROP CONSTRAINT IF EXISTS fk_buy_product;
ALTER TABLE ecom_return_products_tbl DROP CONSTRAINT IF EXISTS fk_return_buy;
ALTER TABLE ecom_return_products_tbl DROP CONSTRAINT IF EXISTS fk_return_customer;
ALTER TABLE ecom_return_products_tbl DROP CONSTRAINT IF EXISTS fk_return_product;
ALTER TABLE ecom_product_warranty_tbl DROP CONSTRAINT IF EXISTS fk_warranty_product;
ALTER TABLE ecom_product_warranty_tbl DROP CONSTRAINT IF EXISTS fk_warranty_customer;
ALTER TABLE ecom_product_warranty_tbl DROP CONSTRAINT IF EXISTS fk_warranty_buy;
ALTER TABLE ecom_product_complaints_tbl DROP CONSTRAINT IF EXISTS fk_prod_complaint_customer;
ALTER TABLE ecom_product_complaints_tbl DROP CONSTRAINT IF EXISTS fk_prod_complaint_product;
ALTER TABLE ecom_product_complaints_tbl DROP CONSTRAINT IF EXISTS fk_prod_complaint_buy;
ALTER TABLE ecom_service_complaints_tbl DROP CONSTRAINT IF EXISTS fk_svc_complaint_customer;
ALTER TABLE ecom_service_complaints_tbl DROP CONSTRAINT IF EXISTS fk_svc_complaint_buy;
ALTER TABLE ecom_products_offers_tbl DROP CONSTRAINT IF EXISTS fk_offer_product;

DROP INDEX IF EXISTS ix_buy_customer_id;
DROP INDEX IF EXISTS ix_buy_product_id;
DROP INDEX IF EXISTS ix_buy_order_id;
DROP INDEX IF EXISTS ix_return_buy_id;
DROP INDEX IF EXISTS ix_warranty_buy_id;
DROP INDEX IF EXISTS ix_prod_complaint_buy_id;
DROP INDEX IF EXISTS ix_svc_complaint_buy_id;
DROP INDEX IF EXISTS ix_offer_product_id;

-- Keep unique email during load (IDs are unique); drop & recreate after if slow
ALTER TABLE ecom_customer_tbl DROP CONSTRAINT IF EXISTS uq_ecom_customer_email;

-- -------------------------------------------------------------------------
-- Row targets (calibrated for >= 1 GiB total_relation_size with indexes)
-- -------------------------------------------------------------------------
-- customers: 2.6M | products: 6.0M | buys: 8.5M
-- returns: 10M | warranty: 11.5M | prod_complaints: 2.1M
-- svc_complaints: 2.1M | offers: 6.2M

\echo === Loading ecom_customer_tbl (2.6M) ===
INSERT INTO ecom_customer_tbl
SELECT
  i,
  'Customer ' || i,
  'user' || i || '@example.com',
  '+91' || lpad(((i % 1000000000))::text, 10, '0'),
  rpad('Addr1-' || i, 180, 'X'),
  CASE WHEN i % 4 = 0 THEN NULL ELSE rpad('Addr2-' || i, 120, 'Y') END,
  (ARRAY['Mumbai','Delhi','Bengaluru','Chennai','Hyderabad','Pune','Kolkata','Ahmedabad'])[1 + (i % 8)],
  (ARRAY['MH','DL','KA','TN','TS','MH','WB','GJ'])[1 + (i % 8)],
  lpad((100000 + (i % 900000))::text, 6, '0'),
  'India',
  DATE '2000-01-01' + ((i % 9862))::int,
  (ARRAY['active','inactive','churned','suspended'])[1 + (i % 4)]
FROM generate_series(1, 2600000) AS i;

\echo === Loading ecom_products_tbl (6.0M) ===
INSERT INTO ecom_products_tbl
SELECT
  i,
  rpad('Product SKU ' || i, 95, 'P'),
  (ARRAY['mobile','laptop','electronics','clothing','accessories','home decor','stationaries','furniture','TV','washing machine','cosmetics','perfumes'])[1 + (i % 12)],
  (ARRAY['BrandA','BrandB','BrandC','BrandD','BrandE','BrandF','BrandG','BrandH'])[1 + (i % 8)],
  ((1000 + (i % 999000))::numeric / 100),
  ((500 + (i % 500000))::numeric / 100),
  (i % 5000),
  DATE '2000-01-01' + ((i % 9862))::int,
  (ARRAY['active','out_of_stock','discontinued'])[1 + (i % 3)]
FROM generate_series(1, 6000000) AS i;

\echo === Loading ecom_buy_products_tbl (8.5M) ===
INSERT INTO ecom_buy_products_tbl
SELECT
  i,
  (i + 2) / 3,
  1 + ((i - 1) % 2600000),
  1 + ((i - 1) % 6000000),
  1 + (i % 5),
  ((1000 + (i % 999000))::numeric / 100),
  ((1000 + (i % 999000))::numeric / 100) * (1 + (i % 5)),
  DATE '2000-01-01' + ((i % 9862))::int,
  (ARRAY['upi','card','cod','netbanking','wallet'])[1 + (i % 5)],
  (ARRAY['processing','shipped','completed','cancelled','refunded'])[1 + (i % 5)]
FROM generate_series(1, 8500000) AS i;

\echo === Loading ecom_return_products_tbl (10M) ===
INSERT INTO ecom_return_products_tbl
SELECT
  i,
  1 + ((i - 1) % 8500000),
  (1 + ((i - 1) % 8500000) + 2) / 3,
  1 + ((i - 1) % 2600000),
  1 + ((i - 1) % 6000000),
  DATE '2000-01-01' + ((i % 9862))::int,
  1 + (i % 3),
  (ARRAY['defective','wrong_item','size_mismatch','damaged_in_transit','not_as_described','changed_mind','late_delivery','quality_issue','missing_parts','expired_product'])[1 + (i % 10)],
  (ARRAY['requested','approved','picked_up','completed','rejected','refunded'])[1 + (i % 6)]
FROM generate_series(1, 10000000) AS i;

\echo === Loading ecom_product_warranty_tbl (11.5M) ===
INSERT INTO ecom_product_warranty_tbl
SELECT
  i,
  1 + ((i - 1) % 6000000),
  1 + ((i - 1) % 2600000),
  1 + ((i - 1) % 8500000),
  DATE '2000-01-01' + ((i % 9000))::int,
  DATE '2000-01-01' + ((i % 9000))::int + ((ARRAY[6,12,24,36])[1 + (i % 4)] * 30),
  (ARRAY[6,12,24,36])[1 + (i % 4)],
  (ARRAY['active','expired','void','claimed'])[1 + (i % 4)]
FROM generate_series(1, 11500000) AS i;

\echo === Loading ecom_product_complaints_tbl (2.1M) ===
INSERT INTO ecom_product_complaints_tbl
SELECT
  i,
  1 + ((i - 1) % 2600000),
  1 + ((i - 1) % 6000000),
  1 + ((i - 1) % 8500000),
  DATE '2000-01-01' + ((i % 9862))::int,
  (ARRAY['defect','quality','performance','missing_accessory','safety','counterfeit','packaging'])[1 + (i % 7)],
  rpad('Product complaint detail ' || i || ' ', 480, 'Z'),
  (ARRAY['open','in_progress','resolved','closed','escalated','rejected'])[1 + (i % 6)]
FROM generate_series(1, 2100000) AS i;

\echo === Loading ecom_service_complaints_tbl (2.1M) ===
INSERT INTO ecom_service_complaints_tbl
SELECT
  i,
  1 + ((i - 1) % 2600000),
  CASE WHEN i % 7 = 0 THEN NULL ELSE 1 + ((i - 1) % 8500000) END,
  CASE WHEN i % 7 = 0 THEN NULL ELSE (1 + ((i - 1) % 8500000) + 2) / 3 END,
  DATE '2000-01-01' + ((i % 9862))::int,
  (ARRAY['delivery','installation','customer_support','payment','refund_delay','packaging','app_experience','pickup'])[1 + (i % 8)],
  rpad('Service complaint detail ' || i || ' ', 480, 'S'),
  (ARRAY['open','in_progress','resolved','closed','escalated','rejected'])[1 + (i % 6)]
FROM generate_series(1, 2100000) AS i;

\echo === Loading ecom_products_offers_tbl (6.2M) ===
INSERT INTO ecom_products_offers_tbl
SELECT
  i,
  1 + ((i - 1) % 6000000),
  rpad('Offer ' || i, 95, 'O'),
  CASE WHEN i % 2 = 0 THEN 'percent' ELSE 'amount' END,
  CASE WHEN i % 2 = 0 THEN (5 + (i % 50))::numeric ELSE NULL END,
  CASE WHEN i % 2 = 1 THEN (10 + (i % 500))::numeric ELSE NULL END,
  DATE '2000-01-01' + ((i % 9000))::int,
  DATE '2000-01-01' + ((i % 9000))::int + 30 + (i % 60),
  (ARRAY['active','scheduled','expired','paused'])[1 + (i % 4)]
FROM generate_series(1, 6200000) AS i;

-- -------------------------------------------------------------------------
-- Recreate unique constraint, secondary indexes, FKs
-- -------------------------------------------------------------------------
\echo === Recreating unique email constraint ===
ALTER TABLE ecom_customer_tbl ADD CONSTRAINT uq_ecom_customer_email UNIQUE (email);

\echo === Recreating secondary indexes ===
CREATE INDEX ix_buy_customer_id ON ecom_buy_products_tbl (customer_id);
CREATE INDEX ix_buy_product_id ON ecom_buy_products_tbl (product_id);
CREATE INDEX ix_buy_order_id ON ecom_buy_products_tbl (order_id);
CREATE INDEX ix_return_buy_id ON ecom_return_products_tbl (buy_id);
CREATE INDEX ix_warranty_buy_id ON ecom_product_warranty_tbl (buy_id);
CREATE INDEX ix_prod_complaint_buy_id ON ecom_product_complaints_tbl (buy_id);
CREATE INDEX ix_svc_complaint_buy_id ON ecom_service_complaints_tbl (buy_id);
CREATE INDEX ix_offer_product_id ON ecom_products_offers_tbl (product_id);

\echo === Recreating foreign keys (NOT VALID then VALIDATE) ===
ALTER TABLE ecom_buy_products_tbl
  ADD CONSTRAINT fk_buy_customer FOREIGN KEY (customer_id) REFERENCES ecom_customer_tbl (customer_id) NOT VALID;
ALTER TABLE ecom_buy_products_tbl
  ADD CONSTRAINT fk_buy_product FOREIGN KEY (product_id) REFERENCES ecom_products_tbl (product_id) NOT VALID;
ALTER TABLE ecom_return_products_tbl
  ADD CONSTRAINT fk_return_buy FOREIGN KEY (buy_id) REFERENCES ecom_buy_products_tbl (buy_id) NOT VALID;
ALTER TABLE ecom_return_products_tbl
  ADD CONSTRAINT fk_return_customer FOREIGN KEY (customer_id) REFERENCES ecom_customer_tbl (customer_id) NOT VALID;
ALTER TABLE ecom_return_products_tbl
  ADD CONSTRAINT fk_return_product FOREIGN KEY (product_id) REFERENCES ecom_products_tbl (product_id) NOT VALID;
ALTER TABLE ecom_product_warranty_tbl
  ADD CONSTRAINT fk_warranty_product FOREIGN KEY (product_id) REFERENCES ecom_products_tbl (product_id) NOT VALID;
ALTER TABLE ecom_product_warranty_tbl
  ADD CONSTRAINT fk_warranty_customer FOREIGN KEY (customer_id) REFERENCES ecom_customer_tbl (customer_id) NOT VALID;
ALTER TABLE ecom_product_warranty_tbl
  ADD CONSTRAINT fk_warranty_buy FOREIGN KEY (buy_id) REFERENCES ecom_buy_products_tbl (buy_id) NOT VALID;
ALTER TABLE ecom_product_complaints_tbl
  ADD CONSTRAINT fk_prod_complaint_customer FOREIGN KEY (customer_id) REFERENCES ecom_customer_tbl (customer_id) NOT VALID;
ALTER TABLE ecom_product_complaints_tbl
  ADD CONSTRAINT fk_prod_complaint_product FOREIGN KEY (product_id) REFERENCES ecom_products_tbl (product_id) NOT VALID;
ALTER TABLE ecom_product_complaints_tbl
  ADD CONSTRAINT fk_prod_complaint_buy FOREIGN KEY (buy_id) REFERENCES ecom_buy_products_tbl (buy_id) NOT VALID;
ALTER TABLE ecom_service_complaints_tbl
  ADD CONSTRAINT fk_svc_complaint_customer FOREIGN KEY (customer_id) REFERENCES ecom_customer_tbl (customer_id) NOT VALID;
ALTER TABLE ecom_service_complaints_tbl
  ADD CONSTRAINT fk_svc_complaint_buy FOREIGN KEY (buy_id) REFERENCES ecom_buy_products_tbl (buy_id) NOT VALID;
ALTER TABLE ecom_products_offers_tbl
  ADD CONSTRAINT fk_offer_product FOREIGN KEY (product_id) REFERENCES ecom_products_tbl (product_id) NOT VALID;

ALTER TABLE ecom_buy_products_tbl VALIDATE CONSTRAINT fk_buy_customer;
ALTER TABLE ecom_buy_products_tbl VALIDATE CONSTRAINT fk_buy_product;
ALTER TABLE ecom_return_products_tbl VALIDATE CONSTRAINT fk_return_buy;
ALTER TABLE ecom_return_products_tbl VALIDATE CONSTRAINT fk_return_customer;
ALTER TABLE ecom_return_products_tbl VALIDATE CONSTRAINT fk_return_product;
ALTER TABLE ecom_product_warranty_tbl VALIDATE CONSTRAINT fk_warranty_product;
ALTER TABLE ecom_product_warranty_tbl VALIDATE CONSTRAINT fk_warranty_customer;
ALTER TABLE ecom_product_warranty_tbl VALIDATE CONSTRAINT fk_warranty_buy;
ALTER TABLE ecom_product_complaints_tbl VALIDATE CONSTRAINT fk_prod_complaint_customer;
ALTER TABLE ecom_product_complaints_tbl VALIDATE CONSTRAINT fk_prod_complaint_product;
ALTER TABLE ecom_product_complaints_tbl VALIDATE CONSTRAINT fk_prod_complaint_buy;
ALTER TABLE ecom_service_complaints_tbl VALIDATE CONSTRAINT fk_svc_complaint_customer;
ALTER TABLE ecom_service_complaints_tbl VALIDATE CONSTRAINT fk_svc_complaint_buy;
ALTER TABLE ecom_products_offers_tbl VALIDATE CONSTRAINT fk_offer_product;

ANALYZE ecom_customer_tbl;
ANALYZE ecom_products_tbl;
ANALYZE ecom_buy_products_tbl;
ANALYZE ecom_return_products_tbl;
ANALYZE ecom_product_warranty_tbl;
ANALYZE ecom_product_complaints_tbl;
ANALYZE ecom_service_complaints_tbl;
ANALYZE ecom_products_offers_tbl;

\echo === Final sizes ===
SELECT
  relname AS table_name,
  to_char(reltuples::bigint, 'FM999,999,999') AS est_rows,
  pg_size_pretty(pg_total_relation_size(c.oid)) AS total_size,
  pg_total_relation_size(c.oid) AS total_bytes,
  CASE WHEN pg_total_relation_size(c.oid) >= 1073741824 THEN 'YES' ELSE 'NO' END AS ge_1gib
FROM pg_class c
JOIN pg_namespace n ON n.oid = c.relnamespace
WHERE n.nspname = 'public' AND c.relkind = 'r' AND relname LIKE 'ecom_%'
ORDER BY relname;

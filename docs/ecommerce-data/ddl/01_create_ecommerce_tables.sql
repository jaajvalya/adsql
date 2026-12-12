-- =============================================================================
-- Ecommerce tables — PostgreSQL DDL
-- =============================================================================
-- Execution order:
--   1. DROP ... CASCADE (children first, reverse of create order) — optional reset
--   2. CREATE TABLE parents: ecom_customer_tbl, ecom_products_tbl
--   3. CREATE TABLE purchases: ecom_buy_products_tbl
--   4. CREATE TABLE children: returns, warranty, product complaints,
--      service complaints, offers
--
-- Column names and nullability match docs/ecommerce-data/*.csv so COPY / bulk
-- loads work without renaming. Money and percent values use NUMERIC(…,2).
--
-- Note: ecom_buy_products_tbl.order_id is NOT unique in the source CSVs
-- (many line items can share an order_id), so child tables that carry order_id
-- do not declare a formal FOREIGN KEY on order_id. Join on buy_id (or
-- buy_id + order_id) instead. Logical relationships are documented in comments.
-- =============================================================================

-- -----------------------------------------------------------------------------
-- Optional reset: drop children before parents
-- -----------------------------------------------------------------------------
DROP TABLE IF EXISTS ecom_products_offers_tbl CASCADE;
DROP TABLE IF EXISTS ecom_service_complaints_tbl CASCADE;
DROP TABLE IF EXISTS ecom_product_complaints_tbl CASCADE;
DROP TABLE IF EXISTS ecom_product_warranty_tbl CASCADE;
DROP TABLE IF EXISTS ecom_return_products_tbl CASCADE;
DROP TABLE IF EXISTS ecom_buy_products_tbl CASCADE;
DROP TABLE IF EXISTS ecom_products_tbl CASCADE;
DROP TABLE IF EXISTS ecom_customer_tbl CASCADE;

-- -----------------------------------------------------------------------------
-- 1. Parents (no FKs) — load first
-- -----------------------------------------------------------------------------

CREATE TABLE ecom_customer_tbl (
    customer_id   INTEGER       NOT NULL,
    full_name     VARCHAR(100)  NOT NULL,
    email         VARCHAR(255)  NOT NULL,
    phone         VARCHAR(20)   NOT NULL,
    address_line1 VARCHAR(200)  NOT NULL,
    address_line2 VARCHAR(200),                  -- nullable in CSV (~25% empty)
    city          VARCHAR(100)  NOT NULL,
    state         VARCHAR(100)  NOT NULL,
    postal_code   VARCHAR(20)   NOT NULL,
    country       VARCHAR(100)  NOT NULL,
    signup_date   DATE          NOT NULL,
    status        VARCHAR(20)   NOT NULL,
    CONSTRAINT pk_ecom_customer PRIMARY KEY (customer_id),
    CONSTRAINT uq_ecom_customer_email UNIQUE (email),
    CONSTRAINT ck_ecom_customer_status
        CHECK (status IN ('active', 'inactive', 'churned', 'suspended'))
);

CREATE TABLE ecom_products_tbl (
    product_id   INTEGER        NOT NULL,
    product_name VARCHAR(100)   NOT NULL,
    category     VARCHAR(50)    NOT NULL,
    brand        VARCHAR(50)    NOT NULL,
    price        NUMERIC(12, 2) NOT NULL,
    cost         NUMERIC(12, 2) NOT NULL,
    stock_qty    INTEGER        NOT NULL,
    created_at   DATE           NOT NULL,
    status       VARCHAR(20)    NOT NULL,
    CONSTRAINT pk_ecom_products PRIMARY KEY (product_id),
    CONSTRAINT ck_ecom_products_price CHECK (price >= 0),
    CONSTRAINT ck_ecom_products_cost CHECK (cost >= 0),
    CONSTRAINT ck_ecom_products_stock CHECK (stock_qty >= 0),
    CONSTRAINT ck_ecom_products_category CHECK (category IN (
        'mobile', 'laptop', 'electronics', 'clothing', 'accessories',
        'home decor', 'stationaries', 'furniture', 'TV', 'washing machine',
        'cosmetics', 'perfumes'
    )),
    CONSTRAINT ck_ecom_products_status
        CHECK (status IN ('active', 'out_of_stock', 'discontinued'))
);

-- -----------------------------------------------------------------------------
-- 2. Purchases (depends on customer + product) — load after parents
-- -----------------------------------------------------------------------------

CREATE TABLE ecom_buy_products_tbl (
    buy_id         INTEGER        NOT NULL,
    order_id       INTEGER        NOT NULL,      -- not unique; shared across lines
    customer_id    INTEGER        NOT NULL,
    product_id     INTEGER        NOT NULL,
    quantity       INTEGER        NOT NULL,
    unit_price     NUMERIC(12, 2) NOT NULL,
    line_total     NUMERIC(14, 2) NOT NULL,
    order_date     DATE           NOT NULL,
    payment_method VARCHAR(20)    NOT NULL,
    order_status   VARCHAR(20)    NOT NULL,
    CONSTRAINT pk_ecom_buy_products PRIMARY KEY (buy_id),
    CONSTRAINT fk_buy_customer
        FOREIGN KEY (customer_id) REFERENCES ecom_customer_tbl (customer_id),
    CONSTRAINT fk_buy_product
        FOREIGN KEY (product_id) REFERENCES ecom_products_tbl (product_id),
    CONSTRAINT ck_buy_quantity CHECK (quantity > 0),
    CONSTRAINT ck_buy_unit_price CHECK (unit_price >= 0),
    CONSTRAINT ck_buy_line_total CHECK (line_total >= 0),
    CONSTRAINT ck_buy_payment_method CHECK (payment_method IN (
        'upi', 'card', 'cod', 'netbanking', 'wallet'
    )),
    CONSTRAINT ck_buy_order_status CHECK (order_status IN (
        'processing', 'shipped', 'completed', 'cancelled', 'refunded'
    ))
);

CREATE INDEX ix_buy_customer_id ON ecom_buy_products_tbl (customer_id);
CREATE INDEX ix_buy_product_id ON ecom_buy_products_tbl (product_id);
CREATE INDEX ix_buy_order_id ON ecom_buy_products_tbl (order_id);

-- -----------------------------------------------------------------------------
-- 3. Children (depend on buy and/or product/customer) — load last
-- -----------------------------------------------------------------------------

CREATE TABLE ecom_return_products_tbl (
    return_id   INTEGER     NOT NULL,
    buy_id      INTEGER     NOT NULL,
    order_id    INTEGER     NOT NULL,             -- logical link; no FK (order_id not unique)
    customer_id INTEGER     NOT NULL,
    product_id  INTEGER     NOT NULL,
    return_date DATE        NOT NULL,
    quantity    INTEGER     NOT NULL,
    reason      VARCHAR(30) NOT NULL,
    status      VARCHAR(20) NOT NULL,
    CONSTRAINT pk_ecom_return_products PRIMARY KEY (return_id),
    CONSTRAINT fk_return_buy
        FOREIGN KEY (buy_id) REFERENCES ecom_buy_products_tbl (buy_id),
    CONSTRAINT fk_return_customer
        FOREIGN KEY (customer_id) REFERENCES ecom_customer_tbl (customer_id),
    CONSTRAINT fk_return_product
        FOREIGN KEY (product_id) REFERENCES ecom_products_tbl (product_id),
    CONSTRAINT ck_return_quantity CHECK (quantity > 0),
    CONSTRAINT ck_return_reason CHECK (reason IN (
        'defective', 'wrong_item', 'size_mismatch', 'damaged_in_transit',
        'not_as_described', 'changed_mind', 'late_delivery', 'quality_issue',
        'missing_parts', 'expired_product'
    )),
    CONSTRAINT ck_return_status CHECK (status IN (
        'requested', 'approved', 'picked_up', 'completed', 'rejected', 'refunded'
    ))
);

CREATE TABLE ecom_product_warranty_tbl (
    warranty_id     INTEGER     NOT NULL,
    product_id      INTEGER     NOT NULL,
    customer_id     INTEGER     NOT NULL,
    buy_id          INTEGER     NOT NULL,
    start_date      DATE        NOT NULL,
    end_date        DATE        NOT NULL,
    warranty_months INTEGER     NOT NULL,
    status          VARCHAR(20) NOT NULL,
    CONSTRAINT pk_ecom_product_warranty PRIMARY KEY (warranty_id),
    CONSTRAINT fk_warranty_product
        FOREIGN KEY (product_id) REFERENCES ecom_products_tbl (product_id),
    CONSTRAINT fk_warranty_customer
        FOREIGN KEY (customer_id) REFERENCES ecom_customer_tbl (customer_id),
    CONSTRAINT fk_warranty_buy
        FOREIGN KEY (buy_id) REFERENCES ecom_buy_products_tbl (buy_id),
    CONSTRAINT ck_warranty_months CHECK (warranty_months > 0),
    CONSTRAINT ck_warranty_dates CHECK (end_date >= start_date),
    CONSTRAINT ck_warranty_status CHECK (status IN (
        'active', 'expired', 'void', 'claimed'
    ))
);

CREATE TABLE ecom_product_complaints_tbl (
    complaint_id   INTEGER      NOT NULL,
    customer_id    INTEGER      NOT NULL,
    product_id     INTEGER      NOT NULL,
    buy_id         INTEGER      NOT NULL,
    complaint_date DATE         NOT NULL,
    complaint_type VARCHAR(30)  NOT NULL,
    description    VARCHAR(500) NOT NULL,
    status         VARCHAR(20)  NOT NULL,
    CONSTRAINT pk_ecom_product_complaints PRIMARY KEY (complaint_id),
    CONSTRAINT fk_prod_complaint_customer
        FOREIGN KEY (customer_id) REFERENCES ecom_customer_tbl (customer_id),
    CONSTRAINT fk_prod_complaint_product
        FOREIGN KEY (product_id) REFERENCES ecom_products_tbl (product_id),
    CONSTRAINT fk_prod_complaint_buy
        FOREIGN KEY (buy_id) REFERENCES ecom_buy_products_tbl (buy_id),
    CONSTRAINT ck_prod_complaint_type CHECK (complaint_type IN (
        'defect', 'quality', 'performance', 'missing_accessory',
        'safety', 'counterfeit', 'packaging'
    )),
    CONSTRAINT ck_prod_complaint_status CHECK (status IN (
        'open', 'in_progress', 'resolved', 'closed', 'escalated', 'rejected'
    ))
);

-- buy_id / order_id may be NULL when the complaint is not tied to a purchase.
CREATE TABLE ecom_service_complaints_tbl (
    complaint_id   INTEGER      NOT NULL,
    customer_id    INTEGER      NOT NULL,
    buy_id         INTEGER,                       -- nullable in CSV
    order_id       INTEGER,                       -- nullable; no FK (order_id not unique)
    complaint_date DATE         NOT NULL,
    service_type   VARCHAR(30)  NOT NULL,
    description    VARCHAR(500) NOT NULL,
    status         VARCHAR(20)  NOT NULL,
    CONSTRAINT pk_ecom_service_complaints PRIMARY KEY (complaint_id),
    CONSTRAINT fk_svc_complaint_customer
        FOREIGN KEY (customer_id) REFERENCES ecom_customer_tbl (customer_id),
    CONSTRAINT fk_svc_complaint_buy
        FOREIGN KEY (buy_id) REFERENCES ecom_buy_products_tbl (buy_id),
    CONSTRAINT ck_svc_complaint_buy_order_pair CHECK (
        (buy_id IS NULL AND order_id IS NULL)
        OR (buy_id IS NOT NULL AND order_id IS NOT NULL)
    ),
    CONSTRAINT ck_svc_complaint_type CHECK (service_type IN (
        'delivery', 'installation', 'customer_support', 'payment',
        'refund_delay', 'packaging', 'app_experience', 'pickup'
    )),
    CONSTRAINT ck_svc_complaint_status CHECK (status IN (
        'open', 'in_progress', 'resolved', 'closed', 'escalated', 'rejected'
    ))
);

-- discount_type = 'percent' → discount_pct set, discount_amount NULL
-- discount_type = 'amount'  → discount_amount set, discount_pct NULL
CREATE TABLE ecom_products_offers_tbl (
    offer_id        INTEGER        NOT NULL,
    product_id      INTEGER        NOT NULL,
    offer_name      VARCHAR(100)   NOT NULL,
    discount_type   VARCHAR(10)    NOT NULL,
    discount_pct    NUMERIC(5, 2),                -- nullable when type = amount
    discount_amount NUMERIC(12, 2),               -- nullable when type = percent
    start_date      DATE           NOT NULL,
    end_date        DATE           NOT NULL,
    status          VARCHAR(20)    NOT NULL,
    CONSTRAINT pk_ecom_products_offers PRIMARY KEY (offer_id),
    CONSTRAINT fk_offer_product
        FOREIGN KEY (product_id) REFERENCES ecom_products_tbl (product_id),
    CONSTRAINT ck_offer_dates CHECK (end_date >= start_date),
    CONSTRAINT ck_offer_discount_type CHECK (discount_type IN ('percent', 'amount')),
    CONSTRAINT ck_offer_discount_shape CHECK (
        (discount_type = 'percent'
            AND discount_pct IS NOT NULL
            AND discount_amount IS NULL
            AND discount_pct >= 0
            AND discount_pct <= 100)
        OR
        (discount_type = 'amount'
            AND discount_amount IS NOT NULL
            AND discount_pct IS NULL
            AND discount_amount >= 0)
    ),
    CONSTRAINT ck_offer_status CHECK (status IN (
        'active', 'scheduled', 'expired', 'paused'
    ))
);

CREATE INDEX ix_return_buy_id ON ecom_return_products_tbl (buy_id);
CREATE INDEX ix_warranty_buy_id ON ecom_product_warranty_tbl (buy_id);
CREATE INDEX ix_prod_complaint_buy_id ON ecom_product_complaints_tbl (buy_id);
CREATE INDEX ix_svc_complaint_buy_id ON ecom_service_complaints_tbl (buy_id);
CREATE INDEX ix_offer_product_id ON ecom_products_offers_tbl (product_id);

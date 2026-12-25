-- =====================================================================
-- 01_create_schema.sql
-- Olist E-Commerce Sales & Customer Retention Analytics
-- Creates the `olist` database and 8 tables with primary and foreign keys.
-- Tested on MySQL-compatible MariaDB 10.11; written for MySQL 8.0+.
--
-- Run from the project root:
--   mysql -u root -p < sql/01_create_schema.sql
-- =====================================================================

DROP DATABASE IF EXISTS olist;
CREATE DATABASE olist CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_ci;
USE olist;

-- ---------------------------------------------------------------------
-- Dimension: customers
-- customer_id        = one id PER ORDER (Olist creates a new one each order)
-- customer_unique_id = the real person. Use this for repeat/retention work.
-- ---------------------------------------------------------------------
CREATE TABLE customers (
    customer_id              CHAR(32)     NOT NULL,
    customer_unique_id       CHAR(32)     NOT NULL,
    customer_zip_code_prefix CHAR(5)      NOT NULL,
    customer_city            VARCHAR(64)  NOT NULL,
    customer_state           CHAR(2)      NOT NULL,
    PRIMARY KEY (customer_id),
    KEY idx_customers_unique (customer_unique_id),
    KEY idx_customers_state  (customer_state)
);

-- ---------------------------------------------------------------------
-- Dimension: sellers
-- ---------------------------------------------------------------------
CREATE TABLE sellers (
    seller_id              CHAR(32)    NOT NULL,
    seller_zip_code_prefix CHAR(5)     NOT NULL,
    seller_city            VARCHAR(64) NOT NULL,
    seller_state           CHAR(2)     NOT NULL,
    PRIMARY KEY (seller_id)
);

-- ---------------------------------------------------------------------
-- Lookup: Portuguese -> English category names
-- ---------------------------------------------------------------------
CREATE TABLE product_category_translation (
    product_category_name         VARCHAR(64) NOT NULL,
    product_category_name_english VARCHAR(64) NOT NULL,
    PRIMARY KEY (product_category_name)
);

-- ---------------------------------------------------------------------
-- Dimension: products
-- Column names keep Olist's original spelling ("lenght") so the CSV loads 1:1.
-- ---------------------------------------------------------------------
CREATE TABLE products (
    product_id                 CHAR(32)    NOT NULL,
    product_category_name      VARCHAR(64) NULL,
    product_name_lenght        INT         NULL,
    product_description_lenght INT         NULL,
    product_photos_qty         INT         NULL,
    product_weight_g           INT         NULL,
    product_length_cm          INT         NULL,
    product_height_cm          INT         NULL,
    product_width_cm           INT         NULL,
    PRIMARY KEY (product_id),
    KEY idx_products_category (product_category_name)
);

-- ---------------------------------------------------------------------
-- Fact: orders (one row per order)
-- ---------------------------------------------------------------------
CREATE TABLE orders (
    order_id                      CHAR(32)    NOT NULL,
    customer_id                   CHAR(32)    NOT NULL,
    order_status                  VARCHAR(16) NOT NULL,
    order_purchase_timestamp      DATETIME    NOT NULL,
    order_approved_at             DATETIME    NULL,
    order_delivered_carrier_date  DATETIME    NULL,
    order_delivered_customer_date DATETIME    NULL,
    order_estimated_delivery_date DATETIME    NOT NULL,
    PRIMARY KEY (order_id),
    KEY idx_orders_customer (customer_id),
    KEY idx_orders_purchase (order_purchase_timestamp),
    KEY idx_orders_status   (order_status),
    CONSTRAINT fk_orders_customer FOREIGN KEY (customer_id) REFERENCES customers (customer_id)
);

-- ---------------------------------------------------------------------
-- Fact: order_items (one row per item in an order)
-- ---------------------------------------------------------------------
CREATE TABLE order_items (
    order_id            CHAR(32)      NOT NULL,
    order_item_id       INT           NOT NULL,   -- 1, 2, 3 ... within an order
    product_id          CHAR(32)      NOT NULL,
    seller_id           CHAR(32)      NOT NULL,
    shipping_limit_date DATETIME      NOT NULL,
    price               DECIMAL(10,2) NOT NULL,
    freight_value       DECIMAL(10,2) NOT NULL,
    PRIMARY KEY (order_id, order_item_id),
    KEY idx_items_product (product_id),
    KEY idx_items_seller  (seller_id),
    CONSTRAINT fk_items_order   FOREIGN KEY (order_id)   REFERENCES orders (order_id),
    CONSTRAINT fk_items_product FOREIGN KEY (product_id) REFERENCES products (product_id),
    CONSTRAINT fk_items_seller  FOREIGN KEY (seller_id)  REFERENCES sellers (seller_id)
);

-- ---------------------------------------------------------------------
-- Fact: order_payments (an order can be paid in several parts)
-- ---------------------------------------------------------------------
CREATE TABLE order_payments (
    order_id             CHAR(32)      NOT NULL,
    payment_sequential   INT           NOT NULL,
    payment_type         VARCHAR(16)   NOT NULL,
    payment_installments INT           NOT NULL,
    payment_value        DECIMAL(10,2) NOT NULL,
    PRIMARY KEY (order_id, payment_sequential),
    CONSTRAINT fk_payments_order FOREIGN KEY (order_id) REFERENCES orders (order_id)
);

-- ---------------------------------------------------------------------
-- Fact: order_reviews
-- review_id is NOT unique in the raw file (the same review can be linked to
-- several orders), so the key is (review_id, order_id).
-- ---------------------------------------------------------------------
CREATE TABLE order_reviews (
    review_id               CHAR(32)     NOT NULL,
    order_id                CHAR(32)     NOT NULL,
    review_score            TINYINT      NOT NULL,
    review_comment_title    VARCHAR(255) NULL,
    review_comment_message  TEXT         NULL,
    review_creation_date    DATETIME     NOT NULL,
    review_answer_timestamp DATETIME     NOT NULL,
    PRIMARY KEY (review_id, order_id),
    KEY idx_reviews_order (order_id),
    CONSTRAINT fk_reviews_order FOREIGN KEY (order_id) REFERENCES orders (order_id),
    CONSTRAINT chk_review_score CHECK (review_score BETWEEN 1 AND 5)
);

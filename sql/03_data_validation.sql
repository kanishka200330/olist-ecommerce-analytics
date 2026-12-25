-- =====================================================================
-- 03_data_validation.sql
-- Data-quality checks run BEFORE any analysis.
-- Each query returns a small result you can read and explain.
-- Run:  mysql -u root -p olist < sql/03_data_validation.sql
-- =====================================================================

USE olist;

-- V1. Row counts and date range ----------------------------------------
SELECT COUNT(*)                        AS total_orders,
       MIN(order_purchase_timestamp)   AS first_order,
       MAX(order_purchase_timestamp)   AS last_order
FROM orders;

-- V2. Order status distribution -----------------------------------------
SELECT order_status,
       COUNT(*)                                          AS orders,
       ROUND(100 * COUNT(*) / SUM(COUNT(*)) OVER (), 2)  AS pct_of_orders
FROM orders
GROUP BY order_status
ORDER BY orders DESC;

-- V3. Missing values in the order timeline ------------------------------
SELECT SUM(order_approved_at IS NULL)             AS missing_approved,
       SUM(order_delivered_carrier_date IS NULL)  AS missing_carrier_date,
       SUM(order_delivered_customer_date IS NULL) AS missing_delivered_date
FROM orders;

-- V4. Delivered orders that have NO delivery date (inconsistent rows) ----
SELECT COUNT(*) AS delivered_without_delivery_date
FROM orders
WHERE order_status = 'delivered'
  AND order_delivered_customer_date IS NULL;

-- V5. Impossible timelines: delivered/approved BEFORE purchase ----------
SELECT SUM(order_delivered_customer_date < order_purchase_timestamp) AS delivered_before_purchase,
       SUM(order_approved_at < order_purchase_timestamp)             AS approved_before_purchase,
       SUM(order_delivered_customer_date < order_delivered_carrier_date) AS delivered_before_carrier
FROM orders;

-- V6. Duplicate checks ---------------------------------------------------
SELECT 'orders.order_id'          AS check_name, COUNT(*) - COUNT(DISTINCT order_id)  AS duplicates FROM orders
UNION ALL
SELECT 'order_reviews.review_id',  COUNT(*) - COUNT(DISTINCT review_id)               FROM order_reviews
UNION ALL
SELECT 'order_reviews.order_id (orders with >1 review row)',
       COUNT(*) - COUNT(DISTINCT order_id)                                             FROM order_reviews;

-- V7. Referential integrity (orphans) -----------------------------------
-- FKs already block orphan child rows; these show PARENT rows with no children.
SELECT 'orders without items'    AS check_name, COUNT(*) AS cnt
FROM orders o LEFT JOIN order_items i ON i.order_id = o.order_id
WHERE i.order_id IS NULL
UNION ALL
SELECT 'orders without payment', COUNT(*)
FROM orders o LEFT JOIN order_payments p ON p.order_id = o.order_id
WHERE p.order_id IS NULL
UNION ALL
SELECT 'orders without review', COUNT(*)
FROM orders o LEFT JOIN order_reviews r ON r.order_id = o.order_id
WHERE r.order_id IS NULL;

-- V8. Status of orders that have no items --------------------------------
SELECT o.order_status, COUNT(*) AS orders_without_items
FROM orders o LEFT JOIN order_items i ON i.order_id = o.order_id
WHERE i.order_id IS NULL
GROUP BY o.order_status
ORDER BY orders_without_items DESC;

-- V9. Value sanity checks ------------------------------------------------
SELECT SUM(price <= 0)          AS non_positive_price,
       SUM(freight_value < 0)   AS negative_freight,
       SUM(freight_value = 0)   AS zero_freight,
       MIN(price)               AS min_price,
       MAX(price)               AS max_price
FROM order_items;

SELECT SUM(payment_value = 0)   AS zero_payments,
       SUM(payment_value < 0)   AS negative_payments,
       SUM(payment_type = 'not_defined') AS undefined_payment_type
FROM order_payments;

-- V10. Reconcile payments vs. (price + freight) per order ---------------
-- Payments include instalment interest, vouchers, etc., so small gaps are
-- expected; this shows HOW MANY orders differ by more than R$1.
WITH item_totals AS (
    SELECT order_id, SUM(price + freight_value) AS items_total
    FROM order_items
    GROUP BY order_id
),
pay_totals AS (
    SELECT order_id, SUM(payment_value) AS paid_total
    FROM order_payments
    GROUP BY order_id
)
SELECT COUNT(*)                                             AS orders_compared,
       SUM(ABS(i.items_total - p.paid_total) <= 1)          AS match_within_1_brl,
       SUM(ABS(i.items_total - p.paid_total) > 1)           AS differ_more_than_1_brl
FROM item_totals i
JOIN pay_totals  p ON p.order_id = i.order_id;

-- V11. Products with no category / categories with no English name ------
SELECT SUM(p.product_category_name IS NULL)                 AS products_without_category,
       SUM(p.product_category_name IS NOT NULL
           AND t.product_category_name IS NULL)              AS untranslated_categories
FROM products p
LEFT JOIN product_category_translation t
       ON t.product_category_name = p.product_category_name;

-- V12. Customers: order-level ids vs real people -------------------------
SELECT COUNT(DISTINCT customer_id)        AS customer_ids,
       COUNT(DISTINCT customer_unique_id) AS unique_customers
FROM customers;

-- V13. Review score distribution -----------------------------------------
SELECT review_score, COUNT(*) AS reviews
FROM order_reviews
GROUP BY review_score
ORDER BY review_score;

-- V14. Monthly order volume (spot thin months at the edges) -------------
SELECT DATE_FORMAT(order_purchase_timestamp, '%Y-%m') AS order_month,
       COUNT(*)                                       AS orders
FROM orders
GROUP BY order_month
ORDER BY order_month;

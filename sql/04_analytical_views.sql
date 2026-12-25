-- =====================================================================
-- 04_analytical_views.sql
-- Reusable, cleaned views that the analysis queries (and Power BI, if you
-- connect it straight to MySQL) are built on.
--
-- Business rules used everywhere in this project (SQL, Python, Power BI):
--   * Revenue          = item price + freight_value (from order_items)
--   * Scope            = orders with order_status = 'delivered'
--   * Customer         = customer_unique_id (customer_id changes every order)
--   * Trend window     = Jan-2017 to Aug-2018 (months before/after are tiny)
--   * On time          = delivered date <= estimated delivery date (by day)
--   * Review per order = most recent review row for that order
-- Run:  mysql -u root -p olist < sql/04_analytical_views.sql
-- =====================================================================

USE olist;

-- ---------------------------------------------------------------------
-- vw_order_items_enriched: one row per item, with English category name
-- ---------------------------------------------------------------------
CREATE OR REPLACE VIEW vw_order_items_enriched AS
SELECT i.order_id,
       i.order_item_id,
       i.product_id,
       i.seller_id,
       COALESCE(t.product_category_name_english, 'unknown') AS category,
       i.price,
       i.freight_value,
       i.price + i.freight_value                          AS item_revenue
FROM order_items i
JOIN products p                          ON p.product_id = i.product_id
LEFT JOIN product_category_translation t ON t.product_category_name = p.product_category_name;

-- ---------------------------------------------------------------------
-- vw_latest_review: one review per order (ROW_NUMBER window function)
-- ---------------------------------------------------------------------
CREATE OR REPLACE VIEW vw_latest_review AS
SELECT order_id, review_score, review_creation_date
FROM (
    SELECT order_id,
           review_score,
           review_creation_date,
           ROW_NUMBER() OVER (PARTITION BY order_id
                              ORDER BY review_answer_timestamp DESC, review_id) AS rn
    FROM order_reviews
) ranked
WHERE rn = 1;

-- ---------------------------------------------------------------------
-- vw_delivered_orders: the main order-level fact table
-- ---------------------------------------------------------------------
CREATE OR REPLACE VIEW vw_delivered_orders AS
WITH item_totals AS (
    SELECT order_id,
           COUNT(*)                   AS item_count,
           SUM(price)                 AS product_value,
           SUM(freight_value)         AS freight_value,
           SUM(price + freight_value) AS revenue
    FROM order_items
    GROUP BY order_id
)
SELECT o.order_id,
       c.customer_unique_id,
       c.customer_state,
       o.order_purchase_timestamp,
       DATE_FORMAT(o.order_purchase_timestamp, '%Y-%m-01')            AS order_month,
       it.item_count,
       it.product_value,
       it.freight_value,
       it.revenue,
       o.order_delivered_customer_date,
       o.order_estimated_delivery_date,
       DATEDIFF(o.order_delivered_customer_date, o.order_purchase_timestamp) AS delivery_days,
       DATEDIFF(o.order_delivered_customer_date, o.order_estimated_delivery_date) AS days_vs_estimate,
       CASE
           WHEN o.order_delivered_customer_date IS NULL THEN NULL
           WHEN DATE(o.order_delivered_customer_date) <= DATE(o.order_estimated_delivery_date) THEN 1
           ELSE 0
       END                                                            AS is_on_time,
       r.review_score
FROM orders o
JOIN customers   c  ON c.customer_id = o.customer_id
JOIN item_totals it ON it.order_id   = o.order_id
LEFT JOIN vw_latest_review r ON r.order_id = o.order_id
WHERE o.order_status = 'delivered';

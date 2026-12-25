-- =====================================================================
-- 05_analysis_queries.sql
-- Business questions answered with JOINs, CTEs and WINDOW FUNCTIONS.
-- Depends on the views in 04_analytical_views.sql.
-- Run:  mysql -u root -p olist < sql/05_analysis_queries.sql
-- Saved output of every query: reports/sql_outputs/05_analysis_output.txt
-- =====================================================================

USE olist;

-- =====================================================================
-- SECTION A. SALES & REVENUE
-- =====================================================================

-- Q1. Headline KPIs for all delivered orders ----------------------------
SELECT COUNT(*)                                   AS delivered_orders,
       COUNT(DISTINCT customer_unique_id)         AS customers,
       ROUND(SUM(revenue), 2)                     AS total_revenue,
       ROUND(SUM(revenue) / COUNT(*), 2)          AS avg_order_value,
       ROUND(SUM(item_count) / COUNT(*), 2)       AS items_per_order,
       ROUND(100 * SUM(freight_value) / SUM(revenue), 2) AS freight_pct_of_revenue
FROM vw_delivered_orders;

-- Q2. Monthly revenue, orders, AOV and month-on-month growth (LAG) -----
WITH monthly AS (
    SELECT order_month,
           COUNT(*)      AS orders,
           SUM(revenue)  AS revenue
    FROM vw_delivered_orders
    WHERE order_month BETWEEN '2017-01-01' AND '2018-08-01'
    GROUP BY order_month
)
SELECT order_month,
       orders,
       ROUND(revenue, 2)                                         AS revenue,
       ROUND(revenue / orders, 2)                                AS aov,
       ROUND(100 * (revenue - LAG(revenue) OVER (ORDER BY order_month))
                 / LAG(revenue) OVER (ORDER BY order_month), 2)  AS revenue_mom_growth_pct,
       ROUND(100 * (orders - LAG(orders) OVER (ORDER BY order_month))
                 / LAG(orders) OVER (ORDER BY order_month), 2)   AS orders_mom_growth_pct
FROM monthly
ORDER BY order_month;

-- Q3. Running total and 3-month moving average (SUM/AVG OVER frames) ---
WITH monthly AS (
    SELECT order_month, SUM(revenue) AS revenue
    FROM vw_delivered_orders
    WHERE order_month BETWEEN '2017-01-01' AND '2018-08-01'
    GROUP BY order_month
)
SELECT order_month,
       ROUND(revenue, 2)                                                   AS revenue,
       ROUND(SUM(revenue) OVER (ORDER BY order_month
                                ROWS BETWEEN UNBOUNDED PRECEDING AND CURRENT ROW), 2) AS running_total,
       ROUND(AVG(revenue) OVER (ORDER BY order_month
                                ROWS BETWEEN 2 PRECEDING AND CURRENT ROW), 2)         AS moving_avg_3m
FROM monthly
ORDER BY order_month;

-- Q4. Year-over-year: Jan-Aug 2017 vs Jan-Aug 2018 ----------------------
SELECT YEAR(order_purchase_timestamp)       AS yr,
       COUNT(*)                             AS orders,
       ROUND(SUM(revenue), 2)               AS revenue,
       ROUND(SUM(revenue) / COUNT(*), 2)    AS aov
FROM vw_delivered_orders
WHERE MONTH(order_purchase_timestamp) BETWEEN 1 AND 8
  AND YEAR(order_purchase_timestamp) IN (2017, 2018)
GROUP BY yr
ORDER BY yr;

-- Q5. Top 10 categories by revenue, with share and RANK ----------------
WITH cat AS (
    SELECT e.category,
           COUNT(DISTINCT e.order_id) AS orders,
           SUM(e.item_revenue)        AS revenue
    FROM vw_order_items_enriched e
    JOIN orders o ON o.order_id = e.order_id
    WHERE o.order_status = 'delivered'
    GROUP BY e.category
)
SELECT RANK() OVER (ORDER BY revenue DESC)                 AS revenue_rank,
       category,
       orders,
       ROUND(revenue, 2)                                   AS revenue,
       ROUND(100 * revenue / SUM(revenue) OVER (), 2)      AS pct_of_revenue
FROM cat
ORDER BY revenue DESC
LIMIT 10;

-- Q6. Revenue by customer state with cumulative share (Pareto) ---------
WITH st AS (
    SELECT customer_state, COUNT(*) AS orders, SUM(revenue) AS revenue
    FROM vw_delivered_orders
    GROUP BY customer_state
)
SELECT customer_state,
       orders,
       ROUND(revenue, 2)                                              AS revenue,
       ROUND(revenue / orders, 2)                                     AS aov,
       ROUND(100 * revenue / SUM(revenue) OVER (), 2)                 AS pct_of_revenue,
       ROUND(100 * SUM(revenue) OVER (ORDER BY revenue DESC)
                 / SUM(revenue) OVER (), 2)                           AS cumulative_pct
FROM st
ORDER BY revenue DESC;

-- Q7. Payment method mix (delivered orders) -----------------------------
SELECT p.payment_type,
       COUNT(DISTINCT p.order_id)                               AS orders_using_type,
       ROUND(SUM(p.payment_value), 2)                           AS amount_paid,
       ROUND(100 * SUM(p.payment_value) / SUM(SUM(p.payment_value)) OVER (), 2) AS pct_of_amount,
       ROUND(AVG(p.payment_installments), 2)                    AS avg_installments
FROM order_payments p
JOIN orders o ON o.order_id = p.order_id
WHERE o.order_status = 'delivered'
GROUP BY p.payment_type
ORDER BY amount_paid DESC;

-- Q8. Best seller in each of the top 5 categories (PARTITION BY) --------
WITH seller_cat AS (
    SELECT e.category, e.seller_id, SUM(e.item_revenue) AS revenue
    FROM vw_order_items_enriched e
    JOIN orders o ON o.order_id = e.order_id
    WHERE o.order_status = 'delivered'
    GROUP BY e.category, e.seller_id
),
top_cats AS (
    SELECT category
    FROM seller_cat
    GROUP BY category
    ORDER BY SUM(revenue) DESC
    LIMIT 5
),
ranked AS (
    SELECT sc.*,
           DENSE_RANK() OVER (PARTITION BY sc.category ORDER BY sc.revenue DESC) AS seller_rank,
           100 * sc.revenue / SUM(sc.revenue) OVER (PARTITION BY sc.category)    AS pct_of_category
    FROM seller_cat sc
    JOIN top_cats tc ON tc.category = sc.category
)
SELECT category, seller_id, ROUND(revenue, 2) AS revenue, ROUND(pct_of_category, 2) AS pct_of_category
FROM ranked
WHERE seller_rank = 1
ORDER BY revenue DESC;

-- =====================================================================
-- SECTION B. CUSTOMERS & RETENTION
-- =====================================================================

-- Q9. Repeat-customer rate -----------------------------------------------
WITH cust AS (
    SELECT customer_unique_id, COUNT(*) AS orders, SUM(revenue) AS revenue
    FROM vw_delivered_orders
    GROUP BY customer_unique_id
)
SELECT COUNT(*)                                        AS customers,
       SUM(orders >= 2)                                AS repeat_customers,
       ROUND(100 * SUM(orders >= 2) / COUNT(*), 2)     AS repeat_rate_pct,
       ROUND(100 * SUM(CASE WHEN orders >= 2 THEN revenue ELSE 0 END) / SUM(revenue), 2)
                                                       AS repeat_customers_revenue_pct
FROM cust;

-- Q10. Days between a customer's 1st and 2nd order (LEAD + ROW_NUMBER) --
WITH seq AS (
    SELECT customer_unique_id,
           order_purchase_timestamp,
           ROW_NUMBER() OVER (PARTITION BY customer_unique_id ORDER BY order_purchase_timestamp) AS order_no,
           LEAD(order_purchase_timestamp) OVER (PARTITION BY customer_unique_id
                                                ORDER BY order_purchase_timestamp)              AS next_order_ts
    FROM vw_delivered_orders
)
SELECT COUNT(*)                                                    AS customers_with_2nd_order,
       ROUND(AVG(DATEDIFF(next_order_ts, order_purchase_timestamp)), 1) AS avg_days_to_2nd_order,
       SUM(DATEDIFF(next_order_ts, order_purchase_timestamp) = 0)  AS second_order_same_day
FROM seq
WHERE order_no = 1
  AND next_order_ts IS NOT NULL;

-- Q11. RFM scores with NTILE and segment sizes --------------------------
-- Reference date = day after the last delivered purchase.
-- R and M use NTILE(5). F uses fixed buckets because ~97% of customers
-- have exactly one order (NTILE would split identical values randomly).
WITH ref AS (
    SELECT DATE(MAX(order_purchase_timestamp)) + INTERVAL 1 DAY AS ref_date
    FROM vw_delivered_orders
),
base AS (
    SELECT d.customer_unique_id,
           DATEDIFF(r.ref_date, MAX(d.order_purchase_timestamp)) AS recency_days,
           COUNT(*)                                             AS frequency,
           SUM(d.revenue)                                       AS monetary
    FROM vw_delivered_orders d
    CROSS JOIN ref r
    GROUP BY d.customer_unique_id, r.ref_date
),
scored AS (
    SELECT base.*,
           NTILE(5) OVER (ORDER BY recency_days DESC, customer_unique_id) AS r_score,
           CASE WHEN frequency >= 5 THEN 5 ELSE frequency END            AS f_score,
           NTILE(5) OVER (ORDER BY monetary ASC, customer_unique_id)     AS m_score
    FROM base
),
segmented AS (
    SELECT scored.*,
           CASE
               WHEN f_score >= 2 AND r_score >= 4                  THEN 'Champions'
               WHEN f_score >= 2 AND r_score >= 2                  THEN 'Loyal Customers'
               WHEN f_score >= 2                                   THEN 'Cannot Lose Them'
               WHEN r_score >= 4 AND m_score >= 4                  THEN 'Recent High-Value'
               WHEN r_score >= 4                                   THEN 'Recent Low-Value'
               WHEN r_score = 3                                    THEN 'Need Attention'
               WHEN m_score >= 4                                   THEN 'At Risk High-Value'
               ELSE                                                     'Hibernating'
           END AS segment
    FROM scored
)
SELECT segment,
       COUNT(*)                                          AS customers,
       ROUND(100 * COUNT(*) / SUM(COUNT(*)) OVER (), 2)  AS pct_customers,
       ROUND(SUM(monetary), 2)                           AS revenue,
       ROUND(100 * SUM(monetary) / SUM(SUM(monetary)) OVER (), 2) AS pct_revenue,
       ROUND(AVG(recency_days), 1)                       AS avg_recency_days,
       ROUND(AVG(frequency), 2)                          AS avg_frequency,
       ROUND(AVG(monetary), 2)                           AS avg_monetary
FROM segmented
GROUP BY segment
ORDER BY revenue DESC;

-- Q12. Monthly cohort retention (first 6 months shown) -----------------
-- cohort_month = month of a customer's first delivered order.
-- month_number = months since that first order (0 = first month).
-- MIN() OVER (PARTITION BY ...) finds each customer's first month in one
-- pass, without joining the view back to itself (much faster).
WITH with_cohort AS (
    SELECT customer_unique_id,
           order_month,
           MIN(order_month) OVER (PARTITION BY customer_unique_id) AS cohort_month
    FROM vw_delivered_orders
),
activity AS (
    SELECT DISTINCT customer_unique_id,
           cohort_month,
           PERIOD_DIFF(DATE_FORMAT(order_month, '%Y%m'),
                       DATE_FORMAT(cohort_month, '%Y%m')) AS month_number
    FROM with_cohort
),
cohort_counts AS (
    SELECT cohort_month, month_number, COUNT(*) AS active_customers
    FROM activity
    WHERE cohort_month BETWEEN '2017-01-01' AND '2018-08-01'
    GROUP BY cohort_month, month_number
)
SELECT cohort_month,
       MAX(CASE WHEN month_number = 0 THEN active_customers END) AS cohort_size,
       ROUND(100 * MAX(CASE WHEN month_number = 1 THEN active_customers END)
                 / MAX(CASE WHEN month_number = 0 THEN active_customers END), 2) AS m1_pct,
       ROUND(100 * MAX(CASE WHEN month_number = 2 THEN active_customers END)
                 / MAX(CASE WHEN month_number = 0 THEN active_customers END), 2) AS m2_pct,
       ROUND(100 * MAX(CASE WHEN month_number = 3 THEN active_customers END)
                 / MAX(CASE WHEN month_number = 0 THEN active_customers END), 2) AS m3_pct,
       ROUND(100 * MAX(CASE WHEN month_number = 6 THEN active_customers END)
                 / MAX(CASE WHEN month_number = 0 THEN active_customers END), 2) AS m6_pct
FROM cohort_counts
GROUP BY cohort_month
ORDER BY cohort_month;

-- =====================================================================
-- SECTION C. DELIVERY PERFORMANCE & REVIEWS
-- =====================================================================

-- Q13. Overall delivery KPIs ---------------------------------------------
SELECT COUNT(*)                                   AS orders_with_delivery_date,
       ROUND(AVG(delivery_days), 2)               AS avg_delivery_days,
       ROUND(100 * AVG(is_on_time), 2)            AS on_time_pct,
       ROUND(AVG(CASE WHEN is_on_time = 0 THEN days_vs_estimate END), 2) AS avg_days_late_when_late,
       ROUND(AVG(days_vs_estimate), 2)            AS avg_days_vs_estimate
FROM vw_delivered_orders
WHERE order_delivered_customer_date IS NOT NULL;

-- Q14. Delivery performance by month --------------------------------------
SELECT order_month,
       COUNT(*)                         AS orders,
       ROUND(AVG(delivery_days), 2)     AS avg_delivery_days,
       ROUND(100 * AVG(is_on_time), 2)  AS on_time_pct,
       ROUND(AVG(review_score), 2)      AS avg_review_score
FROM vw_delivered_orders
WHERE order_delivered_customer_date IS NOT NULL
  AND order_month BETWEEN '2017-01-01' AND '2018-08-01'
GROUP BY order_month
ORDER BY order_month;

-- Q15. Delivery performance by state, ranked slowest first -------------
SELECT customer_state,
       COUNT(*)                                          AS orders,
       ROUND(AVG(delivery_days), 2)                      AS avg_delivery_days,
       ROUND(100 * AVG(is_on_time), 2)                   AS on_time_pct,
       RANK() OVER (ORDER BY AVG(delivery_days) DESC)    AS slowest_rank
FROM vw_delivered_orders
WHERE order_delivered_customer_date IS NOT NULL
GROUP BY customer_state
ORDER BY avg_delivery_days DESC;

-- Q16. Review score: on-time vs late --------------------------------------
SELECT CASE is_on_time WHEN 1 THEN 'On time' ELSE 'Late' END AS delivery_status,
       COUNT(*)                                  AS orders,
       ROUND(AVG(review_score), 2)               AS avg_review_score,
       ROUND(100 * AVG(review_score <= 2), 2)    AS pct_1_or_2_stars,
       ROUND(100 * AVG(review_score = 5), 2)     AS pct_5_stars
FROM vw_delivered_orders
WHERE order_delivered_customer_date IS NOT NULL
  AND review_score IS NOT NULL
GROUP BY is_on_time
ORDER BY delivery_status DESC;

-- Q17. Review score by how late the order was ---------------------------
SELECT CASE
           WHEN days_vs_estimate <= 0  THEN '1. On time / early'
           WHEN days_vs_estimate <= 3  THEN '2. 1-3 days late'
           WHEN days_vs_estimate <= 7  THEN '3. 4-7 days late'
           WHEN days_vs_estimate <= 14 THEN '4. 8-14 days late'
           ELSE                             '5. 15+ days late'
       END                               AS lateness_bucket,
       COUNT(*)                          AS orders,
       ROUND(AVG(review_score), 2)       AS avg_review_score
FROM vw_delivered_orders
WHERE order_delivered_customer_date IS NOT NULL
  AND review_score IS NOT NULL
GROUP BY lateness_bucket
ORDER BY lateness_bucket;

-- Q18. Review score distribution (delivered orders, one review/order) --
SELECT review_score,
       COUNT(*)                                          AS orders,
       ROUND(100 * COUNT(*) / SUM(COUNT(*)) OVER (), 2)  AS pct
FROM vw_delivered_orders
WHERE review_score IS NOT NULL
GROUP BY review_score
ORDER BY review_score;

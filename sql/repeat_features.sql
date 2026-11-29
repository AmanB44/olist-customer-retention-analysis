-- ============================================================
-- Customer-level features from the first delivered order
-- ============================================================
-- Purpose : Build one modelling row per eligible customer with first-order delivery,
--           review, category, spend, freight and period, plus a repeat flag.
-- Grain   : One row per customer_unique_id.
-- Rules   : - Delivered orders with a recorded delivery date only.
--           - Only customers whose first order is at least 180 days before the latest
--             delivered purchase, so everyone has time to come back.
--           - repeated = 1 for any later order more than 1 day after the first.
--           - delivery_days = purchase to delivery. days_vs_estimate = actual minus
--             estimated delivery date (positive = late, negative = early).
--           - first_quarter is the calendar quarter of the first purchase.
--           - Every feature comes from the first order only, so nothing from later
--             orders leaks into the model.
-- Caveats : - The category is the single highest-spend category, even if the basket
--             has several.
--           - review_score is NULL when the first order has no review.
-- ============================================================
WITH ranked_purchases AS (
    -- Each customer's delivered orders in order of purchase
    SELECT c.customer_unique_id, c.customer_state, o.order_id,
           o.order_purchase_timestamp,
           o.order_delivered_customer_date,
           o.order_estimated_delivery_date,
           ROW_NUMBER() OVER (
               PARTITION BY c.customer_unique_id
               ORDER BY o.order_purchase_timestamp, o.order_id) AS purchase_number
    FROM orders o
    JOIN customers c ON o.customer_id = c.customer_id
    WHERE o.order_status = 'delivered'
      AND o.order_delivered_customer_date IS NOT NULL
),

cutoff AS (
    -- Last first-order date that still leaves 180 days of follow-up
    SELECT DATE(MAX(order_purchase_timestamp), '-180 days') AS d
    FROM orders WHERE order_status = 'delivered'
),

order_cat AS (
    -- One category per order: the highest-spend one
    SELECT order_id, category FROM (
        SELECT oi.order_id,
               COALESCE(t.product_category_name_english, 'unknown') AS category,
               ROW_NUMBER() OVER (PARTITION BY oi.order_id
                                  ORDER BY SUM(oi.price) DESC, p.product_category_name) AS rn
        FROM order_items oi
        JOIN products p ON oi.product_id = p.product_id
        LEFT JOIN product_category_name_translation t
               ON t.product_category_name = p.product_category_name
        GROUP BY oi.order_id, p.product_category_name)
    WHERE rn = 1
),

order_money AS (
    -- Item price and freight per order (one row per order, not per item)
    SELECT order_id, SUM(price) AS price, SUM(freight_value) AS freight
    FROM order_items GROUP BY order_id
),

first_reviews AS (
    -- One review per order: some orders have several, so keep the latest
    SELECT order_id, review_score FROM (
        SELECT order_id, review_score,
               ROW_NUMBER() OVER (PARTITION BY order_id
                                  ORDER BY review_answer_timestamp DESC, review_id) AS rn
        FROM order_reviews)
    WHERE rn = 1
),

repeaters AS (
    -- Customers with a later order more than 1 day after their first
    SELECT DISTINCT a.customer_unique_id
    FROM ranked_purchases a
    JOIN ranked_purchases b
      ON a.customer_unique_id = b.customer_unique_id
     AND a.purchase_number = 1 AND b.purchase_number >= 2
    WHERE JULIANDAY(b.order_purchase_timestamp)
        - JULIANDAY(a.order_purchase_timestamp) > 1
)

-- First order of each eligible customer, with its features and the repeat flag
SELECT
    fo.customer_unique_id,
    fo.customer_state,
    JULIANDAY(fo.order_delivered_customer_date)
        - JULIANDAY(fo.order_purchase_timestamp)             AS delivery_days,
    JULIANDAY(DATE(fo.order_delivered_customer_date))
        - JULIANDAY(DATE(fo.order_estimated_delivery_date))  AS days_vs_estimate,
    fr.review_score,
    oc.category,
    om.price,
    om.freight,
    STRFTIME('%Y', fo.order_purchase_timestamp) || '-Q' ||
        ((CAST(STRFTIME('%m', fo.order_purchase_timestamp) AS INTEGER) - 1) / 3 + 1)
                                                             AS first_quarter,
    CASE WHEN r.customer_unique_id IS NOT NULL THEN 1 ELSE 0 END AS repeated
FROM ranked_purchases fo
LEFT JOIN first_reviews fr ON fo.order_id = fr.order_id
LEFT JOIN order_cat oc     ON fo.order_id = oc.order_id
LEFT JOIN order_money om   ON fo.order_id = om.order_id
LEFT JOIN repeaters r      ON fo.customer_unique_id = r.customer_unique_id
WHERE fo.purchase_number = 1
  AND fo.order_purchase_timestamp < (SELECT d FROM cutoff);

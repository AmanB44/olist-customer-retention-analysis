-- ============================================================
-- Create seller_order_facts view
-- ============================================================
-- Purpose : A reusable order-level dataset for seller performance analysis.
-- Grain   : One row per order and category. An order with several categories
--           appears once for each, so count DISTINCT order_id when counting orders.
-- Creates : View seller_order_facts
-- Used by : state_delivery.sql, top_10_sellers.sql, top_10_sellers_vs_everyone.sql.
-- Rules   : - Single-seller orders only. Delivery date and review describe the whole
--             order, so they cannot be fairly assigned to one seller when several are involved.
--           - Delivered orders with a recorded delivery date only.
--           - delivery_days = purchase to delivery.
--           - is_late = 1 when the delivery date is after the estimated date.
--           - low_review = 1 for scores 1-2, 0 for 3-5, NULL when there is no review,
--             so AVG(low_review) ignores orders without a review.
--           - price is the item spend in that category, so an order is not double counted.
--           - If an order has several reviews, the latest one is used.
-- ============================================================
CREATE VIEW seller_order_facts AS
WITH single_seller_orders AS (
    -- Orders with exactly one seller (MIN just picks that seller)
    SELECT order_id, MIN(seller_id) AS seller_id
    FROM order_items
    GROUP BY order_id
    HAVING COUNT(DISTINCT seller_id) = 1
),
latest_review AS (
    -- One review per order: the latest answer
    SELECT order_id, review_score FROM (
        SELECT order_id, review_score,
               ROW_NUMBER() OVER (
                   PARTITION BY order_id
                   ORDER BY review_answer_timestamp DESC, review_id) AS rn
        FROM order_reviews)
    WHERE rn = 1
),
order_category AS (
    -- Item spend per order and category
    SELECT oi.order_id,
           COALESCE(t.product_category_name_english, 'unknown') AS category,
           SUM(oi.price) AS price
    FROM order_items oi
    JOIN products p ON oi.product_id = p.product_id
    LEFT JOIN product_category_name_translation t
           ON t.product_category_name = p.product_category_name
    GROUP BY oi.order_id, category
)
SELECT
    ss.seller_id,
    oc.category,
    o.order_id,
    JULIANDAY(o.order_delivered_customer_date)
        - JULIANDAY(o.order_purchase_timestamp) AS delivery_days,
    CASE WHEN JULIANDAY(DATE(o.order_delivered_customer_date))
              > JULIANDAY(DATE(o.order_estimated_delivery_date))
         THEN 1 ELSE 0 END AS is_late,
    lr.review_score,
    CASE WHEN lr.review_score IS NULL THEN NULL
         WHEN lr.review_score <= 2    THEN 1
         ELSE 0 END AS low_review,
    oc.price
FROM single_seller_orders ss
JOIN orders o         ON o.order_id  = ss.order_id
JOIN order_category oc ON oc.order_id = ss.order_id
LEFT JOIN latest_review lr ON lr.order_id = ss.order_id
WHERE o.order_status = 'delivered'
  AND o.order_delivered_customer_date IS NOT NULL;

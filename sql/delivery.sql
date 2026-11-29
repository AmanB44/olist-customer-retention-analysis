-- ============================================================
-- Repeat rate by first-order delivery experience
-- ============================================================
-- Purpose : Show how repeat purchasing varies with first-order delivery time, delivery
--           against the estimate, and review score.
-- Grain   : One row per dimension and bucket (plus one 'overall' row).
-- Rules   : - Delivered orders with a recorded delivery date only.
--           - Only customers whose first order is at least 180 days before the latest
--             delivered purchase, so everyone has time to come back.
--           - Repeat = any later order more than 1 day after the first order.
--           - Bucket labels start with a number so that they sort in the right order.
-- Caveats : - Customers without a review are left out of the review-score rows only.
--           - These are associations in the observed data, not proof that delivery or
--             reviews cause repeat buying. Late orders are also slow orders.
-- ============================================================
WITH ranked_purchases AS (
    -- Each customer's delivered orders in order of purchase
    SELECT
        c.customer_unique_id,
        o.order_id,
        o.order_purchase_timestamp,
        o.order_delivered_customer_date,
        o.order_estimated_delivery_date,
        ROW_NUMBER() OVER (
            PARTITION BY c.customer_unique_id
            ORDER BY o.order_purchase_timestamp, o.order_id
        ) AS purchase_number
    FROM orders o
    JOIN customers c ON o.customer_id = c.customer_id
    WHERE o.order_status = 'delivered'
      AND o.order_delivered_customer_date IS NOT NULL
),
cutoff AS (
    -- Last first-order date that still leaves 180 days of follow-up
    SELECT DATE(MAX(order_purchase_timestamp), '-180 days') AS d
    FROM orders
    WHERE order_status = 'delivered'
),
first_orders AS (
    -- First order with its delivery time and days vs. estimate (positive = late)
    SELECT
        customer_unique_id,
        order_id,
        order_purchase_timestamp,
        JULIANDAY(order_delivered_customer_date)
            - JULIANDAY(order_purchase_timestamp)              AS delivery_days,
        JULIANDAY(DATE(order_delivered_customer_date))
            - JULIANDAY(DATE(order_estimated_delivery_date))   AS days_vs_estimate
    FROM ranked_purchases
    WHERE purchase_number = 1
),
first_reviews AS (
    -- One review per order: some orders have several, so keep the latest
    SELECT order_id, review_score
    FROM (
        SELECT order_id, review_score,
               ROW_NUMBER() OVER (
                   PARTITION BY order_id
                   ORDER BY review_answer_timestamp DESC, review_id
               ) AS rn
        FROM order_reviews
    )
    WHERE rn = 1
),
repeaters AS (
    -- Customers with a later order more than 1 day after their first
    SELECT DISTINCT a.customer_unique_id
    FROM ranked_purchases a
    JOIN ranked_purchases b
      ON  a.customer_unique_id = b.customer_unique_id
      AND a.purchase_number = 1
      AND b.purchase_number >= 2
    WHERE JULIANDAY(b.order_purchase_timestamp)
        - JULIANDAY(a.order_purchase_timestamp) > 1
),
base AS (
    -- One row per eligible customer: buckets, first-order review and repeat flag
    SELECT
        fo.customer_unique_id,
        CASE WHEN fo.delivery_days < 7  THEN '1: under 7 days'
             WHEN fo.delivery_days < 14 THEN '2: 7-14 days'
             WHEN fo.delivery_days < 21 THEN '3: 14-21 days'
             ELSE '4: 21+ days' END AS delivery_bucket,
        CASE WHEN fo.days_vs_estimate <= -7 THEN '1: 7+ days early'
             WHEN fo.days_vs_estimate <= 0  THEN '2: on time (up to 7 days early)'
             WHEN fo.days_vs_estimate <= 7  THEN '3: up to 7 days late'
             ELSE '4: 7+ days late' END AS estimate_bucket,
        fr.review_score,
        CASE WHEN r.customer_unique_id IS NOT NULL THEN 1 ELSE 0 END AS repeated
    FROM first_orders fo
    LEFT JOIN first_reviews fr ON fo.order_id = fr.order_id
    LEFT JOIN repeaters r      ON fo.customer_unique_id = r.customer_unique_id
    WHERE fo.order_purchase_timestamp < (SELECT d FROM cutoff)
)

-- Repeat rate overall, then by delivery time, delivery vs. estimate, and review score
SELECT 
    'overall' AS dimension, 
    'all customers' AS bucket,
     COUNT(*) AS customers, 
     SUM(repeated) AS repeat_customers,
     ROUND(100.0 * SUM(repeated) / COUNT(*), 2) AS repeat_rate_pct
FROM base
UNION ALL
SELECT 
    'delivery_time', delivery_bucket,
     COUNT(*), SUM(repeated), 
     ROUND(100.0 * SUM(repeated) / COUNT(*), 2)
FROM base GROUP BY delivery_bucket
UNION ALL
SELECT
    'vs_estimate', estimate_bucket,
     COUNT(*), SUM(repeated), ROUND(100.0 * SUM(repeated) / COUNT(*), 2)
FROM base GROUP BY estimate_bucket
UNION ALL
SELECT 
    'review_score', CAST(review_score AS TEXT),
     COUNT(*), SUM(repeated), ROUND(100.0 * SUM(repeated) / COUNT(*), 2)
FROM base WHERE review_score IS NOT NULL GROUP BY review_score
ORDER BY dimension, bucket;

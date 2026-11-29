-- ============================================================
-- Repeat purchase and category loyalty by first-purchase category
-- ============================================================
-- Purpose : Compare repeat-purchase rates across customers' first-order categories,
--           and whether the first repeat order is in the same category.
-- Grain   : One row per first-order category with at least 30 repeat customers.
-- Rules   : - Customer = customer_unique_id.
--           - Delivered orders with a recorded delivery date only.
--           - Repeat = any later order more than 1 day after the first order.
--           - Only customers whose first order is at least 180 days before the latest
--             delivered purchase, so everyone has time to come back.
--           - Each order has one category: the one with the highest item spend
--             (ties broken by category name).
--           - Stayed = the first repeat order is in the same category as the first order.
-- Output  : repeat_rate_pct, repeat_index (vs. the overall rate), stay_rate_pct, and
--           chance_baseline_pct (the category's share of all first repeat orders).
-- Caveats : - A basket with several categories is reduced to its dominant category.
--           - Descriptive associations, not causal effects.
--           - Products without an English category name are labelled 'unknown'.
-- ============================================================
WITH ranked_purchases AS (
    -- Each customer's delivered orders in order of purchase
    SELECT
        c.customer_unique_id,
        o.order_id,
        o.order_purchase_timestamp,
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

order_cat AS (
    -- One category per order: the highest-spend one
    SELECT order_id, category
    FROM (
        SELECT
            oi.order_id,
            COALESCE(t.product_category_name_english, 'unknown') AS category,
            ROW_NUMBER() OVER (
                PARTITION BY oi.order_id
                ORDER BY SUM(oi.price) DESC, p.product_category_name
            ) AS rn
        FROM order_items oi
        JOIN products p ON oi.product_id = p.product_id
        LEFT JOIN product_category_name_translation t
               ON t.product_category_name = p.product_category_name
        GROUP BY oi.order_id, p.product_category_name
    )
    WHERE rn = 1
),

first_orders AS (
    -- Eligible customers (enough follow-up time) and their first-order category
    SELECT
        rp.customer_unique_id,
        rp.order_purchase_timestamp,
        COALESCE(oc.category, 'unknown') AS first_cat
    FROM ranked_purchases rp
    LEFT JOIN order_cat oc ON oc.order_id = rp.order_id
    WHERE rp.purchase_number = 1
      AND rp.order_purchase_timestamp < (SELECT d FROM cutoff)
),

next_orders AS (
    -- Each customer's first order placed more than 1 day after their first
    SELECT customer_unique_id, next_cat
    FROM (
        SELECT
            f.customer_unique_id,
            COALESCE(oc.category, 'unknown') AS next_cat,
            ROW_NUMBER() OVER (
                PARTITION BY f.customer_unique_id
                ORDER BY b.order_purchase_timestamp, b.order_id
            ) AS rn
        FROM first_orders f
        JOIN ranked_purchases b
          ON  b.customer_unique_id = f.customer_unique_id
          AND b.purchase_number >= 2
        LEFT JOIN order_cat oc ON oc.order_id = b.order_id
        WHERE JULIANDAY(b.order_purchase_timestamp)
            - JULIANDAY(f.order_purchase_timestamp) > 1
    )
    WHERE rn = 1
),

customer_outcomes AS (
    -- One row per eligible customer with repeat and same-category flags
    SELECT
        f.customer_unique_id,
        f.first_cat,
        n.next_cat,
        CASE WHEN n.customer_unique_id IS NOT NULL THEN 1 ELSE 0 END AS repeated,
        CASE WHEN n.next_cat = f.first_cat THEN 1 ELSE 0 END          AS stayed
    FROM first_orders f
    LEFT JOIN next_orders n ON n.customer_unique_id = f.customer_unique_id
),

overall AS (
    -- Repeat rate across all eligible customers
    SELECT COUNT(*) AS customers, SUM(repeated) AS repeaters
    FROM customer_outcomes
),

next_cat_totals AS (
    -- Chance baseline: how often each category is the first repeat order
    SELECT next_cat AS category, COUNT(*) AS n_next
    FROM customer_outcomes
    WHERE repeated = 1
    GROUP BY next_cat
)

SELECT
    c.first_cat                                                     AS product_category,
    COUNT(*)                                                        AS first_order_customers,
    SUM(c.repeated)                                                 AS repeat_customers,
    ROUND(100.0 * SUM(c.repeated) / COUNT(*), 2)                    AS repeat_rate_pct,
    ROUND(100.0 * o.repeaters / o.customers, 2)                     AS overall_repeat_rate_pct,
    ROUND((1.0 * SUM(c.repeated) / COUNT(*))
          / (1.0 * o.repeaters / o.customers), 2)                   AS repeat_index,
    SUM(c.stayed)                                                   AS stayed_in_category,
    ROUND(100.0 * SUM(c.stayed) / SUM(c.repeated), 1)               AS stay_rate_pct,
    ROUND(100.0 * COALESCE(t.n_next, 0) / o.repeaters, 1)           AS chance_baseline_pct
FROM customer_outcomes c
CROSS JOIN overall o
LEFT JOIN next_cat_totals t ON t.category = c.first_cat
GROUP BY c.first_cat
HAVING SUM(c.repeated) >= 30         -- ignore categories with too few repeaters
ORDER BY repeat_rate_pct DESC;

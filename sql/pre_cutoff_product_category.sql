-- ============================================================
-- Category supply before the 180-day cutoff (sensitivity check)
-- ============================================================
-- Purpose : Repeat the category supply summary using only orders before the 180-day
--           cutoff, to check that supply conclusions do not depend on the latest months.
-- Grain   : One row per product category.
-- Rules   : - Delivered orders purchased before the cutoff only (the cutoff is 180 days
--             before the latest delivered purchase, the same window used for repeat rates).
--           - orders = distinct orders containing the category; sellers = distinct sellers.
--           - revenue = sum of item prices, excluding freight.
-- Caveats : - LEFT JOIN keeps products without an English category name, labelled 'unknown'.
--           - An order with several categories counts in each of them.
-- ============================================================
WITH cutoff AS (
    -- Last purchase date included
    SELECT DATE(MAX(order_purchase_timestamp), '-180 days') AS d
    FROM orders WHERE order_status = 'delivered'
)
SELECT COALESCE(t.product_category_name_english, 'unknown') AS product_category,
       COUNT(DISTINCT oi.order_id)  AS orders,
       COUNT(DISTINCT oi.seller_id) AS sellers,
       SUM(oi.price)                AS revenue
FROM order_items oi
JOIN orders o   ON o.order_id = oi.order_id
JOIN products p ON p.product_id = oi.product_id
LEFT JOIN product_category_name_translation t
       ON t.product_category_name = p.product_category_name
WHERE o.order_status = 'delivered'
  AND o.order_purchase_timestamp < (SELECT d FROM cutoff)
GROUP BY product_category;

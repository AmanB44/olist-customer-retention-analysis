-- ============================================================
-- Orders, sellers and revenue by product category
-- ============================================================
-- Purpose : Summarise category demand and seller coverage.
-- Grain   : One row per product category.
-- Rules   : - Delivered orders only.
--           - orders = distinct orders containing the category; sellers = distinct
--             sellers with items in it; revenue = sum of item prices (excluding freight).
-- Caveats : - LEFT JOIN keeps products without an English category name, labelled 'unknown'.
--           - An order with several categories counts in each, so category order totals
--             add up to more than the number of orders.
-- ============================================================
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
GROUP BY product_category;

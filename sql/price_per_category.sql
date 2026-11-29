-- ============================================================
-- Items sold, revenue and average item price by category
-- ============================================================
-- Purpose : Compare sales volume, product revenue and average item price across categories.
-- Grain   : One row per product category.
-- Rules   : - Items in delivered orders only.
--           - items_sold counts item rows, revenue sums item prices (excluding freight),
--             average_price is the mean item price.
-- Caveats : INNER JOIN to the translation table, so products without an English category
--           name are excluded. Sorted from highest to lowest average price.
-- ============================================================
SELECT
    c.product_category_name_english AS product_category,
    COUNT(*) AS items_sold,
    SUM(i.price) AS revenue,
    AVG(i.price) AS average_price
FROM order_items i
JOIN orders o ON i.order_id = o.order_id
JOIN products p ON i.product_id = p.product_id
JOIN product_category_name_translation c ON p.product_category_name = c.product_category_name
WHERE o.order_status = 'delivered'
GROUP BY product_category
ORDER BY average_price DESC;

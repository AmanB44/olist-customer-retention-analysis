-- ============================================================
-- Seller concentration by product category
-- ============================================================
-- Purpose : Show how much of each category's orders are handled by its
--           3 and 10 largest sellers.
-- Grain   : One row per product category.
-- Rules   : Delivered orders only. Each seller's orders are counted once per category.
-- Caveats : - INNER JOIN to the translation table, so products without an English
--             category name are excluded.
--           - An order with items from several sellers counts once for each seller,
--             so 'orders' can slightly exceed the number of distinct orders.
--           - Tiny categories are dominated by a few sellers by construction; filter
--             on 'sellers' (for example 50 or more) before comparing categories.
-- ============================================================
WITH seller_cat AS (
    -- Distinct orders for each seller and category
    SELECT t.product_category_name_english AS category,
           oi.seller_id,
           COUNT(DISTINCT oi.order_id) AS orders
    FROM order_items oi
    JOIN products p ON oi.product_id = p.product_id
    JOIN product_category_name_translation t
      ON p.product_category_name = t.product_category_name
    JOIN orders o ON oi.order_id = o.order_id
    WHERE o.order_status = 'delivered'
    GROUP BY category, oi.seller_id
),
ranked AS (
    -- Rank sellers within each category and total the category's orders
    SELECT category, seller_id, orders,
           ROW_NUMBER() OVER (PARTITION BY category ORDER BY orders DESC) AS rnk,
           SUM(orders) OVER (PARTITION BY category) AS cat_orders
    FROM seller_cat
)
-- Share of the category's orders handled by the top 3 and top 10 sellers
SELECT category,
       COUNT(*) AS sellers,
       MAX(cat_orders) AS orders,
       ROUND(100.0 * SUM(CASE WHEN rnk <= 3  THEN orders END) / MAX(cat_orders), 1) AS top3_share_pct,
       ROUND(100.0 * SUM(CASE WHEN rnk <= 10 THEN orders END) / MAX(cat_orders), 1) AS top10_share_pct
FROM ranked
GROUP BY category
ORDER BY top3_share_pct DESC;

-- ============================================================
-- Seller volume, revenue and freight by seller state
-- ============================================================
-- Purpose : Summarise delivered order volume, item revenue and freight by seller state.
-- Grain   : One row per seller_state.
-- Rules   : - Delivered orders only.
--           - order_count counts each seller's distinct orders; price is the sum of item
--             prices; freight_value is summed separately.
--           - orders_per_seller = state orders / sellers with at least one delivered order.
--           - price_per_order and freight_per_order = state totals / state orders.
-- Caveats : - An order with several sellers counts once for each seller.
--           - These are state aggregates and do not adjust for differences in seller mix.
-- ============================================================
WITH seller_orders AS (
    -- Orders, item revenue and freight per seller
    SELECT
        i.seller_id,
        COUNT(DISTINCT o.order_id) AS order_count,
        SUM(i.price)               AS price,
        SUM(i.freight_value)       AS freight_value
    FROM orders o
    JOIN order_items i ON o.order_id = i.order_id
    WHERE o.order_status = 'delivered'
    GROUP BY i.seller_id
)
-- Roll seller figures up to seller state
SELECT
    s.seller_state,
    COUNT(*)                                        AS seller_count,
    SUM(so.order_count)                             AS order_count,
    ROUND(1.0 * SUM(so.order_count) / COUNT(*), 1)  AS orders_per_seller,
    SUM(so.price)                                   AS total_price,
    ROUND(SUM(so.price) / SUM(so.order_count), 1)   AS price_per_order,
    SUM(so.freight_value)                           AS total_freight,
    ROUND(SUM(so.freight_value) / SUM(so.order_count), 1) AS freight_per_order
FROM seller_orders so
JOIN sellers s ON so.seller_id = s.seller_id
GROUP BY s.seller_state
ORDER BY s.seller_state;

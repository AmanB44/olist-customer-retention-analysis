-- ============================================================
-- Customers, orders, spend and freight by customer state
-- ============================================================
-- Purpose : Summarise delivered orders, item spend and freight by customer state.
-- Grain   : One row per customer_state.
-- Rules   : - Delivered orders only.
--           - price is the sum of item prices; freight_value is reported separately.
--           - A customer who appears in more than one state (customers get a new
--             customer_id per order) is assigned the alphabetically last state,
--             so each customer is counted once.
-- Caveats : Customers whose delivered orders have no item rows are not counted.
-- ============================================================
WITH customer_orders AS (
    -- One row per customer_unique_id, with a single state
    SELECT
        MAX(c.customer_state)      AS customer_state,
        COUNT(DISTINCT o.order_id) AS order_count,
        SUM(i.price)               AS price,
        SUM(i.freight_value)       AS freight_value
    FROM orders o
    JOIN order_items i ON o.order_id = i.order_id
    JOIN customers c ON o.customer_id = c.customer_id
    WHERE o.order_status = 'delivered'
    GROUP BY c.customer_unique_id
)
-- Roll the customer-level figures up to state
SELECT
    customer_state,
    COUNT(*)                                        AS customer_count,
    SUM(order_count)                                AS order_count,
    ROUND(1.0 * SUM(order_count) / COUNT(*), 5)     AS orders_per_customer,
    ROUND(SUM(price), 2)                            AS total_price,
    ROUND(SUM(price) / SUM(order_count), 1)         AS price_per_order,
    SUM(freight_value)                              AS total_freight,
    ROUND(SUM(freight_value) / SUM(order_count), 1) AS freight_per_order
FROM customer_orders co
GROUP BY customer_state
ORDER BY customer_state;

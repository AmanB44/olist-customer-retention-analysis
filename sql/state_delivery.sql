-- ============================================================
-- Delivery and review experience by customer state
-- ============================================================
-- Purpose : Compare delivery time, lateness, reviews and local-seller share across
--           customer states.
-- Grain   : One row per customer_state.
-- Requires: View seller_order_facts (seller_order_facts.sql).
-- Rules   : - same_state_pct = share of orders where seller and customer states match.
--           - avg_delivery_days = average purchase-to-delivery time.
--           - late_rate_pct = share delivered after the estimated date.
--           - low_review_pct = share with a 1-2 star review (orders without a review
--             are ignored by AVG, so they are not in the denominator).
-- Caveats : - Single-seller delivered orders only (inherited from the view).
--           - States with few orders are noisy; the dashboard hides states under 500.
-- ============================================================
WITH per_order AS (
    -- One row per order: the view repeats an order once for each of its categories
    SELECT DISTINCT order_id, seller_id, delivery_days, is_late, review_score, low_review
    FROM seller_order_facts
)
SELECT c.customer_state,
       COUNT(*)                                                    AS orders,
       ROUND(100.0 * AVG(s.seller_state = c.customer_state), 1)    AS same_state_pct,
       ROUND(AVG(p.delivery_days), 1)                              AS avg_delivery_days,
       ROUND(100.0 * AVG(p.is_late), 1)                            AS late_rate_pct,
       ROUND(100.0 * AVG(p.low_review), 1)                         AS low_review_pct
FROM per_order p
JOIN orders o    ON o.order_id    = p.order_id
JOIN customers c ON c.customer_id = o.customer_id
JOIN sellers s   ON s.seller_id   = p.seller_id
GROUP BY c.customer_state
ORDER BY orders DESC;

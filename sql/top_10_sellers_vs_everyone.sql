-- ============================================================
-- Top 10 sellers vs. all other sellers, by category
-- ============================================================
-- Purpose : Compare delivery and review outcomes for the 10 biggest sellers with the
--           rest of the sellers in watches_gifts and bed_bath_table.
-- Grain   : One row per category and tier ('top 10 sellers' / 'all other sellers').
-- Requires: View seller_order_facts (seller_order_facts.sql).
-- Rules   : Sellers are ranked by orders within each category; ranks 1-10 are the
--           top tier. AVG(low_review) ignores orders without a review.
-- Caveats : - Descriptive only: it does not control for seller size, location or
--             product mix.
--           - Single-seller delivered orders only, at order-and-category grain.
--           - The two categories are hard-coded; edit the IN list to use others.
-- ============================================================
WITH seller_category AS (
    -- Orders per seller and category
    SELECT seller_id, category, COUNT(*) AS orders
    FROM seller_order_facts
    GROUP BY seller_id, category
),
ranked AS (
    -- Rank sellers by orders within each category
    SELECT seller_id, category,
           ROW_NUMBER() OVER (PARTITION BY category ORDER BY orders DESC) AS rnk
    FROM seller_category
)
SELECT
    f.category,
    CASE WHEN r.rnk <= 10 THEN 'top 10 sellers' ELSE 'all other sellers' END AS tier,
    COUNT(*)                                AS orders,
    COUNT(DISTINCT f.seller_id)             AS sellers,
    ROUND(AVG(f.delivery_days), 1)          AS avg_delivery_days,
    ROUND(100.0 * AVG(f.is_late), 1)        AS late_rate_pct,
    ROUND(AVG(f.review_score), 2)           AS avg_review,
    ROUND(100.0 * AVG(f.low_review), 1)     AS low_review_pct
FROM seller_order_facts f
JOIN ranked r ON r.seller_id = f.seller_id AND r.category = f.category
WHERE f.category IN ('watches_gifts', 'bed_bath_table')
GROUP BY f.category, tier
ORDER BY f.category, tier;

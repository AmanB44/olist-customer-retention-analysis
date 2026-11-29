-- ============================================================
-- Top 10 sellers in watches_gifts and bed_bath_table
-- ============================================================
-- Purpose : Rank the biggest sellers in the two categories of interest and report
--           their delivery and review performance.
-- Grain   : One row per seller and category (top 10 in each category).
-- Requires: View seller_order_facts (seller_order_facts.sql).
-- Rules   : - Sellers are ranked by number of orders within each category.
--           - late_rate_pct = share delivered late; low_review_pct = share with a
--             1-2 star review.
-- Caveats : - Single-seller delivered orders only, at order-and-category grain.
--           - Seller IDs are anonymised hashes: refer to sellers by rank when publishing.
--           - The two categories are hard-coded; edit the IN list to use others.
-- ============================================================
WITH seller_category AS (
    -- Performance for each seller within the two categories
    SELECT f.seller_id, f.category,
           COUNT(*)                            AS orders,
           ROUND(AVG(f.delivery_days), 1)      AS avg_delivery_days,
           ROUND(100.0 * AVG(f.is_late), 1)    AS late_rate_pct,
           ROUND(AVG(f.review_score), 2)       AS avg_review,
           ROUND(100.0 * AVG(f.low_review), 1) AS low_review_pct,
           ROUND(SUM(f.price), 0)              AS revenue
    FROM seller_order_facts f
    WHERE f.category IN ('watches_gifts', 'bed_bath_table')
    GROUP BY f.seller_id, f.category
),
ranked AS (
    -- Add the seller's state and rank sellers by orders within each category
    SELECT sc.*, s.seller_state,
           ROW_NUMBER() OVER (PARTITION BY sc.category ORDER BY sc.orders DESC) AS seller_rank
    FROM seller_category sc
    JOIN sellers s ON s.seller_id = sc.seller_id
)
SELECT * 
FROM ranked 
WHERE seller_rank <= 10 
ORDER BY category, seller_rank;

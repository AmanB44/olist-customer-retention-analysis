-- ============================================================
-- Category penetration by RFM segment (first pass)
-- ============================================================
-- Purpose : Compare which categories High, Medium and Low Value customers buy.
-- Grain   : One row per RFM segment and product category.
-- Requires: Tables rfm (create_rfm.sql) and product_category_rfm
--           (create_product_category_rfm.sql).
-- Rules   : penetration_pct = share of the segment's customers who bought in the category.
-- Caveats : - A customer can buy in several categories, so penetration does not sum to
--             100% across categories.
--           - This is the confounded first pass: High Value customers are mostly recent
--             buyers, so the comparison mixes spending with timing. See
--             customer_spend_segment.sql for the recency-controlled version.
--           - The averages come from product_category_rfm, so they are category-level
--             metrics. This shows overlap, not that a category makes a customer high value.
-- ============================================================
WITH category_summary AS (
    -- Customers and category-level averages for each segment and category
    SELECT
        r.rfm_segment,
        p.product_category_name,
        AVG(p.recency_days) AS avg_recency,
        AVG(p.monetary) AS avg_monetary,
        AVG(p.frequency) AS avg_frequency,
        COUNT(DISTINCT p.customer_unique_id) AS customers
    FROM product_category_rfm p
    JOIN rfm r
        ON p.customer_unique_id = r.customer_unique_id
    GROUP BY
        r.rfm_segment,
        p.product_category_name
),
segment_totals AS (
    -- Size of each segment, the denominator for penetration
    SELECT
        rfm_segment,
        COUNT(DISTINCT customer_unique_id) AS segment_customers
    FROM rfm
    GROUP BY rfm_segment
)
SELECT
    cs.*,
    ROUND(
        100.0 * cs.customers / st.segment_customers,
        2
    ) AS penetration_pct
FROM category_summary cs
JOIN segment_totals st
    ON cs.rfm_segment = st.rfm_segment
ORDER BY
    cs.rfm_segment,
    cs.customers DESC;

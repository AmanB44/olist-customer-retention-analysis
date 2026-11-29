-- ============================================================
-- Category penetration by spend, holding recency constant
-- ============================================================
-- Purpose : Compare the categories bought by top and low spenders among recent customers.
-- Grain   : One row per spend segment and product category.
-- Requires: Tables rfm (create_rfm.sql) and product_category_rfm
--           (create_product_category_rfm.sql).
-- Rules   : - Only customers with recency_score = 4 (the most recent quartile).
--           - 'Top spend' = monetary_score 4. 'Low spend' = monetary_score 1 or 2.
--             Customers with monetary_score 3 are excluded.
--           - penetration_pct = share of the spend segment's customers who bought in
--             the category.
-- Caveats : Customers can buy in several categories, so penetration does not sum to
--           100% across categories. Pricier categories over-index among top spenders
--           partly because of what they cost.
-- ============================================================
WITH seg AS (
    -- Recent customers split into top and low spend
    SELECT customer_unique_id,
           CASE WHEN monetary_score = 4 THEN 'Top spend'
                ELSE 'Low spend' END AS spend_segment
    FROM rfm
    WHERE recency_score = 4
      AND monetary_score IN (1, 2, 4)
),
category_summary AS (
    -- Customers in each category and spend segment
    SELECT s.spend_segment,
           p.product_category_name,
           COUNT(DISTINCT p.customer_unique_id) AS customers
    FROM product_category_rfm p
    JOIN seg s ON p.customer_unique_id = s.customer_unique_id
    GROUP BY s.spend_segment, p.product_category_name
),
segment_totals AS (
    -- Size of each spend segment, the denominator for penetration
    SELECT spend_segment, COUNT(*) AS segment_customers
    FROM seg GROUP BY spend_segment
)
SELECT cs.*,
       ROUND(100.0 * cs.customers / st.segment_customers, 2) AS penetration_pct
FROM category_summary cs
JOIN segment_totals st ON cs.spend_segment = st.spend_segment
ORDER BY cs.spend_segment, cs.customers DESC;

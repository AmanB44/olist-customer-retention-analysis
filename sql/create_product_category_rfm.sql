-- ============================================================
-- Create product_category_rfm table (RFM per customer and category)
-- ============================================================
-- Purpose : Build category-level RFM metrics for each customer.
-- Grain   : One row per customer_unique_id and product category.
-- Creates : Table product_category_rfm.
-- Used by : customer_segment_categories.sql and customer_spend_segment.sql.
-- Rules   : - Delivered orders only.
--           - Monetary = sum of item prices (oi.price), excluding freight, in that category.
--           - Recency is measured from the latest delivered purchase in the data.
--           - Recency score: NTILE(4), 4 = most recent purchase.
--           - Frequency score: fixed bands, 1 order = 1, 2 = 2, 3 = 3, 4 or more = 4.
--           - Monetary score: NTILE(4), 4 = highest category spend.
--           - rfm_total = the sum of the three scores.
-- Caveats : - Frequency, recency and spend are specific to each category, not overall
--             customer metrics. Use create_rfm.sql for customer-level RFM.
--           - The quartiles are calculated across all customer-category rows, not
--             within each category.
--           - Products without an English category name are labelled 'unknown'.
-- ============================================================
CREATE TABLE product_category_rfm AS
WITH product_category AS(
    -- Each customer's activity within one category
    SELECT
        c.customer_unique_id,
        t.product_category_name_english AS product_category_name,
        COUNT(DISTINCT o.order_id) AS frequency,
        MAX(o.order_purchase_timestamp) AS last_purchase_date,
        SUM(oi.price) AS monetary
    FROM orders o
    JOIN order_items oi ON o.order_id = oi.order_id
    JOIN customers c ON o.customer_id = c.customer_id
    JOIN products p ON oi.product_id = p.product_id
    LEFT JOIN product_category_name_translation t ON p.product_category_name = t.product_category_name
    WHERE o.order_status = 'delivered'
    GROUP BY
        c.customer_unique_id,
        p.product_category_name
), 
analysis_date AS (
    -- Reference date for recency: the latest delivered purchase
    SELECT
        MAX(order_purchase_timestamp) AS max_date
    FROM orders
    WHERE order_status = 'delivered'

),
rfm_scores AS (
    -- Scores: ordering recency_days DESC puts the oldest purchases first, so score 4 = most recent
    SELECT
        customer_unique_id,
        product_category_name,
        JULIANDAY((SELECT max_date FROM analysis_date)) - JULIANDAY(last_purchase_date) AS recency_days,
        frequency,
        monetary,
        NTILE(4) OVER (ORDER BY JULIANDAY((SELECT max_date FROM analysis_date)) - JULIANDAY(last_purchase_date) DESC) AS recency_score,
        CASE
            WHEN frequency = 1 THEN 1
            WHEN frequency = 2 THEN 2
            WHEN frequency = 3 THEN 3
            ELSE 4
        END AS frequency_score,
        NTILE(4) OVER (ORDER BY monetary ASC)   AS monetary_score
    FROM product_category
)
SELECT
    customer_unique_id,
    COALESCE(product_category_name, 'unknown') AS product_category_name,
    recency_days,
    frequency,
    monetary,
    recency_score,
    frequency_score,
    monetary_score,
    (recency_score + frequency_score + monetary_score) AS rfm_total
FROM rfm_scores
ORDER BY rfm_total DESC;

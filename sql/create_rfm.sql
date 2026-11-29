-- ============================================================
-- Create rfm table (customer-level RFM and value segments)
-- ============================================================
-- Purpose : Build an overall RFM table with a value segment for each customer.
-- Grain   : One row per customer_unique_id (the id that links a customer's orders).
-- Creates : Table rfm.
-- Rules   : - Delivered orders only.
--           - Monetary = SUM(payment_value), which includes freight.
--           - Recency is measured from the latest delivered purchase in the data.
--           - Recency score: NTILE(4), 4 = most recent.
--           - Frequency score: fixed bands, 1 order = 1, 2 = 2, 3 = 3, 4 or more = 4.
--           - Monetary score: NTILE(4), 4 = highest spend.
--           - rfm_total = the sum of the three scores.
--           - Segments (project-defined): 9 or more = High Value, 6 to 8 = Medium
--             Value, below 6 = Low Value.
-- Caveats : About 97% of customers ordered once, so their frequency score is 1. A
--           High Value total therefore needs both top-quartile recency and top-quartile
--           spend, which makes the segment mostly recent, one-off big spenders.
-- ============================================================
CREATE TABLE rfm AS
WITH customer_order_value AS (
    -- Payment value per order (payment rows summed first)
    SELECT
        o.customer_id,
        o.order_id,
        SUM(p.payment_value)          AS monetary
    FROM orders o
    JOIN order_payments p ON o.order_id = p.order_id
    WHERE o.order_status = 'delivered'
    GROUP BY o.customer_id, o.order_id
),
unique_customer AS (
    -- Total spend per customer_unique_id (a customer has one customer_id per order)
    SELECT
        c.customer_unique_id,
        SUM(cov.monetary)          AS monetary
    FROM customers c
    JOIN customer_order_value cov ON c.customer_id = cov.customer_id
    GROUP BY c.customer_unique_id
),
customer_orders AS (
    -- Latest delivered order date and number of delivered orders per customer
    SELECT
        c.customer_unique_id,
        MAX(o.order_purchase_timestamp) AS last_order_date,
        COUNT(DISTINCT o.order_id)  AS frequency
    FROM orders o
    JOIN customers c ON o.customer_id = c.customer_id
    WHERE o.order_status = 'delivered'
    GROUP BY c.customer_unique_id
),
combined_rfm AS (
    -- One row per customer with recency date, frequency and spend
    SELECT
    co.customer_unique_id,
    co.last_order_date,
    co.frequency,
    uc.monetary
FROM customer_orders co
JOIN unique_customer uc
    ON co.customer_unique_id = uc.customer_unique_id
),
analysis_date AS (
    -- Reference date for recency: the latest delivered purchase
    SELECT
        MAX(order_purchase_timestamp) AS max_date
    FROM orders
    WHERE order_status = 'delivered'

),
rfm_scores AS (
    -- Scores: ordering recency_days DESC puts the oldest customers first, so score 4 = most recent
    SELECT
        customer_unique_id,
        JULIANDAY((SELECT max_date FROM analysis_date)) - JULIANDAY(last_order_date) AS recency_days,
        frequency,
        monetary,
        NTILE(4) OVER (ORDER BY JULIANDAY((SELECT max_date FROM analysis_date)) - JULIANDAY(last_order_date) DESC) AS recency_score,
        CASE
            WHEN frequency = 1 THEN 1
            WHEN frequency = 2 THEN 2
            WHEN frequency = 3 THEN 3
            ELSE 4
        END AS frequency_score,
        NTILE(4) OVER (ORDER BY monetary ASC)   AS monetary_score
    FROM combined_rfm
),

rfm_total AS(
-- Add the three scores together
SELECT
    customer_unique_id,
    recency_days,
    frequency,
    monetary,
    recency_score,
    frequency_score,
    monetary_score,
    (recency_score + frequency_score + monetary_score) AS rfm_total
FROM rfm_scores
)

-- Assign the value segment
SELECT
    customer_unique_id,
    recency_days,
    frequency,
    monetary,
    recency_score,
    frequency_score,
    monetary_score,
    rfm_total,
    CASE
        WHEN rfm_total >= 9 THEN 'High Value'
        WHEN rfm_total >= 6 THEN 'Medium Value'
        ELSE 'Low Value'
    END AS rfm_segment
FROM rfm_total
ORDER BY rfm_total DESC;

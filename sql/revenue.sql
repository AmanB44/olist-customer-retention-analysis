-- ============================================================
-- Monthly revenue and month-over-month growth
-- ============================================================
-- Purpose : Calculate revenue per month and its percentage change from the previous month.
-- Grain   : One row per purchase month, from January 2017.
-- Rules   : - Delivered orders only.
--           - Revenue = order_payments.payment_value, which includes freight.
--           - pct_growth = (this month - previous month) / previous month * 100.
-- Caveats : - The date filter is applied before LAG(), so January 2017 has no previous
--             month and its pct_growth is NULL.
--           - The last months in the dataset are partial; the notebook keeps full
--             months only (up to August 2018).
--           - Assumes the previous month's revenue is not zero.
-- ============================================================
WITH monthly_revenue AS (
    -- Payment value per purchase month
    SELECT
        STRFTIME('%Y-%m', o.order_purchase_timestamp) AS month,
        SUM(p.payment_value) AS revenue
    FROM order_payments p
    JOIN orders o
        ON o.order_id = p.order_id
    WHERE o.order_status = 'delivered' 
        AND o.order_purchase_timestamp >= '2017-01-01'
    GROUP BY month
),

revenue_with_previous AS (
    -- Bring the previous month's revenue onto each row
    SELECT
        month,
        revenue,
        LAG(revenue) OVER (ORDER BY month) AS prev_month_revenue
    FROM monthly_revenue
)

SELECT
    month,
    revenue,
    prev_month_revenue,
    ROUND(
        100.0 * (revenue - prev_month_revenue)
        / prev_month_revenue,
        1
    ) AS pct_growth
FROM revenue_with_previous
ORDER BY month;

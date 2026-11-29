-- ============================================================
-- Monthly cohort order counts
-- ============================================================
-- Purpose : Count how many customers from each first-order month (cohort) order
--           again in each later month.
-- Grain   : One row per cohort_month and order_month.
-- Rules   : - cohort_month is the month of the customer's first order.
--           - month_number is the calendar months since the cohort month
--             (0 = the first-order month, 1 = the next month, and so on).
--           - active_customers counts distinct customers ordering in that month.
-- Output  : Counts, not percentages. Divide by each cohort's month-0 count to get
--           retention (done in notebook 02).
-- Caveats : - All order statuses are included, unlike most other scripts, which use
--             delivered orders only.
--           - The 2016 cohorts are tiny, and cohorts near the end of the data have
--             had little time to return.
-- ============================================================
WITH first_order AS (
    -- Month of each customer's first order
    SELECT
        c.customer_unique_id,
        MIN(STRFTIME('%Y-%m', o.order_purchase_timestamp)) AS cohort_month
    FROM orders o
    JOIN customers c ON o.customer_id = c.customer_id
    GROUP BY c.customer_unique_id
),

orders_with_cohort AS (
    -- Every order, tagged with its customer's cohort month
    SELECT
        c.customer_unique_id,
        f.cohort_month,
        STRFTIME('%Y-%m', o.order_purchase_timestamp) AS order_month
    FROM orders o
    JOIN customers c
        ON o.customer_id = c.customer_id
    JOIN first_order f
        ON c.customer_unique_id = f.customer_unique_id
)

SELECT
    cohort_month,
    order_month,

    -- Calendar months between the cohort month and the order month
    (
        (CAST(SUBSTR(order_month, 1, 4) AS INTEGER)
         - CAST(SUBSTR(cohort_month, 1, 4) AS INTEGER)) * 12

        +

        (CAST(SUBSTR(order_month, 6, 2) AS INTEGER)
         - CAST(SUBSTR(cohort_month, 6, 2) AS INTEGER))
    ) AS month_number,

    COUNT(DISTINCT customer_unique_id) AS active_customers

FROM orders_with_cohort

GROUP BY cohort_month, order_month

ORDER BY cohort_month, month_number;

-- =========================================================
-- 1. Payment Method Analysis
-- =========================================================

SELECT
    o.payment_method,
    COUNT(o.order_id) AS order_count,
    ROUND(SUM(o.quantity * p.price), 2) AS total_revenue,
    ROUND(AVG(o.quantity * p.price), 2) AS avg_order_value,
    ROUND(
        100.0 * SUM(o.quantity * p.price) / SUM(SUM(o.quantity * p.price)) OVER (),
        2
    ) AS revenue_share_pct
FROM orders o
JOIN products p
    ON o.product_id = p.product_id
GROUP BY o.payment_method
ORDER BY total_revenue DESC;


-- =========================================================
-- 2. RFM Customer Analysis (Customer Level & Segment Summary)
-- =========================================================

-- Customer-level RFM scores and segments
WITH snapshot AS (
    SELECT DATE_ADD(MAX(order_date), INTERVAL 1 DAY) AS ref_date
    FROM orders
),
rfm_base AS (
    SELECT
        c.customer_id,
        c.name,
        DATEDIFF((SELECT ref_date FROM snapshot), MAX(o.order_date)) AS recency_days,
        COUNT(DISTINCT o.order_id) AS frequency,
        ROUND(SUM(o.quantity * p.price), 2) AS monetary
    FROM customers c
    JOIN orders o
        ON c.customer_id = o.customer_id
    JOIN products p
        ON o.product_id = p.product_id
    GROUP BY c.customer_id, c.name
),
rfm_scores AS (
    SELECT
        customer_id,
        name,
        recency_days,
        frequency,
        monetary,
        NTILE(5) OVER (ORDER BY recency_days DESC) AS r_score,
        NTILE(5) OVER (ORDER BY frequency ASC) AS f_score,
        NTILE(5) OVER (ORDER BY monetary ASC) AS m_score
    FROM rfm_base
)
SELECT
    customer_id,
    name,
    recency_days,
    frequency,
    monetary,
    CONCAT(r_score, f_score, m_score) AS rfm_code,
    CASE
        WHEN r_score >= 4 AND f_score >= 4 AND m_score >= 4 THEN 'Champions'
        WHEN r_score >= 3 AND f_score >= 3 THEN 'Loyal Customers'
        WHEN r_score >= 4 AND f_score <= 2 THEN 'New / Promising'
        WHEN r_score <= 2 AND m_score >= 4 THEN 'Can''t Lose Them'
        WHEN r_score <= 2 AND f_score >= 3 THEN 'At Risk'
        WHEN r_score <= 2 AND f_score <= 2 THEN 'Hibernating'
        ELSE 'Needs Attention'
    END AS customer_segment
FROM rfm_scores
ORDER BY monetary DESC;

-- Segment-level RFM summary
WITH snapshot AS (
    SELECT DATE_ADD(MAX(order_date), INTERVAL 1 DAY) AS ref_date
    FROM orders
),
rfm_base AS (
    SELECT
        c.customer_id,
        c.name,
        DATEDIFF((SELECT ref_date FROM snapshot), MAX(o.order_date)) AS recency_days,
        COUNT(DISTINCT o.order_id) AS frequency,
        ROUND(SUM(o.quantity * p.price), 2) AS monetary
    FROM customers c
    JOIN orders o
        ON c.customer_id = o.customer_id
    JOIN products p
        ON o.product_id = p.product_id
    GROUP BY c.customer_id, c.name
),
rfm_scores AS (
    SELECT
        customer_id,
        name,
        recency_days,
        frequency,
        monetary,
        NTILE(5) OVER (ORDER BY recency_days DESC) AS r_score,
        NTILE(5) OVER (ORDER BY frequency ASC) AS f_score,
        NTILE(5) OVER (ORDER BY monetary ASC) AS m_score
    FROM rfm_base
),
rfm_segmented AS (
    SELECT
        customer_id,
        recency_days,
        frequency,
        monetary,
        CASE
            WHEN r_score >= 4 AND f_score >= 4 AND m_score >= 4 THEN 'Champions'
            WHEN r_score >= 3 AND f_score >= 3 THEN 'Loyal Customers'
            WHEN r_score >= 4 AND f_score <= 2 THEN 'New / Promising'
            WHEN r_score <= 2 AND m_score >= 4 THEN 'Can''t Lose Them'
            WHEN r_score <= 2 AND f_score >= 3 THEN 'At Risk'
            WHEN r_score <= 2 AND f_score <= 2 THEN 'Hibernating'
            ELSE 'Needs Attention'
        END AS customer_segment
    FROM rfm_scores
)
SELECT
    customer_segment,
    COUNT(*) AS customer_count,
    ROUND(AVG(recency_days), 1) AS avg_recency_days,
    ROUND(AVG(frequency), 1) AS avg_frequency,
    ROUND(SUM(monetary), 2) AS segment_revenue,
    ROUND(
        100.0 * SUM(monetary) / SUM(SUM(monetary)) OVER (),
        2
    ) AS revenue_share_pct
FROM rfm_segmented
GROUP BY customer_segment
ORDER BY segment_revenue DESC;


-- =========================================================
-- 3. Monthly Cohort Retention Matrix (NULL-masked future months)
-- =========================================================

WITH customer_cohorts AS (
    SELECT
        customer_id,
        DATE_FORMAT(MIN(order_date), '%Y-%m-01') AS cohort_month
    FROM orders
    GROUP BY customer_id
),
order_months AS (
    SELECT DISTINCT
        o.customer_id,
        c.cohort_month,
        TIMESTAMPDIFF(
            MONTH,
            c.cohort_month,
            DATE_FORMAT(o.order_date, '%Y-%m-01')
        ) AS month_number
    FROM orders o
    JOIN customer_cohorts c
        ON o.customer_id = c.customer_id
),
cohort_sizes AS (
    SELECT
        cohort_month,
        COUNT(*) AS cohort_size
    FROM customer_cohorts
    GROUP BY cohort_month
)
SELECT
    DATE_FORMAT(s.cohort_month, '%Y-%m') AS cohort,
    s.cohort_size,
    ROUND(100.0 * COUNT(DISTINCT CASE WHEN m.month_number = 0 THEN m.customer_id END) / s.cohort_size, 1) AS m0_pct,
    CASE
        WHEN DATE_ADD(s.cohort_month, INTERVAL 1 MONTH) <= (SELECT DATE_FORMAT(MAX(order_date), '%Y-%m-01') FROM orders)
        THEN ROUND(100.0 * COUNT(DISTINCT CASE WHEN m.month_number = 1 THEN m.customer_id END) / s.cohort_size, 1)
    END AS m1_pct,
    CASE
        WHEN DATE_ADD(s.cohort_month, INTERVAL 2 MONTH) <= (SELECT DATE_FORMAT(MAX(order_date), '%Y-%m-01') FROM orders)
        THEN ROUND(100.0 * COUNT(DISTINCT CASE WHEN m.month_number = 2 THEN m.customer_id END) / s.cohort_size, 1)
    END AS m2_pct,
    CASE
        WHEN DATE_ADD(s.cohort_month, INTERVAL 3 MONTH) <= (SELECT DATE_FORMAT(MAX(order_date), '%Y-%m-01') FROM orders)
        THEN ROUND(100.0 * COUNT(DISTINCT CASE WHEN m.month_number = 3 THEN m.customer_id END) / s.cohort_size, 1)
    END AS m3_pct,
    CASE
        WHEN DATE_ADD(s.cohort_month, INTERVAL 4 MONTH) <= (SELECT DATE_FORMAT(MAX(order_date), '%Y-%m-01') FROM orders)
        THEN ROUND(100.0 * COUNT(DISTINCT CASE WHEN m.month_number = 4 THEN m.customer_id END) / s.cohort_size, 1)
    END AS m4_pct,
    CASE
        WHEN DATE_ADD(s.cohort_month, INTERVAL 5 MONTH) <= (SELECT DATE_FORMAT(MAX(order_date), '%Y-%m-01') FROM orders)
        THEN ROUND(100.0 * COUNT(DISTINCT CASE WHEN m.month_number = 5 THEN m.customer_id END) / s.cohort_size, 1)
    END AS m5_pct
FROM cohort_sizes s
LEFT JOIN order_months m
    ON s.cohort_month = m.cohort_month
GROUP BY s.cohort_month, s.cohort_size
ORDER BY s.cohort_month;

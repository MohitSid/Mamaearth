-- ==============================================
-- Monthly revenue anlysis
-- ==============================================
SELECT
    DATE_FORMAT(o.order_date, '%Y-%m') AS month,
    ROUND(SUM(o.quantity * p.price), 2) AS monthly_revenue
FROM orders o
JOIN products p
    ON o.product_id = p.product_id
GROUP BY DATE_FORMAT(o.order_date, '%Y-%m')
ORDER BY month;
--===============================================
-- Monthly revenue with grand total row
--===============================================
SELECT
    DATE_FORMAT(o.order_date, '%Y-%m') AS month,
    ROUND(SUM(o.quantity * p.price), 2) AS revenue
FROM orders o
JOIN products p
    ON o.product_id = p.product_id
GROUP BY DATE_FORMAT(o.order_date, '%Y-%m') WITH ROLLUP;
-- ==============================================
-- Yearly revenue 
-- ==============================================
SELECT
    YEAR(o.order_date) AS year,
    ROUND(SUM(o.quantity * p.price), 2) AS yearly_revenue
FROM orders o
JOIN products p
    ON o.product_id = p.product_id
GROUP BY YEAR(o.order_date)
ORDER BY year;

-- =========================================================
-- Customer Revenue Analysis
-- =========================================================

SELECT
    c.customer_id,
    c.name,
    ROUND(SUM(o.quantity * p.price), 2) AS customer_revenue
FROM customers c
JOIN orders o
    ON c.customer_id = o.customer_id
JOIN products p
    ON o.product_id = p.product_id
GROUP BY c.customer_id, c.name
ORDER BY customer_revenue DESC;


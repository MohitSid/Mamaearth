-- =========================================================
-- 3. Product Performance Analysis
-- =========================================================

SELECT
    p.product_id,
    p.product_name,
    p.category,
    COUNT(o.order_id) AS order_count,
    COALESCE(SUM(o.quantity), 0) AS units_sold,
    ROUND(COALESCE(SUM(o.quantity * p.price), 0), 2) AS product_revenue
FROM products p
LEFT JOIN orders o
    ON p.product_id = o.product_id
GROUP BY p.product_id, p.product_name, p.category
ORDER BY product_revenue DESC;

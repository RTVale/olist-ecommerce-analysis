-- Seller-order delivery risk prioritization
WITH seller_order AS (
    SELECT DISTINCT order_id, seller_id FROM dbo.items
), metrics AS (
    SELECT s.seller_id, COUNT(*) AS eligible_seller_orders,
           SUM(f.late_flag) AS late_seller_orders
    FROM seller_order AS s
    JOIN dbo.order_fact AS f ON s.order_id=f.order_id
    WHERE f.delivery_eligible=1
    GROUP BY s.seller_id
    HAVING COUNT(*)>=100
), ranked AS (
    SELECT *, ROW_NUMBER() OVER
        (ORDER BY late_seller_orders DESC, eligible_seller_orders DESC, seller_id) AS priority_rank
    FROM metrics
)
SELECT priority_rank, SUBSTRING(seller_id,1,10) AS seller_prefix,
       eligible_seller_orders, late_seller_orders,
       ROUND(100.0*late_seller_orders/NULLIF(eligible_seller_orders,0),2) AS late_pct
FROM ranked WHERE priority_rank<=10 ORDER BY priority_rank;

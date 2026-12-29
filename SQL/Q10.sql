-- Geographic late-order concentration (Pareto)
WITH state_late AS (
    SELECT customer_state, SUM(delivery_eligible) AS eligible,
           SUM(late_flag) AS late_orders
    FROM dbo.order_fact GROUP BY customer_state
), running AS (
    SELECT *, ROW_NUMBER() OVER (ORDER BY late_orders DESC,customer_state) AS volume_rank,
           SUM(late_orders) OVER (ORDER BY late_orders DESC,customer_state
               ROWS BETWEEN UNBOUNDED PRECEDING AND CURRENT ROW) AS cumulative_late,
           SUM(late_orders) OVER () AS total_late
    FROM state_late
)
SELECT volume_rank, customer_state, eligible, late_orders,
       ROUND(100.0*late_orders/NULLIF(total_late,0),2) AS late_share_pct,
       ROUND(100.0*cumulative_late/NULLIF(total_late,0),2) AS cumulative_share_pct
FROM running WHERE volume_rank<=10 ORDER BY volume_rank;

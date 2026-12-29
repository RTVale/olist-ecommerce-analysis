-- State reliability ranking with minimum sample
WITH state_metrics AS (
    SELECT customer_state, COUNT(*) AS orders,
           SUM(delivery_eligible) AS eligible, SUM(late_flag) AS late
    FROM dbo.order_fact GROUP BY customer_state
), rates AS (
    SELECT *, 100.0*late/NULLIF(eligible,0) AS late_rate
    FROM state_metrics WHERE eligible >= 300
)
SELECT DENSE_RANK() OVER (ORDER BY late_rate DESC) AS rate_rank,
       customer_state, orders, eligible, late,
       ROUND(late_rate,2) AS late_pct
FROM rates ORDER BY rate_rank, customer_state;

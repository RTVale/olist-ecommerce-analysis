-- Monthly trend and month-over-month growth
WITH monthly AS (
    SELECT month_start, COUNT(*) AS orders,
           SUM(CAST(payment_cents AS BIGINT)) AS cents,
           SUM(delivery_eligible) AS eligible, SUM(late_flag) AS late
    FROM dbo.order_fact GROUP BY month_start
), previous AS (
    SELECT *, LAG(orders) OVER (ORDER BY month_start) AS prior_orders
    FROM monthly
)
SELECT month_start, orders, ROUND(cents/100.0,2) AS payment_brl,
       ROUND(100.0*(orders-prior_orders)/NULLIF(prior_orders,0),2) AS mom_order_pct,
       eligible, late, ROUND(100.0*late/NULLIF(eligible,0),2) AS late_pct
FROM previous ORDER BY month_start;

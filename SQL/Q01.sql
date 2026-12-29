-- Scope and KPI reconciliation
SELECT COUNT(*) AS orders,
       COUNT(DISTINCT customer_unique_id) AS buyers,
       SUM(has_payment) AS paid_orders,
       ROUND(SUM(CAST(payment_cents AS BIGINT))/100.0, 2) AS payment_brl,
       SUM(delivery_eligible) AS eligible,
       SUM(late_flag) AS late_orders,
       ROUND(100.0*SUM(late_flag)/NULLIF(SUM(delivery_eligible),0),2) AS late_pct,
       ROUND(1.0*SUM(delivery_days)/NULLIF(SUM(delivery_eligible),0),2) AS avg_delivery_days,
       SUM(reviewed) AS reviewed_orders
FROM dbo.order_fact;

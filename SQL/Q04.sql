-- Delivery speed bands
SELECT speed_band, COUNT(*) AS eligible_orders,
       SUM(late_flag) AS late_orders,
       ROUND(100.0*SUM(late_flag)/NULLIF(COUNT(*),0),2) AS late_pct,
       SUM(reviewed) AS reviewed_orders,
       ROUND(1.0*SUM(review_score)/NULLIF(SUM(reviewed),0),2) AS avg_review
FROM dbo.order_fact
WHERE delivery_eligible=1
GROUP BY speed_band
ORDER BY speed_band;

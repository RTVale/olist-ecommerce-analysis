-- Review experience by delivery outcome
SELECT delivery_outcome, COUNT(*) AS orders,
       SUM(reviewed) AS reviewed_orders,
       SUM(low_review) AS scores_1_or_2,
       ROUND(100.0*SUM(reviewed)/NULLIF(COUNT(*),0),2) AS review_coverage_pct,
       ROUND(1.0*SUM(review_score)/NULLIF(SUM(reviewed),0),2) AS avg_score,
       ROUND(100.0*SUM(low_review)/NULLIF(SUM(reviewed),0),2) AS low_review_pct
FROM dbo.order_fact
GROUP BY delivery_outcome
ORDER BY delivery_outcome;

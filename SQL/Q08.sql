-- 90-day observed repeat-purchase cohorts
WITH first_order AS (
    SELECT customer_unique_id, month_start, purchase_day_index,
           ROW_NUMBER() OVER (
             PARTITION BY customer_unique_id
             ORDER BY order_purchase_timestamp, order_id) AS rn
    FROM dbo.order_fact
), cohort AS (
    SELECT customer_unique_id, month_start,
           CASE WHEN EXISTS (
               SELECT 1 FROM dbo.order_fact AS later
               WHERE later.customer_unique_id=f.customer_unique_id
                 AND later.purchase_day_index BETWEEN f.purchase_day_index+1 AND f.purchase_day_index+90
           ) THEN 1 ELSE 0 END AS repeat_90d
    FROM first_order AS f
    WHERE rn=1 AND month_start<='2018-05'
)
SELECT month_start, COUNT(*) AS first_observed_buyers,
       SUM(repeat_90d) AS repeat_buyers_90d,
       ROUND(100.0*SUM(repeat_90d)/NULLIF(COUNT(*),0),2) AS repeat_90d_pct
FROM cohort GROUP BY month_start ORDER BY month_start;

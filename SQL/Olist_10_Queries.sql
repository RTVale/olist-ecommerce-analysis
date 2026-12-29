-- SQL Server compatible T-SQL; exact statements executed in SQLite with dbo alias.
-- In SSMS select the database containing the five imported CSV tables.

-- Q01: Scope and KPI reconciliation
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

-- Q02: Monthly trend and month-over-month growth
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

-- Q03: State reliability ranking with minimum sample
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

-- Q04: Delivery speed bands
SELECT speed_band, COUNT(*) AS eligible_orders,
       SUM(late_flag) AS late_orders,
       ROUND(100.0*SUM(late_flag)/NULLIF(COUNT(*),0),2) AS late_pct,
       SUM(reviewed) AS reviewed_orders,
       ROUND(1.0*SUM(review_score)/NULLIF(SUM(reviewed),0),2) AS avg_review
FROM dbo.order_fact
WHERE delivery_eligible=1
GROUP BY speed_band
ORDER BY speed_band;

-- Q05: Review experience by delivery outcome
SELECT delivery_outcome, COUNT(*) AS orders,
       SUM(reviewed) AS reviewed_orders,
       SUM(low_review) AS scores_1_or_2,
       ROUND(100.0*SUM(reviewed)/NULLIF(COUNT(*),0),2) AS review_coverage_pct,
       ROUND(1.0*SUM(review_score)/NULLIF(SUM(reviewed),0),2) AS avg_score,
       ROUND(100.0*SUM(low_review)/NULLIF(SUM(reviewed),0),2) AS low_review_pct
FROM dbo.order_fact
GROUP BY delivery_outcome
ORDER BY delivery_outcome;

-- Q06: Payment mix without double-counting money
WITH method AS (
    SELECT payment_type, COUNT(*) AS payment_rows,
           COUNT(DISTINCT order_id) AS orders_using_method,
           SUM(CAST(payment_cents AS BIGINT)) AS cents
    FROM dbo.payments
    GROUP BY payment_type
)
SELECT payment_type, payment_rows, orders_using_method,
       ROUND(cents/100.0,2) AS payment_brl,
       ROUND(100.0*cents/NULLIF(SUM(cents) OVER (),0),2) AS payment_share_pct
FROM method ORDER BY cents DESC, payment_type;

-- Q07: Seller-order delivery risk prioritization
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

-- Q08: 90-day observed repeat-purchase cohorts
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

-- Q09: Child-table preaggregation and monetary reconciliation
WITH item_agg AS (
    SELECT order_id, SUM(CAST(price_cents AS BIGINT)) AS items,
           SUM(CAST(freight_value_cents AS BIGINT)) AS freight
    FROM dbo.items GROUP BY order_id
), pay_agg AS (
    SELECT order_id, SUM(CAST(payment_cents AS BIGINT)) AS payments
    FROM dbo.payments GROUP BY order_id
), joined AS (
    SELECT o.order_id, i.items, i.freight, p.payments
    FROM dbo.orders AS o
    LEFT JOIN item_agg AS i ON i.order_id=o.order_id
    LEFT JOIN pay_agg AS p ON p.order_id=o.order_id
)
SELECT COUNT(*) AS orders,
       SUM(CASE WHEN items IS NULL THEN 1 ELSE 0 END) AS no_item_records,
       SUM(CASE WHEN payments IS NULL THEN 1 ELSE 0 END) AS no_payment_records,
       ROUND(SUM(COALESCE(items,0))/100.0,2) AS item_brl,
       ROUND(SUM(COALESCE(freight,0))/100.0,2) AS freight_brl,
       ROUND(SUM(COALESCE(payments,0))/100.0,2) AS payment_brl,
       SUM(CASE WHEN items IS NOT NULL AND payments IS NOT NULL
                 AND items+freight<>payments THEN 1 ELSE 0 END) AS mismatched_orders
FROM joined;

-- Q10: Geographic late-order concentration (Pareto)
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

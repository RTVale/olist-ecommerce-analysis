-- Payment mix without double-counting money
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

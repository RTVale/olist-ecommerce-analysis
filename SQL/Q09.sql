-- Child-table preaggregation and monetary reconciliation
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

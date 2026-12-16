-- One row per customer: who they are, when they ordered, and what they spent.
--
-- The attributes and the metrics come from the same place. `first_ordered_at`
-- and `customer_type` are window calculations on orders, surfaced through the
-- customer entity; the spend figures are constellation metrics grouped by
-- customer. Neither needs a model of its own.
--
-- v1 defined four metrics for this: count_lifetime_orders, lifetime_spend,
-- lifetime_spend_pretax and average_order_value. v2 defines none of them.
--
-- "Lifetime spend" is not a different measurement from "order total" — it is
-- the same sum, grouped by customer instead of by day. In v1 those had to be
-- separate metrics because they lived on separate semantic models, one over
-- the orders mart and one over the customers mart. Here there is one metric
-- and the grain is a property of the query.
--
-- average_order_value is likewise just a ratio of two metrics, written where
-- it is used rather than defined as v1's `type: derived`.
{{ config(metricflow=true) }}

SELECT
    customer.id AS customer_id,
    customer.name AS customer_name,
    customer.type AS customer_type,
    customer.first_ordered_at AS first_ordered_at,
    customer.last_ordered_at AS last_ordered_at,

    AGG(orders) AS count_lifetime_orders,
    AGG(subtotal) AS lifetime_spend_pretax,
    AGG(order_total) AS lifetime_spend,

    AGG(subtotal) / NULLIF(AGG(orders), 0) AS average_order_value

FROM sales
GROUP BY ALL

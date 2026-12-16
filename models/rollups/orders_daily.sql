-- One row per day: order counts and order value.
--
-- A model with `metricflow=true` is written in MetricFlow SQL and compiled to
-- warehouse SQL by dbt, so it behaves like any other model: it has upstream
-- dependencies, it can be selected and tested, and it materializes on every run.
--
-- This is what v1 expressed as a `saved_query` with an `export_as: table`.
-- v2 has neither, and needs neither: there is no query living inside the
-- semantic layer to export, just a model that reads from it.
{{ config(metricflow=true) }}

SELECT
    ordered_on.day AS metric_time_day,
    AGG(orders) AS orders,
    AGG(new_customer_orders) AS new_customer_orders,
    AGG(order_total) AS order_total,
    AGG(food_orders) AS food_orders,
    AGG(drink_orders) AS drink_orders
FROM sales
GROUP BY ALL

-- One row per day: revenue, split by food and drink.
--
-- Note what is NOT defined as a metric in the constellation: food_revenue,
-- drink_revenue, food_revenue_pct and drink_revenue_pct. Each is `revenue`
-- plus a transformation, so v2 needs one metric definition instead of four —
-- the filter and the ratio are MetricFlow SQL, written where they are used.
--
-- v1 had to define all four, because a measure could not be filtered or
-- divided at query time: `food_revenue` was its own `type: simple` metric with
-- its own `expr`, and the two percentages were `type: ratio` metrics naming a
-- numerator and denominator.
--
-- The filters reach through the `product` role, which is why they work on a
-- constellation at all: FILTER over a constellation can only use roles.
{{ config(metricflow=true) }}

SELECT
    ordered_on.day AS metric_time_day,

    AGG(revenue) AS revenue,

    -- `revenue` + a filter, rather than a second metric
    AGG(revenue) FILTER (WHERE product.is_food_item) AS food_revenue,
    AGG(revenue) FILTER (WHERE product.is_drink_item) AS drink_revenue,

    -- `revenue` + a ratio, rather than v1's `type: ratio`
    AGG(revenue) FILTER (WHERE product.is_food_item)
        / NULLIF(AGG(revenue), 0) AS food_revenue_pct,
    AGG(revenue) FILTER (WHERE product.is_drink_item)
        / NULLIF(AGG(revenue), 0) AS drink_revenue_pct

FROM sales
GROUP BY ALL

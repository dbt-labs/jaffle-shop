-- A date spine: one row per calendar day.
--
-- MetricFlow v2 has no `time_spine` config. A spine is just a dataset with a
-- complete set of values for a domain, so this is an ordinary model that other
-- datasets hold a relationship to. `WITH FILL` reads it to add rows for days
-- with no activity.

with days as (

    {{
        dbt.date_spine(
            'day',
            "cast('2000-01-01' as date)",
            "cast('2030-01-01' as date)"
        )
    }}

),

final as (
    select cast(date_day as date) as day
    from days
)

select * from final

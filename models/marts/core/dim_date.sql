-- Grain: one calendar day between var('start_date') and var('end_date').
with days as (
    {{ dbt.date_spine("day", "cast('" ~ var('start_date') ~ "' as date)", "cast('" ~ var('end_date') ~ "' as date)") }}
)

select
    cast(date_day as date)                                  as date_day,
    cast({{ dbt.date_trunc('month', 'date_day') }} as date) as month_start,
    cast(extract(year from date_day) as integer)            as year,
    cast(extract(quarter from date_day) as integer)         as quarter,
    cast(extract(month from date_day) as integer)           as month,
    cast(extract(day from date_day) as integer)             as day_of_month
from days

with days as (
    {{ dbt.date_spine("day", "cast('" ~ var('start_date') ~ "' as date)", "cast('" ~ var('end_date') ~ "' as date)") }}
)

select
    cast(date_day as date)                                         as date_day,
    cast({{ dbt.date_trunc('month', 'date_day') }} as date)        as month_start,
    extract(year from date_day)                                    as year,
    extract(quarter from date_day)                                 as quarter,
    extract(month from date_day)                                   as month,
    extract(day from date_day)                                     as day_of_month
from days

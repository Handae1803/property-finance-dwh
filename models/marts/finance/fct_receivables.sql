-- Grain: one unit x fee month, with the unpaid balance aged on var('as_of_date').
-- Fees fall due on the 15th of the fee month.
{% set as_of = "cast('" ~ var('as_of_date') ~ "' as date)" %}

with debts as (
    select
        *,
        cast({{ dbt.dateadd('day', 14, 'fee_month') }} as date) as due_date
    from {{ ref('stg_debts') }}
)

select
    debt_id,
    project_id,
    unit_id,
    fee_month,
    due_date,
    receivable,
    collected,
    remaining,
    is_prepaid,
    case
        when remaining <= 0 then 0
        else cast(greatest({{ dbt.datediff('due_date', as_of, 'day') }}, 0) as integer)
    end as days_overdue,
    case
        when remaining <= 0 then 'Paid'
        when             {{ dbt.datediff('due_date', as_of, 'day') }} <= 0
            then 'Not due'
        when             {{ dbt.datediff('due_date', as_of, 'day') }} <= 30
            then '1-30 days'
        when             {{ dbt.datediff('due_date', as_of, 'day') }} <= 90
            then '31-90 days'
        else 'Over 90 days'
    end as aging_bucket
from debts

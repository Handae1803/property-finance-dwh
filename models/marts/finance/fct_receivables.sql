-- Grain: one unit x fee month, with the unpaid balance aged on var('as_of_date').
-- Fees fall due on the 15th of the fee month.
{% set as_of = "cast('" ~ var('as_of_date') ~ "' as date)" %}

with debts as (
    select
        *,
        cast({{ dbt.dateadd('day', 14, 'fee_month') }} as date) as due_date
    from {{ ref('stg_debts') }}
),

dated as (
    select
        *,
        {{ dbt.datediff('due_date', as_of, 'day') }} as days_past_due
    from debts
),

aged as (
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
            else cast(greatest(days_past_due, 0) as integer)
        end as days_overdue,
        case
            when remaining <= 0 then 'Paid'
            when days_past_due <= 0 then 'Not due'
            when days_past_due <= 30 then '1-30 days'
            when days_past_due <= 90 then '31-90 days'
            else 'Over 90 days'
        end as aging_bucket
    from dated
),

unit_months as (
    -- Hub view: how many fee months each apartment still owes.
    select
        unit_id,
        sum(case when remaining > 0 then 1 else 0 end) as unpaid_months
    from aged
    group by unit_id
)

select
    a.*,
    cast(u.unpaid_months as integer) as unit_unpaid_months,
    case
        when u.unpaid_months = 0 then 'No debt'
        when u.unpaid_months <= 3 then '1-3 months'
        when u.unpaid_months <= 6 then '4-6 months'
        else 'Over 6 months'
    end                              as months_owed_band
from aged as a
left join unit_months as u on a.unit_id = u.unit_id

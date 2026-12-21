-- Grain: one invoice, with payment position and aging as of var('as_of_date').
{% set as_of = "cast('" ~ var('as_of_date') ~ "' as date)" %}

select
    invoice_id,
    unit_id,
    project_id,
    account_code,
    fee_type,
    billing_month,
    due_date,
    billed_amount,
    paid_amount,
    outstanding_amount,
    last_payment_date,
    case
        when outstanding_amount <= 0 then 0
        else greatest({{ dbt.datediff('due_date', as_of, 'day') }}, 0)
    end                                                    as days_overdue,
    case
        when outstanding_amount <= 0 then 'Paid'
        when {{ dbt.datediff('due_date', as_of, 'day') }} <= 0 then 'Not due'
        when {{ dbt.datediff('due_date', as_of, 'day') }} <= 30 then '1-30 days'
        when {{ dbt.datediff('due_date', as_of, 'day') }} <= 90 then '31-90 days'
        else 'Over 90 days'
    end                                                    as aging_bucket
from {{ ref('int_invoice_payments') }}

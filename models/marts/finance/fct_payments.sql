{{
    config(
        materialized='incremental',
        unique_key='payment_id',
        incremental_strategy='delete+insert',
        on_schema_change='append_new_columns'
    )
}}

-- Grain: one payment received. Incremental: each run reprocesses the last
-- `payment_lookback_days` days so late-arriving payments are picked up.
select
    p.payment_id,
    p.invoice_id,
    i.unit_id,
    u.project_id,
    p.payment_date,
    cast({{ dbt.date_trunc('month', 'p.payment_date') }} as date) as payment_month,
    p.method,
    p.amount
from {{ ref('stg_payments') }} as p
inner join {{ ref('stg_invoices') }} as i on p.invoice_id = i.invoice_id
inner join {{ ref('stg_units') }} as u on i.unit_id = u.unit_id

{% if is_incremental() %}
    where p.payment_date >= (
        select {{ dbt.dateadd('day', -var('payment_lookback_days'), 'max(payment_date)') }}
        from {{ this }}
    )
{% endif %}

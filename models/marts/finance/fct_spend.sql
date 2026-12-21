-- Grain: one approved spend request. Booked in the month it was requested.
select
    request_id,
    project_id,
    account_code,
    request_date,
    cast({{ dbt.date_trunc('month', 'request_date') }} as date)  as spend_month,
    approved_date,
    vendor,
    description,
    amount
from {{ ref('stg_spend_requests') }}
where status = 'approved'

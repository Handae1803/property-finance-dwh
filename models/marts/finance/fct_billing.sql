-- Grain: one fee line (management fee, car or motorbike parking) of a unit-month debt.
select
    debt_fee_id,
    debt_id,
    project_id,
    unit_id,
    fee_month,
    fee_name,
    budget_code,
    receivable,
    collected,
    remaining
from {{ ref('int_billing_lines') }}

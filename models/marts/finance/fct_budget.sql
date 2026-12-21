-- Grain: project x account x month of the approved budget.
select
    project_id,
    account_code,
    budget_month,
    budget_amount
from {{ ref('stg_budget_lines') }}
where status = 'approved'

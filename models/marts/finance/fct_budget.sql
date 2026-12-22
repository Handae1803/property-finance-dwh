-- Grain: building x budget code x month. Approved lines only.
select
    project_id,
    budget_code,
    budget_month,
    cast(sum(budget_amount) as decimal(18, 2)) as budget_amount
from {{ ref('stg_budgets') }}
group by project_id, budget_code, budget_month

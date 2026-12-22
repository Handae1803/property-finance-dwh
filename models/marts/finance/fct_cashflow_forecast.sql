-- Grain: building x month x budget group. Expected receipts (revenue) and payments (expense).
select
    f.project_id,
    f.forecast_month,
    f.group_code,
    c.code_name as group_name,
    c.kind,
    f.amount
from {{ ref('stg_cashflow_forecast') }} as f
inner join {{ ref('stg_budget_catalog') }} as c on f.group_code = c.budget_code

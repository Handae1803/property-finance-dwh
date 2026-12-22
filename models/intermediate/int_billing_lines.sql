-- Fee lines of live debts, mapped to the revenue code they belong to in the budget.
select
    f.debt_fee_id,
    f.debt_id,
    d.project_id,
    d.unit_id,
    f.fee_month,
    f.fee_name,
    m.budget_code,
    f.receivable,
    f.collected,
    f.remaining
from {{ ref('stg_debt_fees') }} as f
inner join {{ ref('stg_debts') }} as d on f.debt_id = d.debt_id
left join {{ ref('fee_code_map') }} as m on f.fee_name = m.fee_name

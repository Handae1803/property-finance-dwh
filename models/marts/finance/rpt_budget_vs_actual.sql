-- Budget vs. actual by building, budget code and month, up to the reporting date.
-- Revenue actual = cash received in the month (late payments included); expense actual = approved spending.
with budget as (
    select
        project_id,
        budget_code,
        budget_month as month_start,
        budget_amount
    from {{ ref('fct_budget') }}
),

actual_expense as (
    select
        project_id,
        budget_code,
        spend_month as month_start,
        sum(amount) as actual_amount
    from {{ ref('fct_spend') }}
    where status = 'approved'
    group by project_id, budget_code, spend_month
),

billed as (
    select
        project_id,
        budget_code,
        fee_month       as month_start,
        sum(receivable) as billed_amount
    from {{ ref('fct_billing') }}
    group by project_id, budget_code, fee_month
),

fee_mix as (
    -- Share of each fee code in the building's billing that month.
    select
        project_id,
        budget_code,
        month_start,
        billed_amount / sum(billed_amount) over (partition by project_id, month_start) as code_share
    from billed
),

actual_revenue as (
    -- Cash basis: money received in the month, late payments of earlier months included,
    -- split across fee codes by that month's billing mix.
    select
        m.project_id,
        m.budget_code,
        m.month_start,
        cast(p.cash_collected * m.code_share as decimal(18, 2)) as actual_amount
    from fee_mix as m
    inner join {{ ref('fct_fee_periods') }} as p
        on m.project_id = p.project_id and m.month_start = p.fee_month
),

actual as (
    select * from actual_expense
    union all
    select * from actual_revenue
),

joined as (
    select
        coalesce(b.project_id, a.project_id)   as project_id,
        coalesce(b.budget_code, a.budget_code) as budget_code,
        coalesce(b.month_start, a.month_start) as month_start,
        coalesce(b.budget_amount, 0)           as budget_amount,
        coalesce(a.actual_amount, 0)           as actual_amount
    from budget as b
    full outer join actual as a
        on
            b.project_id = a.project_id
            and b.budget_code = a.budget_code
            and b.month_start = a.month_start
)

select
    j.project_id,
    p.project_name,
    j.budget_code,
    c.code_name,
    c.section,
    c.group_name,
    c.report_group_name,
    j.month_start,
    cast(extract(year from j.month_start) as integer) as fiscal_year,
    j.budget_amount,
    j.actual_amount,
    j.actual_amount - j.budget_amount                 as variance_amount,
    case
        when j.budget_amount = 0 then null
        else round((j.actual_amount - j.budget_amount) / j.budget_amount, 4)
    end                                               as variance_pct,
    j.budget_amount * c.cash_sign                     as signed_budget_amount,
    j.actual_amount * c.cash_sign                     as signed_actual_amount,
    -- Over budget is bad for expenses; under target is bad for revenue.
    case
        when c.section = 'Expense' and j.actual_amount > j.budget_amount * 1.05 then 'Over budget'
        when c.section = 'Revenue' and j.actual_amount < j.budget_amount * 0.95 then 'Below target'
        else 'On track'
    end                                               as budget_status
from joined as j
inner join {{ ref('dim_project') }} as p on j.project_id = p.project_id
inner join {{ ref('dim_budget_code') }} as c on j.budget_code = c.budget_code
where
    j.month_start >= cast('{{ var("report_start") }}' as date)
    and j.month_start <= cast('{{ var("as_of_date") }}' as date)

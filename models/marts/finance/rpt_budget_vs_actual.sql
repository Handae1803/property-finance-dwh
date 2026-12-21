-- Budget vs. actual by project, account and month.
-- Revenue actual = amount billed; expense actual = approved spending.
with budget as (
    select
        project_id,
        account_code,
        budget_month       as month_start,
        sum(budget_amount) as budget_amount
    from {{ ref('fct_budget') }}
    group by 1, 2, 3
),

actual_expense as (
    select
        project_id,
        account_code,
        spend_month as month_start,
        sum(amount) as actual_amount
    from {{ ref('fct_spend') }}
    group by 1, 2, 3
),

actual_revenue as (
    select
        project_id,
        account_code,
        billing_month      as month_start,
        sum(billed_amount) as actual_amount
    from {{ ref('fct_invoices') }}
    group by 1, 2, 3
),

actual as (
    select * from actual_expense
    union all
    select * from actual_revenue
),

joined as (
    select
        coalesce(b.project_id, a.project_id)     as project_id,
        coalesce(b.account_code, a.account_code) as account_code,
        coalesce(b.month_start, a.month_start)   as month_start,
        coalesce(b.budget_amount, 0)             as budget_amount,
        coalesce(a.actual_amount, 0)             as actual_amount
    from budget as b
    full outer join actual as a
        on
            b.project_id = a.project_id
            and b.account_code = a.account_code
            and b.month_start = a.month_start
)

select
    j.project_id,
    p.project_name,
    j.account_code,
    acc.account_name,
    acc.account_type,
    acc.account_group,
    j.month_start,
    extract(year from j.month_start)  as fiscal_year,
    j.budget_amount,
    j.actual_amount,
    j.actual_amount - j.budget_amount as variance_amount,
    case
        when j.budget_amount = 0 then null
        else round((j.actual_amount - j.budget_amount) / j.budget_amount, 4)
    end                               as variance_pct,
    -- Over budget is bad for expenses; under budget is bad for revenue.
    case
        when acc.account_type = 'expense' and j.actual_amount > j.budget_amount * 1.05 then 'Over budget'
        when acc.account_type = 'revenue' and j.actual_amount < j.budget_amount * 0.95 then 'Below target'
        else 'On track'
    end                               as budget_status
from joined as j
inner join {{ ref('dim_project') }} as p on j.project_id = p.project_id
inner join {{ ref('dim_account') }} as acc on j.account_code = acc.account_code
where j.month_start <= cast('{{ var("as_of_date") }}' as date)

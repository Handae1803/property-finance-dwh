-- Total approved spending must equal total expense actuals in the budget report.
with fact as (
    select sum(amount) as total
    from {{ ref('fct_spend') }}
    where request_date <= cast('{{ var("as_of_date") }}' as date)
),

report as (
    select sum(actual_amount) as total
    from {{ ref('rpt_budget_vs_actual') }}
    where account_type = 'expense'
)

select
    fact.total   as fact_total,
    report.total as report_total
from fact cross join report
where abs(fact.total - report.total) > 1

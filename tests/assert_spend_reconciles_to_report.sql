-- Approved spending up to the reporting date must equal expense actuals in the budget report.
with fact as (
    select sum(amount) as total
    from {{ ref('fct_spend') }}
    where status = 'approved' and spend_month <= cast('{{ var("as_of_date") }}' as date)
),

report as (
    select sum(actual_amount) as total
    from {{ ref('rpt_budget_vs_actual') }}
    where section = 'Expense'
)

select
    fact.total   as fact_total,
    report.total as report_total
from fact cross join report
where abs(fact.total - report.total) > 1

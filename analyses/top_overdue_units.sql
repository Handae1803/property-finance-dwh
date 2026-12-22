-- Ad hoc: the 20 apartments with the most overdue debt as of the reporting date.
-- Compile with `dbt compile -s top_overdue_units` and run the SQL in target/compiled.
select
    r.project_id,
    r.unit_id,
    count(*)            as overdue_months,
    sum(r.remaining)    as overdue_amount,
    max(r.days_overdue) as max_days_overdue
from {{ ref('fct_receivables') }} as r
where r.aging_bucket in ('31-90 days', 'Over 90 days')
group by r.project_id, r.unit_id
order by overdue_amount desc
limit 20

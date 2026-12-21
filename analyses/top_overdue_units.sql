-- Ad hoc: the 20 apartments with the most overdue debt as of the reporting date.
-- Compile with `dbt compile -s top_overdue_units` and run the SQL in target/compiled.
select
    i.project_id,
    i.unit_id,
    count(*)                  as overdue_invoices,
    sum(i.outstanding_amount) as overdue_amount,
    max(i.days_overdue)       as max_days_overdue
from {{ ref('fct_invoices') }} as i
where i.aging_bucket in ('31-90 days', 'Over 90 days')
group by i.project_id, i.unit_id
order by overdue_amount desc
limit 20

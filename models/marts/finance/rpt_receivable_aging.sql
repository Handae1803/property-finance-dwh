-- Outstanding receivables by project and aging bucket, as of var('as_of_date').
select
    i.project_id,
    p.project_name,
    i.aging_bucket,
    count(*)                  as open_invoices,
    count(distinct i.unit_id) as units_with_debt,
    sum(i.outstanding_amount) as outstanding_amount
from {{ ref('fct_invoices') }} as i
inner join {{ ref('dim_project') }} as p on i.project_id = p.project_id
where i.outstanding_amount > 0
group by 1, 2, 3

-- Unpaid balances by building and aging bucket, as of var('as_of_date').
select
    r.project_id,
    p.project_name,
    r.aging_bucket,
    count(*)                  as open_debts,
    count(distinct r.unit_id) as units_with_debt,
    sum(r.remaining)          as outstanding_amount
from {{ ref('fct_receivables') }} as r
inner join {{ ref('dim_project') }} as p on r.project_id = p.project_id
where r.remaining > 0
group by r.project_id, p.project_name, r.aging_bucket

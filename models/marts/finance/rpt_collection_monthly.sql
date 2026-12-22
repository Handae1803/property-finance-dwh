-- Collection rate by building and fee month: share of each month's billing collected so far.
select
    r.project_id,
    p.project_name,
    r.fee_month,
    sum(r.receivable)                                         as billed,
    sum(r.collected)                                          as collected,
    sum(r.remaining)                                          as outstanding,
    round(sum(r.collected) / nullif(sum(r.receivable), 0), 4) as collection_rate,
    count(*)                                                  as units_billed,
    sum(case when r.remaining = 0 then 1 else 0 end)          as units_paid
from {{ ref('fct_receivables') }} as r
inner join {{ ref('dim_project') }} as p on r.project_id = p.project_id
group by r.project_id, p.project_name, r.fee_month

-- The fee lines of each debt must add up to the debt's billed and collected amounts.
select
    r.debt_id,
    r.receivable,
    sum(b.receivable) as lines_receivable,
    r.collected,
    sum(b.collected)  as lines_collected
from {{ ref('fct_receivables') }} as r
inner join {{ ref('fct_billing') }} as b on r.debt_id = b.debt_id
group by r.debt_id, r.receivable, r.collected
having
    abs(r.receivable - sum(b.receivable)) > 1
    or abs(r.collected - sum(b.collected)) > 1

-- The hub's monthly roll-forward must agree with the unit-level debts:
-- billed per building and month, and the closing balance of the last month.
with debts as (
    select
        project_id,
        fee_month,
        sum(receivable) as billed,
        sum(remaining)  as remaining
    from {{ ref('fct_receivables') }}
    group by project_id, fee_month
),

periods as (
    select * from {{ ref('fct_fee_periods') }}
),

last_period as (
    select max(fee_month) as fee_month from periods
),

debt_totals as (
    select
        project_id,
        sum(remaining) as remaining
    from debts
    group by project_id
),

billed_mismatch as (
    select
        p.project_id,
        p.fee_month,
        'billed' as check_name
    from periods as p
    left join debts as d on p.project_id = d.project_id and p.fee_month = d.fee_month
    where abs(p.billed - coalesce(d.billed, 0)) > 1
),

closing_mismatch as (
    select
        p.project_id,
        p.fee_month,
        'closing balance' as check_name
    from periods as p
    inner join last_period as l on p.fee_month = l.fee_month
    inner join debt_totals as d on p.project_id = d.project_id
    where abs(p.closing_balance - d.remaining) > 1
)

select * from billed_mismatch
union all
select * from closing_mismatch

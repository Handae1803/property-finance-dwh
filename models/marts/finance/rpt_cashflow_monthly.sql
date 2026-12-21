-- Cash in (payments received) vs. cash out (approved spending) by project and month.
with cash_in as (
    select
        project_id,
        payment_month as month_start,
        sum(amount)   as cash_in
    from {{ ref('fct_payments') }}
    group by 1, 2
),

cash_out as (
    select
        project_id,
        cast({{ dbt.date_trunc('month', 'approved_date') }} as date) as month_start,
        sum(amount)                                                  as cash_out
    from {{ ref('fct_spend') }}
    group by 1, 2
),

months as (
    select distinct
        project_id,
        month_start
    from cash_in
    union
    select distinct
        project_id,
        month_start
    from cash_out
)

select
    m.project_id,
    p.project_name,
    m.month_start,
    coalesce(ci.cash_in, 0)                            as cash_in,
    coalesce(co.cash_out, 0)                           as cash_out,
    coalesce(ci.cash_in, 0) - coalesce(co.cash_out, 0) as net_cash_flow,
    sum(coalesce(ci.cash_in, 0) - coalesce(co.cash_out, 0)) over (
        partition by m.project_id order by m.month_start
        rows between unbounded preceding and current row
    )                                                  as cumulative_net_cash_flow
from months as m
inner join {{ ref('dim_project') }} as p on m.project_id = p.project_id
left join cash_in as ci on m.project_id = ci.project_id and m.month_start = ci.month_start
left join cash_out as co on m.project_id = co.project_id and m.month_start = co.month_start

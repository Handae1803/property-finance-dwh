-- Actual and forecast cash flow by building and month.
-- Cash in = fees collected; cash out = approved spending. Forecast comes from the hub's forecast table.
with cash_in as (
    select
        project_id,
        fee_month           as month_start,
        sum(cash_collected) as cash_in
    from {{ ref('fct_fee_periods') }}
    group by project_id, fee_month
),

cash_out as (
    select
        project_id,
        spend_month as month_start,
        sum(amount) as cash_out
    from {{ ref('fct_spend') }}
    where status = 'approved'
    group by project_id, spend_month
),

forecast as (
    select
        project_id,
        forecast_month                                         as month_start,
        sum(case when kind = 'revenue' then amount else 0 end) as forecast_in,
        sum(case when kind = 'expense' then amount else 0 end) as forecast_out
    from {{ ref('fct_cashflow_forecast') }}
    group by project_id, forecast_month
),

months as (
    select
        project_id,
        month_start
    from cash_in
    union
    select
        project_id,
        month_start
    from cash_out
    union
    select
        project_id,
        month_start
    from forecast
)

select
    m.project_id,
    p.project_name,
    m.month_start,
    ci.cash_in,
    co.cash_out,
    coalesce(ci.cash_in, 0) - coalesce(co.cash_out, 0)       as net_cash_flow,
    f.forecast_in,
    f.forecast_out,
    f.forecast_in - f.forecast_out                           as forecast_net,
    m.month_start <= cast('{{ var("as_of_date") }}' as date) as is_actual
from months as m
inner join {{ ref('dim_project') }} as p on m.project_id = p.project_id
left join cash_in as ci on m.project_id = ci.project_id and m.month_start = ci.month_start
left join cash_out as co on m.project_id = co.project_id and m.month_start = co.month_start
left join forecast as f on m.project_id = f.project_id and m.month_start = f.month_start
where m.month_start >= cast('{{ var("report_start") }}' as date)

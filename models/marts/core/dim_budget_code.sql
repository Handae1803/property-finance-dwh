-- Leaf budget codes with their group, section (revenue or expense) and report group.
with catalog as (
    select * from {{ ref('stg_budget_catalog') }}
),

leaves as (
    select * from catalog
    where not is_group
)

select
    l.budget_code,
    l.code_name,
    l.kind,
    case l.kind when 'revenue' then 'Revenue' else 'Expense' end   as section,
    cast(case l.kind when 'revenue' then 1 else 2 end as integer)  as section_order,
    coalesce(l.parent_code, l.budget_code)                         as group_code,
    coalesce(g.code_name, l.group_name)                            as group_name,
    coalesce(g.sort_order, l.sort_order)                           as group_order,
    rg.report_group_name,
    cast(rg.report_group_order as integer)                         as report_group_order,
    l.fund,
    l.accounting_code,
    l.sort_order,
    cast(case l.kind when 'revenue' then 1 else -1 end as integer) as cash_sign
from leaves as l
left join catalog as g on l.parent_code = g.budget_code and g.is_group
left join {{ ref('report_groups') }} as rg on l.report_group = rg.report_group

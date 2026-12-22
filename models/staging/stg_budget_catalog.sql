-- The hub's budget catalog: group rows and leaf codes, revenue (DOANH THU) or expense (CHI PHÍ).
select
    {{ clean_code('code') }}                    as budget_code,
    trim(name)                                  as code_name,
    case upper(trim(kind))
        when 'DOANH THU' then 'revenue'
        when 'CHI PHÍ' then 'expense'
    end                                         as kind,
    trim(group_name)                            as group_name,
    nullif({{ clean_code('parent_code') }}, '') as parent_code,
    lower(trim(is_group)) = 'true'              as is_group,
    cast(sort_order as integer)                 as sort_order,
    nullif(trim(report_group), '')              as report_group,
    case trim(fund)
        when 'Vận hành' then 'Operating fund'
        when 'Bảo trì' then 'Maintenance fund'
    end                                         as fund,
    nullif(trim(fast_code), '')                 as accounting_code
from {{ source('raw', 'budget_catalog') }}

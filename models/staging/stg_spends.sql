select
    trim(id)                                         as spend_id,
    {{ clean_code('project_id') }}                   as project_id,
    nullif(trim(budget_id), '')                      as budget_id,
    {{ clean_code('code') }}                         as budget_code,
    trim(name)                                       as spend_name,
    cast(trim(month) || '-01' as date)               as spend_month,
    cast(nullif(trim(amount), '') as decimal(18, 2)) as amount,
    lower(trim(status))                              as status,
    trim(detail)                                     as detail,
    cast(created_at as timestamp)                    as created_at
from {{ source('raw', 'spends') }}

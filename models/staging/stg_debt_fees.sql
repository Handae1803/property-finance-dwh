select
    trim(id)                                                            as debt_fee_id,
    trim(debt_id)                                                       as debt_id,
    {{ clean_code('project_id') }}                                      as project_id,
    cast(trim(fee_month) || '-01' as date)                              as fee_month,
    trim(fee_name)                                                      as fee_name,
    cast(position as integer)                                           as line_no,
    cast(coalesce(nullif(trim(receivable), ''), '0') as decimal(18, 2)) as receivable,
    cast(coalesce(nullif(trim(collected), ''), '0') as decimal(18, 2))  as collected,
    cast(coalesce(nullif(trim(remaining), ''), '0') as decimal(18, 2))  as remaining
from {{ source('raw', 'debt_fees') }}

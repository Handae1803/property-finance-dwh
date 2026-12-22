-- Unit-month debts. Re-imported rows leave the old copy with removed = true; only live rows are kept.
-- Blank money cells mean zero.
select
    trim(id)                                                            as debt_id,
    {{ clean_code('project_id') }}                                      as project_id,
    {{ clean_code('unit_code') }}                                       as unit_id,
    cast(trim(fee_month) || '-01' as date)                              as fee_month,
    cast(coalesce(nullif(trim(receivable), ''), '0') as decimal(18, 2)) as receivable,
    cast(coalesce(nullif(trim(collected), ''), '0') as decimal(18, 2))  as collected,
    cast(coalesce(nullif(trim(remaining), ''), '0') as decimal(18, 2))  as remaining,
    lower(trim(prepaid)) = 'true'                                       as is_prepaid,
    trim(source_file)                                                   as source_file
from {{ source('raw', 'debts') }}
where lower(trim(removed)) = 'false'

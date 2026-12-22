-- The hub's monthly roll-forward of receivables per building.
select
    {{ clean_code('project_id') }}             as project_id,
    cast(trim(fee_month) || '-01' as date)     as fee_month,
    cast(opening as decimal(18, 2))            as opening_balance,
    cast(receivable as decimal(18, 2))         as billed,
    cast(collected_in_month as decimal(18, 2)) as collected_in_month,
    cast(prepaid_applied as decimal(18, 2))    as prepaid_applied,
    cast(remaining as decimal(18, 2))          as closing_balance
from {{ source('raw', 'fee_periods') }}

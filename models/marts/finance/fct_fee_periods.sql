-- Grain: building x fee month. The hub's receivable roll-forward:
-- closing = opening + billed - collected in month - prepaid applied.
select
    project_id,
    fee_month,
    opening_balance,
    billed,
    collected_in_month,
    prepaid_applied,
    cast(collected_in_month + prepaid_applied as decimal(18, 2)) as cash_collected,
    closing_balance
from {{ ref('stg_fee_periods') }}

-- After de-duplication, no invoice should be paid more than it was billed.
select
    invoice_id,
    billed_amount,
    paid_amount
from {{ ref('fct_invoices') }}
where paid_amount > billed_amount

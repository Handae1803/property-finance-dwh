-- Invoice with what has been paid against it up to the as-of date.
with payments as (
    select
        invoice_id,
        sum(amount)          as paid_amount,
        max(payment_date)    as last_payment_date
    from {{ ref('stg_payments') }}
    where payment_date <= cast('{{ var("as_of_date") }}' as date)
    group by invoice_id
)

select
    i.invoice_id,
    i.unit_id,
    u.project_id,
    i.account_code,
    i.fee_type,
    i.billing_month,
    i.due_date,
    i.amount                                       as billed_amount,
    coalesce(p.paid_amount, 0)                     as paid_amount,
    i.amount - coalesce(p.paid_amount, 0)          as outstanding_amount,
    p.last_payment_date
from {{ ref('stg_invoices') }} i
join {{ ref('stg_units') }} u on u.unit_id = i.unit_id
left join payments p on p.invoice_id = i.invoice_id

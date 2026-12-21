-- Invoice with what has been paid against it up to the as-of date.
with payments as (
    select
        invoice_id,
        sum(amount)       as paid_amount,
        max(payment_date) as last_payment_date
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
    i.amount                                                      as billed_amount,
    cast(coalesce(p.paid_amount, 0) as decimal(18, 2))            as paid_amount,
    cast(i.amount - coalesce(p.paid_amount, 0) as decimal(18, 2)) as outstanding_amount,
    p.last_payment_date
from {{ ref('stg_invoices') }} as i
inner join {{ ref('stg_units') }} as u on i.unit_id = u.unit_id
left join payments as p on i.invoice_id = p.invoice_id

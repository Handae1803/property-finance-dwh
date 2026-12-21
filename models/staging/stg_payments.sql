-- The billing export can contain the same payment twice; keep one row per payment_id.
with ranked as (
    select
        trim(payment_id)                                                      as payment_id,
        trim(invoice_id)                                                      as invoice_id,
        cast(payment_date as date)                                            as payment_date,
        cast(amount as decimal(18, 2))                                        as amount,
        lower(trim(method))                                                   as method,
        row_number() over (partition by trim(payment_id) order by _loaded_at) as rn
    from {{ source('raw', 'payments') }}
)

select
    payment_id,
    invoice_id,
    payment_date,
    amount,
    method
from ranked
where rn = 1

select
    trim(invoice_id)                   as invoice_id,
    trim(unit_id)                      as unit_id,
    cast(billing_month as date)        as billing_month,
    lower(trim(fee_type))              as fee_type,
    case lower(trim(fee_type))
        when 'management' then 'R100'
        when 'parking' then 'R110'
    end                                as account_code,
    cast(amount as decimal(18, 2))     as amount,
    cast(due_date as date)             as due_date
from {{ source('raw', 'invoices') }}

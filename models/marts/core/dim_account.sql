select
    account_code,
    account_name,
    account_type,
    account_group,
    case account_type when 'revenue' then 1 else -1 end  as cash_sign
from {{ ref('stg_accounts') }}

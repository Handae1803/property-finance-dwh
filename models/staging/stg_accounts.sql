select
    {{ clean_code('account_code') }}   as account_code,
    trim(account_name)                 as account_name,
    lower(trim(account_type))          as account_type,
    trim(account_group)                as account_group
from {{ source('raw', 'accounts') }}

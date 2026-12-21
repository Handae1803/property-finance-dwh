select
    trim(request_id)                                as request_id,
    {{ clean_code('project_id') }}                  as project_id,
    {{ clean_code('account_code') }}                as account_code,
    cast(request_date as date)                      as request_date,
    cast(amount as decimal(18, 2))                  as amount,
    lower(trim(status))                             as status,
    cast(nullif(trim(approved_date), '') as date)   as approved_date,
    trim(vendor)                                    as vendor,
    trim(description)                               as description
from {{ source('raw', 'spend_requests') }}

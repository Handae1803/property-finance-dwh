select
    {{ clean_code('project_id') }}                                                              as project_id,
    cast(cast(year as varchar) || '-' || lpad(cast(month as varchar), 2, '0') || '-01' as date) as forecast_month,
    {{ clean_code('code') }}                                                                    as group_code,
    cast(amount as decimal(18, 2))                                                              as amount
from {{ source('raw', 'cashflow_forecast') }}

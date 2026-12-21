select
    {{ clean_code('project_id') }}            as project_id,
    trim(project_name)                         as project_name,
    trim(district)                             as district,
    trim(city)                                 as city,
    cast(handover_date as date)                as handover_date,
    cast(total_units as integer)               as total_units,
    cast(mgmt_fee_per_m2 as decimal(18, 2))    as mgmt_fee_per_m2
from {{ source('raw', 'projects') }}

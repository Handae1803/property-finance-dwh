select
    trim(unit_id)                      as unit_id,
    {{ clean_code('project_id') }}     as project_id,
    trim(block)                        as block,
    cast(floor as integer)             as floor,
    cast(unit_no as integer)           as unit_no,
    cast(area_m2 as decimal(10, 1))    as area_m2,
    trim(unit_type)                    as unit_type
from {{ source('raw', 'units') }}

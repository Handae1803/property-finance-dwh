select
    unit_id,
    project_id,
    block,
    floor,
    unit_no,
    area_m2,
    unit_type
from {{ ref('stg_units') }}

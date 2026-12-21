select
    p.project_id,
    p.project_name,
    p.district,
    p.city,
    p.handover_date,
    p.total_units,
    p.mgmt_fee_per_m2,
    cast(sum(u.area_m2) as decimal(18, 1)) as total_area_m2
from {{ ref('stg_projects') }} as p
left join {{ ref('stg_units') }} as u on p.project_id = u.project_id
group by 1, 2, 3, 4, 5, 6, 7

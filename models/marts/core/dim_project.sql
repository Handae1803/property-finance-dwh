select
    p.project_id,
    p.project_name,
    p.district,
    p.city,
    p.handover_date,
    p.total_units,
    p.mgmt_fee_per_m2,
    sum(u.area_m2)  as total_area_m2
from {{ ref('stg_projects') }} p
left join {{ ref('stg_units') }} u on u.project_id = p.project_id
group by 1, 2, 3, 4, 5, 6, 7

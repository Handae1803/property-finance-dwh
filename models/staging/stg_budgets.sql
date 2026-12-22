-- Approved budget lines, unpivoted from one column per month (t1..t12) to one row per month.
-- Draft and deleted lines are dropped here.
with lines as (
    select
        trim(id)                       as budget_id,
        {{ clean_code('project_id') }} as project_id,
        {{ clean_code('code') }}       as budget_code,
        trim(budget_type)              as budget_type,
        cast(year as integer)          as budget_year,
        lower(trim(status))            as status,
        {%- for m in range(1, 13) %}
            t{{ m }}{% if not loop.last %},{% endif %}
        {%- endfor %}
    from {{ source('raw', 'budgets') }}
)

{% for m in range(1, 13) %}
    select
        budget_id,
        project_id,
        budget_code,
        budget_type,
        cast(cast(budget_year as varchar) || '-{{ "%02d" | format(m) }}-01' as date) as budget_month,
        cast(coalesce(nullif(trim(t{{ m }}), ''), '0') as decimal(18, 2))            as budget_amount
    from lines
    where status = 'approved'
    {% if not loop.last %}union all{% endif %}
{% endfor %}

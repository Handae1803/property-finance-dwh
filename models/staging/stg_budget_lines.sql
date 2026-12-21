-- Unpivot the workbook layout (one column per month) to one row per project, account and month.
with lines as (
    select
        trim(budget_id)                  as budget_id,
        {{ clean_code('project_id') }}   as project_id,
        cast(fiscal_year as integer)     as fiscal_year,
        {{ clean_code('account_code') }} as account_code,
        lower(trim(status))              as status,
        {%- for m in range(1, 13) %}
            m{{ "%02d" | format(m) }}{% if not loop.last %},{% endif %}
        {%- endfor %}
    from {{ source('raw', 'budget_lines') }}
)

{% for m in range(1, 13) %}
    select
        budget_id,
        project_id,
        account_code,
        status,
        cast(fiscal_year || '-{{ "%02d" | format(m) }}-01' as date) as budget_month,
        cast(m{{ "%02d" | format(m) }} as decimal(18, 2))           as budget_amount
    from lines
    {% if not loop.last %}union all{% endif %}
{% endfor %}

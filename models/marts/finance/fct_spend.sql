{{
    config(
        materialized='incremental',
        unique_key='spend_id',
        incremental_strategy='delete+insert',
        on_schema_change='append_new_columns'
    )
}}

-- Grain: one spending request (deleted ones excluded). Approval can come weeks after the request,
-- so each incremental run reprocesses the last `spend_lookback_months` months.
select
    spend_id,
    project_id,
    budget_id,
    budget_code,
    spend_month,
    spend_name,
    status,
    amount,
    created_at
from {{ ref('stg_spends') }}
where
    status != 'deleted'
    {% if is_incremental() %}
        and spend_month >= (
            select {{ dbt.dateadd('month', -var('spend_lookback_months'), 'max(spend_month)') }}
            from {{ this }}
        )
    {% endif %}

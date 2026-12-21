{# Normalize a code typed by hand: trim spaces and upper-case. #}
{% macro clean_code(column) -%}
    upper(trim({{ column }}))
{%- endmacro %}

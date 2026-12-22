-- Load the raw CSV files into Snowflake (run in a worksheet or with SnowSQL).
-- Afterwards: dbt build --profiles-dir . --target snowflake

create database if not exists property_finance;
create schema if not exists property_finance.raw;
use schema property_finance.raw;

create or replace file format csv_text type = csv skip_header = 1 field_optionally_enclosed_by = '"';
create or replace stage raw_files file_format = csv_text;

-- From SnowSQL, upload the files first:
--   put file://data/raw/*.csv @raw_files auto_compress = true;

create or replace table budget_catalog (code varchar, name varchar, kind varchar, group_name varchar,
    fast_code varchar, fund varchar, is_group varchar, sort_order varchar, report_group varchar, parent_code
    varchar, _loaded_at timestamp_ntz default current_timestamp());
create or replace table budgets (id varchar, project_id varchar, code varchar, name varchar, budget_type
    varchar, year varchar, t1 varchar, t2 varchar, t3 varchar, t4 varchar, t5 varchar, t6 varchar, t7 varchar,
    t8 varchar, t9 varchar, t10 varchar, t11 varchar, t12 varchar, carry varchar, planned varchar, spent
    varchar, note varchar, status varchar, kind varchar, created_at varchar, created_by varchar, _loaded_at
    timestamp_ntz default current_timestamp());
create or replace table cashflow_forecast (project_id varchar, year varchar, month varchar, code varchar,
    amount varchar, _loaded_at timestamp_ntz default current_timestamp());
create or replace table debt_fees (id varchar, debt_id varchar, project_id varchar, fee_month varchar,
    fee_name varchar, position varchar, receivable varchar, collected varchar, remaining varchar, _loaded_at
    timestamp_ntz default current_timestamp());
create or replace table debts (id varchar, project_id varchar, unit_code varchar, unit_name varchar, fee_month
    varchar, receivable varchar, collected varchar, remaining varchar, prepaid varchar, removed varchar,
    source varchar, source_file varchar, created_at varchar, _loaded_at timestamp_ntz default
    current_timestamp());
create or replace table fee_periods (project_id varchar, fee_month varchar, opening varchar, receivable
    varchar, collected_in_month varchar, prepaid_applied varchar, remaining varchar, _loaded_at timestamp_ntz
    default current_timestamp());
create or replace table projects (project_id varchar, project_name varchar, district varchar, city varchar,
    handover_date varchar, total_units varchar, mgmt_fee_per_m2 varchar, _loaded_at timestamp_ntz default
    current_timestamp());
create or replace table spends (id varchar, project_id varchar, budget_id varchar, code varchar, name varchar,
    month varchar, amount varchar, status varchar, detail varchar, created_at varchar, created_by varchar,
    _loaded_at timestamp_ntz default current_timestamp());
create or replace table units (unit_id varchar, project_id varchar, block varchar, floor varchar, unit_no
    varchar, area_m2 varchar, unit_type varchar, _loaded_at timestamp_ntz default current_timestamp());

copy into budget_catalog (code, name, kind, group_name, fast_code, fund, is_group, sort_order, report_group, parent_code)
    from (select $1,$2,$3,$4,$5,$6,$7,$8,$9,$10 from @raw_files/budget_catalog.csv.gz);
copy into budgets (id, project_id, code, name, budget_type, year, t1, t2, t3, t4, t5, t6, t7, t8, t9, t10, t11, t12, carry, planned, spent, note, status, kind, created_at, created_by)
    from (select $1,$2,$3,$4,$5,$6,$7,$8,$9,$10,$11,$12,$13,$14,$15,$16,$17,$18,$19,$20,$21,$22,$23,$24,$25,$26 from @raw_files/budgets.csv.gz);
copy into cashflow_forecast (project_id, year, month, code, amount)
    from (select $1,$2,$3,$4,$5 from @raw_files/cashflow_forecast.csv.gz);
copy into debt_fees (id, debt_id, project_id, fee_month, fee_name, position, receivable, collected, remaining)
    from (select $1,$2,$3,$4,$5,$6,$7,$8,$9 from @raw_files/debt_fees.csv.gz);
copy into debts (id, project_id, unit_code, unit_name, fee_month, receivable, collected, remaining, prepaid, removed, source, source_file, created_at)
    from (select $1,$2,$3,$4,$5,$6,$7,$8,$9,$10,$11,$12,$13 from @raw_files/debts.csv.gz);
copy into fee_periods (project_id, fee_month, opening, receivable, collected_in_month, prepaid_applied, remaining)
    from (select $1,$2,$3,$4,$5,$6,$7 from @raw_files/fee_periods.csv.gz);
copy into projects (project_id, project_name, district, city, handover_date, total_units, mgmt_fee_per_m2)
    from (select $1,$2,$3,$4,$5,$6,$7 from @raw_files/projects.csv.gz);
copy into spends (id, project_id, budget_id, code, name, month, amount, status, detail, created_at, created_by)
    from (select $1,$2,$3,$4,$5,$6,$7,$8,$9,$10,$11 from @raw_files/spends.csv.gz);
copy into units (unit_id, project_id, block, floor, unit_no, area_m2, unit_type)
    from (select $1,$2,$3,$4,$5,$6,$7 from @raw_files/units.csv.gz);

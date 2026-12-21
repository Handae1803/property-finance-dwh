-- Load the raw CSV files into Snowflake (run in a worksheet or with SnowSQL).
-- Afterwards: dbt build --profiles-dir . --target snowflake

create database if not exists property_finance;
create schema if not exists property_finance.raw;
use schema property_finance.raw;

create or replace file format csv_text type = csv skip_header = 1 field_optionally_enclosed_by = '"';
create or replace stage raw_files file_format = csv_text;

-- From SnowSQL, upload the files first:
--   put file://data/raw/*.csv @raw_files auto_compress = true;

create or replace table projects (project_id varchar, project_name varchar, district varchar, city varchar,
    handover_date varchar, total_units varchar, mgmt_fee_per_m2 varchar, _loaded_at timestamp_ntz default current_timestamp());
create or replace table units (unit_id varchar, project_id varchar, block varchar, floor varchar, unit_no varchar,
    area_m2 varchar, unit_type varchar, _loaded_at timestamp_ntz default current_timestamp());
create or replace table accounts (account_code varchar, account_name varchar, account_type varchar, account_group varchar,
    _loaded_at timestamp_ntz default current_timestamp());
create or replace table budget_lines (budget_id varchar, project_id varchar, fiscal_year varchar, account_code varchar,
    status varchar, m01 varchar, m02 varchar, m03 varchar, m04 varchar, m05 varchar, m06 varchar, m07 varchar,
    m08 varchar, m09 varchar, m10 varchar, m11 varchar, m12 varchar, _loaded_at timestamp_ntz default current_timestamp());
create or replace table spend_requests (request_id varchar, project_id varchar, account_code varchar, request_date varchar,
    amount varchar, status varchar, approved_date varchar, vendor varchar, description varchar,
    _loaded_at timestamp_ntz default current_timestamp());
create or replace table invoices (invoice_id varchar, unit_id varchar, billing_month varchar, fee_type varchar,
    amount varchar, due_date varchar, _loaded_at timestamp_ntz default current_timestamp());
create or replace table payments (payment_id varchar, invoice_id varchar, payment_date varchar, amount varchar,
    method varchar, _loaded_at timestamp_ntz default current_timestamp());

copy into projects       (project_id, project_name, district, city, handover_date, total_units, mgmt_fee_per_m2) from (select $1,$2,$3,$4,$5,$6,$7 from @raw_files/projects.csv.gz);
copy into units          (unit_id, project_id, block, floor, unit_no, area_m2, unit_type) from (select $1,$2,$3,$4,$5,$6,$7 from @raw_files/units.csv.gz);
copy into accounts       (account_code, account_name, account_type, account_group) from (select $1,$2,$3,$4 from @raw_files/accounts.csv.gz);
copy into budget_lines   (budget_id, project_id, fiscal_year, account_code, status, m01, m02, m03, m04, m05, m06, m07, m08, m09, m10, m11, m12)
    from (select $1,$2,$3,$4,$5,$6,$7,$8,$9,$10,$11,$12,$13,$14,$15,$16,$17 from @raw_files/budget_lines.csv.gz);
copy into spend_requests (request_id, project_id, account_code, request_date, amount, status, approved_date, vendor, description)
    from (select $1,$2,$3,$4,$5,$6,$7,$8,$9 from @raw_files/spend_requests.csv.gz);
copy into invoices       (invoice_id, unit_id, billing_month, fee_type, amount, due_date) from (select $1,$2,$3,$4,$5,$6 from @raw_files/invoices.csv.gz);
copy into payments       (payment_id, invoice_id, payment_date, amount, method) from (select $1,$2,$3,$4,$5 from @raw_files/payments.csv.gz);

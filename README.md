# Property Finance Data Warehouse

An ELT data warehouse for a property management company that runs 7 residential buildings (1,508 apartments). It turns budget workbooks, spending requests and billing exports into a star schema and three finance reports: **budget vs. actual**, **monthly cash flow** and **receivable aging**, ready for Power BI.

Built with **dbt**, **DuckDB** (local) and **Snowflake** (optional target). All data is synthetic.

## Architecture

```mermaid
flowchart LR
    A[Budget workbook<br/>Spend requests<br/>Billing exports] -->|generate_data.py| B[(CSV files)]
    B -->|load_raw.py / COPY INTO| C[(raw schema)]
    C --> D[staging<br/>clean, type, de-duplicate, unpivot]
    D --> E[intermediate<br/>invoice payments]
    E --> F[core: dimensions<br/>finance: facts + reports]
    D --> F
    F -->|export_for_powerbi.py| G[Power BI]
```

| Layer | Models | What happens |
| --- | --- | --- |
| `raw` | 7 source tables | Files land as text, untouched |
| `staging` | `stg_*` (views) | Types cast, hand-typed codes trimmed and upper-cased, duplicate payments removed, budget unpivoted from 12 month columns to rows |
| `intermediate` | `int_invoice_payments` | Payments rolled up to each invoice as of the reporting date |
| `core` | `dim_date`, `dim_project`, `dim_unit`, `dim_account` | Conformed dimensions |
| `finance` | `fct_budget`, `fct_spend`, `fct_invoices` | Facts at their natural grain |
| `finance` | `rpt_budget_vs_actual`, `rpt_cashflow_monthly`, `rpt_receivable_aging` | Report tables for Power BI |

## Star schema

```mermaid
erDiagram
    dim_project ||--o{ fct_budget : project_id
    dim_project ||--o{ fct_spend : project_id
    dim_project ||--o{ fct_invoices : project_id
    dim_project ||--o{ dim_unit : project_id
    dim_unit ||--o{ fct_invoices : unit_id
    dim_account ||--o{ fct_budget : account_code
    dim_account ||--o{ fct_spend : account_code
    dim_account ||--o{ fct_invoices : account_code
    dim_date ||--o{ fct_budget : budget_month
    dim_date ||--o{ fct_spend : spend_month
    dim_date ||--o{ fct_invoices : billing_month
```

| Fact | Grain |
| --- | --- |
| `fct_budget` | project × account × month |
| `fct_spend` | one approved spending request |
| `fct_invoices` | one invoice, with paid and outstanding amounts, days overdue and aging bucket |

## Data quality

55 dbt tests run on every build, in CI too:

- `unique`, `not_null`, `relationships` and `accepted_values` on keys and status columns
- custom generic tests: `non_negative` and `unique_combination` (grain checks on facts and reports)
- singular tests: approved spending reconciles to the budget report, and no invoice is paid above its billed amount after de-duplication

The source data includes the problems a real finance team's exports have: account codes typed with spaces and lower case, statuses in mixed case, the same payment exported twice, and a budget stored one column per month. The reconciliation test caught a real bug while building this: spending requests dated after the reporting date.

## Business logic

- **Revenue actual** = amount billed in the month. **Expense actual** = approved spending requested in the month.
- **Budget status**: an expense over 105% of budget is *Over budget*; revenue under 95% of target is *Below target*.
- **Cash flow**: cash in = payments received; cash out = approved spending by approval month; running total per project.
- **Aging** as of `var('as_of_date')` (default 2026-12-15): Not due, 1-30, 31-90 and over 90 days past due.

## Run it

```bash
python -m venv .venv
.venv\Scripts\activate            # macOS/Linux: source .venv/bin/activate
pip install -r requirements.txt

python scripts/generate_data.py   # synthetic CSVs in data/raw
python scripts/load_raw.py        # load into warehouse.duckdb, schema raw
dbt build --profiles-dir .        # 18 models + 55 tests
dbt docs generate --profiles-dir . && dbt docs serve --profiles-dir .

python scripts/export_for_powerbi.py   # CSVs in exports/ for Power BI
```

Change the reporting date: `dbt build --profiles-dir . --vars "as_of_date: '2026-06-30'"`.

### Snowflake

1. `pip install dbt-snowflake`
2. Run `scripts/snowflake_load.sql` (upload the CSVs with `PUT` first).
3. Set `SNOWFLAKE_ACCOUNT`, `SNOWFLAKE_USER`, `SNOWFLAKE_PASSWORD` (and optionally role, warehouse, database).
4. `dbt build --profiles-dir . --target snowflake`

The models use dbt's cross-database macros (`date_trunc`, `datediff`, `date_spine`), so the same SQL runs on both.

## Power BI

Load the CSVs from `exports/` and relate the facts and reports to `dim_project` (`project_id`), `dim_account` (`account_code`) and `dim_date` (`date_day`). Suggested pages:

1. **Budget vs. actual**: variance by project and account group, highlighted by `budget_status`
2. **Cash flow**: monthly cash in, cash out and cumulative net cash per project
3. **Receivables**: outstanding amount by aging bucket and project

# Property Finance Data Warehouse

[![CI](https://github.com/Handae1803/property-finance-dwh/actions/workflows/dbt.yml/badge.svg)](https://github.com/Handae1803/property-finance-dwh/actions/workflows/dbt.yml)
[![dbt docs](https://img.shields.io/badge/dbt%20docs-live-FF694B?logo=dbt&logoColor=white)](https://handae1803.github.io/property-finance-dwh/)
![dbt](https://img.shields.io/badge/dbt-1.12-FF694B?logo=dbt&logoColor=white)
![DuckDB](https://img.shields.io/badge/DuckDB-local-FFF000?logo=duckdb&logoColor=black)
![Snowflake](https://img.shields.io/badge/Snowflake-target-29B5E8?logo=snowflake&logoColor=white)
[![License: MIT](https://img.shields.io/badge/license-MIT-blue.svg)](LICENSE)

An ELT data warehouse for a property management company that runs **7 residential buildings (1,508 apartments)**. It turns budget workbooks, spending requests and billing exports into a tested star schema and three finance reports (**budget vs. actual**, **monthly cash flow** and **receivable aging**) that feed a Power BI dashboard (stored as a Power BI Project, so the model and DAX are versioned too).

Built with **dbt** on **DuckDB** locally, with a **Snowflake** target that uses the same SQL. All data is synthetic.

**[Browse the dbt docs and lineage graph →](https://handae1803.github.io/property-finance-dwh/)**

## The problem

The finance team tracked budgets in a workbook with one column per month. Building managers raised spending requests with codes typed by hand, and the billing system exported payments that sometimes appeared twice. Every month someone reconciled the three by hand to answer three questions:

1. Which buildings and cost lines are over budget?
2. How much cash came in and went out, per building, per month?
3. Who owes money, and for how long?

This project answers them from one tested model that refreshes in seconds.

## Architecture

```mermaid
flowchart LR
    subgraph Sources
        A1[Budget workbook]
        A2[Spend requests]
        A3[Billing exports]
    end
    Sources -->|load_raw.py / COPY INTO| R[(raw)]
    R --> S[staging<br/>type · clean · dedupe · unpivot]
    S --> I[intermediate<br/>invoice payments]
    S --> SN[snapshots<br/>SCD2 project history]
    S --> C[core<br/>conformed dimensions]
    I --> F[finance<br/>facts + reports]
    C --> F
    F -->|export_for_powerbi.py| P[Power BI dashboard]
```

| Layer | Materialization | Models | What happens |
| --- | --- | --- | --- |
| `raw` | table | 7 sources | Files land as text, untouched, with a `_loaded_at` timestamp |
| `staging` | view | `stg_*` | Cast types, trim and upper-case hand-typed codes, drop duplicate payments, unpivot the 12 budget month columns |
| `intermediate` | view | `int_invoice_payments` | Roll payments up to each invoice as of the reporting date |
| `snapshots` | snapshot | `snp_projects` | Type 2 history of building master data (fee per m², unit count) |
| `core` | table | `dim_date`, `dim_project`, `dim_unit`, `dim_account` | Conformed dimensions, contract-enforced |
| `finance` | table / incremental | `fct_budget`, `fct_spend`, `fct_invoices`, `fct_payments` | Facts at their natural grain, contract-enforced |
| `finance` | table | `rpt_budget_vs_actual`, `rpt_cashflow_monthly`, `rpt_receivable_aging` | Report tables for the dashboard |

## Star schema

```mermaid
erDiagram
    dim_project ||--o{ dim_unit : project_id
    dim_project ||--o{ fct_budget : project_id
    dim_project ||--o{ fct_spend : project_id
    dim_project ||--o{ fct_invoices : project_id
    dim_project ||--o{ fct_payments : project_id
    dim_unit ||--o{ fct_invoices : unit_id
    fct_invoices ||--o{ fct_payments : invoice_id
    dim_account ||--o{ fct_budget : account_code
    dim_account ||--o{ fct_spend : account_code
    dim_account ||--o{ fct_invoices : account_code
    dim_date ||--o{ fct_budget : budget_month
    dim_date ||--o{ fct_spend : spend_month
    dim_date ||--o{ fct_invoices : billing_month
    dim_date ||--o{ fct_payments : payment_month
```

| Fact | Grain | Notes |
| --- | --- | --- |
| `fct_budget` | project × account × month | Unpivoted from the workbook layout |
| `fct_spend` | one approved spending request | Booked in the month requested |
| `fct_invoices` | one invoice | Paid and outstanding amounts, days overdue, aging bucket |
| `fct_payments` | one payment | Incremental, `delete+insert` with a 7-day lookback for late payments |

## Engineering practices

| Practice | Where |
| --- | --- |
| **Model contracts**: column names and types enforced at build time | All `dim_*` and `fct_*` models |
| **Unit tests**: business rules tested on hand-written inputs | Aging bucket boundaries, budget status thresholds, payment de-duplication |
| **Data tests**: 54 tests, `unique`, `not_null`, `relationships`, `accepted_values` plus custom generic tests `non_negative` and `unique_combination` | Every layer |
| **Singular tests**: spending reconciles to the budget report; no invoice paid above its billed amount | `tests/` |
| **Incremental model** with a lookback window for late-arriving data | `fct_payments` |
| **Snapshot (SCD Type 2)** on building master data | `snapshots/snp_projects.yml` |
| **Source freshness**: warn after 24 h, error after 72 h | `models/staging/_sources.yml` |
| **Exposure**: the Power BI dashboard is declared, so its upstream lineage shows in the docs | `models/exposures.yml` |
| **Linting**: SQLFluff with the dbt templater, in CI and as a pre-commit hook | `.sqlfluff`, `.pre-commit-config.yaml` |
| **CI/CD**: lint, freshness, full build, a second incremental run, then publish the docs site to GitHub Pages | `.github/workflows/dbt.yml` |
| **Cross-database SQL**: `dbt.date_trunc`, `dbt.datediff`, `dbt.dateadd`, `dbt.date_spine`, so the same models run on DuckDB and Snowflake | All models |

The source data includes the problems a real finance team's exports have: account codes typed with spaces and in lower case, statuses in mixed case, the same payment exported twice, and a budget stored one column per month. The reconciliation test caught a real bug while building this: spending requests dated after the reporting date.

## Business rules

- **Revenue actual** = amount billed in the month. **Expense actual** = approved spending requested in the month.
- **Budget status**: an expense above 105% of budget is *Over budget*; revenue below 95% of target is *Below target*; anything else is *On track*.
- **Cash flow**: cash in = payments received; cash out = approved spending by approval month; running total per building.
- **Aging** as of `var('as_of_date')` (default 2026-12-15): *Not due*, *1-30*, *31-90* and *Over 90 days* past due.

## Sample output

FY2026 to 15 December, all 7 buildings (VND billion):

| | Budget | Actual |
| --- | ---: | ---: |
| Revenue | 35.69 | 33.84 |
| Expense | 30.65 | 29.44 |

Data volume: 1,508 apartments, 53k invoices, 50k payments, 2.7k spending requests.

## Run it

```bash
python -m venv .venv
source .venv/bin/activate            # Windows: .venv\Scripts\activate
pip install -r requirements-dev.txt

make data      # generate synthetic exports and load the raw schema
make build     # snapshot, 19 models, 54 data tests, 3 unit tests
make lint      # SQLFluff
make docs      # docs site with the lineage graph
make export    # CSVs in exports/ for Power BI
```

Without `make`, run the commands listed in the [Makefile](Makefile). Change the reporting date with `dbt build --profiles-dir . --vars "as_of_date: '2026-06-30'"`.

### Snowflake

1. `pip install dbt-snowflake~=1.12.0`
2. Upload the CSVs and run [`scripts/snowflake_load.sql`](scripts/snowflake_load.sql).
3. Set `SNOWFLAKE_ACCOUNT`, `SNOWFLAKE_USER`, `SNOWFLAKE_PASSWORD` (and optionally role, warehouse, database).
4. `dbt build --profiles-dir . --target snowflake`

## Power BI

The dashboard is a **Power BI Project** (`powerbi/PropertyFinance.pbip`): the semantic model is stored as TMDL and the report as PBIR, so every table, relationship, DAX measure and visual is plain text, reviewed in Git like the dbt models.

```mermaid
erDiagram
    Project ||--o{ Budget : "Project ID"
    Project ||--o{ Spend : "Project ID"
    Project ||--o{ Invoices : "Project ID"
    Project ||--o{ Payments : "Project ID"
    Account ||--o{ Budget : "Account Code"
    Account ||--o{ Spend : "Account Code"
    Account ||--o{ Invoices : "Account Code"
    Date ||--o{ Budget : "Budget Month"
    Date ||--o{ Spend : "Spend Month (active), Approved Date (inactive)"
    Date ||--o{ Invoices : "Billing Month"
    Date ||--o{ Payments : "Payment Month"
```

| Page | Shows | Key DAX |
| --- | --- | --- |
| Budget vs Actual | Revenue achievement, expense variance, budget vs actual by month, variance by account | `Revenue Achievement %`, `Expense Variance %`, `Over Budget Lines` (counts project × account × month cells over 105%) |
| Cash Flow | Cash in vs out by month, cumulative net cash, totals by building | `Cash Out` uses `USERELATIONSHIP` on the inactive approval-date relationship; `Cumulative Net Cash Flow` is a running total |
| Receivables | Outstanding by aging bucket and building, apartments with unpaid balances | `Overdue 90+`, `Collection Rate`, `Units with Debt` |

To open it:

1. `make data build export` (writes the CSVs to `exports/`).
2. Open `powerbi/PropertyFinance.pbip` in Power BI Desktop.
3. **Home → Transform data → Edit parameters**: set `DataFolder` to the full path of `exports\` (keep the trailing backslash), then **Refresh**.

## Project structure

```
├── .github/workflows/dbt.yml   CI: lint → build → publish docs
├── analyses/                   ad hoc SQL (top overdue apartments)
├── macros/                     clean_code, schema naming, custom generic tests
├── powerbi/                    Power BI Project: TMDL model + DAX, PBIR report
├── models/
│   ├── staging/                stg_* views, sources, freshness, unit tests
│   ├── intermediate/           int_invoice_payments
│   ├── marts/core/             dimensions (contracts)
│   ├── marts/finance/          facts, reports, unit tests
│   ├── docs.md                 shared doc blocks for business rules
│   └── exposures.yml           Power BI dashboard
├── snapshots/                  snp_projects (SCD2)
├── scripts/                    generate, load, export, Snowflake DDL
└── tests/                      singular reconciliation tests
```

## License

[MIT](LICENSE)

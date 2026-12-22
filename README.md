# Property Finance Data Warehouse

[![CI](https://github.com/Handae1803/property-finance-dwh/actions/workflows/dbt.yml/badge.svg)](https://github.com/Handae1803/property-finance-dwh/actions/workflows/dbt.yml)
[![dbt docs](https://img.shields.io/badge/dbt%20docs-live-FF694B?logo=dbt&logoColor=white)](https://handae1803.github.io/property-finance-dwh/)
![dbt](https://img.shields.io/badge/dbt-1.12-FF694B?logo=dbt&logoColor=white)
![DuckDB](https://img.shields.io/badge/DuckDB-local-FFF000?logo=duckdb&logoColor=black)
![Snowflake](https://img.shields.io/badge/Snowflake-target-29B5E8?logo=snowflake&logoColor=white)
[![License: MIT](https://img.shields.io/badge/license-MIT-blue.svg)](LICENSE)

![Power BI overview page](docs/images/overview.png)

An ELT data warehouse for a property management company that runs **7 residential buildings (1,508 apartments)**. The source tables follow the layout of the operations hub the finance team works in: a budget catalog of **revenue (DOANH THU) and expense (CHI PHÍ) codes**, budget lines with one column per month, spending requests, and what each apartment owes per fee month. dbt turns them into a tested star schema and reports on **revenue and expense against budget**, **cash flow (actual and forecast)**, **receivables** and **collection rate**, which feed a Power BI dashboard stored as a Power BI Project, so the model and DAX are versioned too.

Built with **dbt** on **DuckDB** locally, with a **Snowflake** target that uses the same SQL. All names and numbers are synthetic.

**[Browse the dbt docs and lineage graph →](https://handae1803.github.io/property-finance-dwh/)**

## The problem

Budgets were planned per building and per catalog code, a year at a time, twelve month columns per line. Spending requests were raised against those lines, with codes typed by hand. Billing was imported each month as a file per building, sometimes twice. Every month someone reconciled the three to answer:

1. Is each building on track against its revenue target and its expense budget?
2. How much cash came in and went out, and how does it compare with the forecast?
3. Who owes money, for how long, and how much of each month's billing has been collected?

This project answers them from one tested model that refreshes in seconds.

## Architecture

```mermaid
flowchart LR
    subgraph Hub["Operations hub (PostgreSQL)"]
        A1[budget catalog<br/>budgets t1..t12]
        A2[spends]
        A3[debts · debt fees<br/>fee periods]
        A4[cash-flow forecast]
    end
    Hub -->|load_raw.py / COPY INTO| R[(raw)]
    R --> S[staging<br/>type · clean · unpivot<br/>drop drafts and re-imports]
    SE[seeds<br/>fee → code map<br/>report groups] --> I
    S --> I[intermediate<br/>billing lines]
    S --> SN[snapshots<br/>SCD2 project history]
    S --> C[core<br/>conformed dimensions]
    I --> F[finance<br/>facts + reports]
    C --> F
    F -->|export_for_powerbi.py| P[Power BI dashboard]
```

| Layer | Materialization | Models | What happens |
| --- | --- | --- | --- |
| `raw` | table | 9 sources | Hub tables land as text, untouched, with a `_loaded_at` timestamp |
| `seeds` | table | `fee_code_map`, `report_groups` | Map billing fee names to revenue codes; name and order the cash-flow report lines |
| `staging` | view | `stg_*` | Cast types, clean hand-typed codes, keep approved budget lines, unpivot `t1..t12`, drop soft-deleted debt re-imports |
| `intermediate` | view | `int_billing_lines` | Fee lines of live debts, mapped to their revenue code |
| `snapshots` | snapshot | `snp_projects` | Type 2 history of building master data (fee per m², unit count) |
| `core` | table | `dim_date`, `dim_project`, `dim_unit`, `dim_budget_code` | Conformed dimensions, contract-enforced |
| `finance` | table / incremental | `fct_budget`, `fct_spend`, `fct_billing`, `fct_receivables`, `fct_fee_periods`, `fct_cashflow_forecast` | Facts at their natural grain |
| `finance` | table | `rpt_budget_vs_actual`, `rpt_cashflow_monthly`, `rpt_receivable_aging`, `rpt_collection_monthly` | Report tables for the dashboard |

## Star schema

```mermaid
erDiagram
    dim_project ||--o{ dim_unit : project_id
    dim_project ||--o{ fct_budget : project_id
    dim_project ||--o{ fct_spend : project_id
    dim_project ||--o{ fct_receivables : project_id
    dim_project ||--o{ fct_fee_periods : project_id
    dim_unit ||--o{ fct_receivables : unit_id
    fct_receivables ||--o{ fct_billing : debt_id
    dim_budget_code ||--o{ fct_budget : budget_code
    dim_budget_code ||--o{ fct_spend : budget_code
    dim_budget_code ||--o{ fct_billing : budget_code
    dim_date ||--o{ fct_budget : budget_month
    dim_date ||--o{ fct_spend : spend_month
    dim_date ||--o{ fct_receivables : fee_month
    dim_date ||--o{ fct_fee_periods : fee_month
```

| Fact | Grain | Notes |
| --- | --- | --- |
| `fct_budget` | building × code × month | Approved lines only, unpivoted from `t1..t12` |
| `fct_spend` | one spending request | Incremental, `delete+insert`, reprocesses the last 2 months (requests are approved late) |
| `fct_billing` | one fee line of a debt | Management fee, car and motorbike parking; billing by code |
| `fct_receivables` | apartment × fee month | Billed, collected, remaining, days overdue, aging bucket, months owed per apartment |
| `fct_fee_periods` | building × fee month | Roll-forward: opening + billed − collected = closing |
| `fct_cashflow_forecast` | building × month × budget group | Expected receipts and payments |

`dim_budget_code` carries the catalog hierarchy: **section** (Revenue / Expense) → **group** (e.g. *Service contracts*) → **item** (e.g. *Security contract*), plus the cash-flow report line (*A. Operating receipts*, *B.I Management & administration* … *B.VI Contingency*) and the fund.

## Engineering practices

| Practice | Where |
| --- | --- |
| **Model contracts**: column names and types enforced at build time | All `dim_*` and the main `fct_*` models |
| **Unit tests**: business rules tested on hand-written inputs | Month unpivot and approved-only filter, soft-deleted re-imports, aging boundaries, revenue vs. expense budget flags |
| **Data tests**: 60 generic tests, `unique`, `not_null`, `relationships`, `accepted_values` plus custom `non_negative` and `unique_combination` | Every layer |
| **Singular tests**: the hub's monthly roll-forward agrees with the apartment-level debts; fee lines add up to each debt; spending reconciles to the budget report | `tests/` |
| **Incremental model** with a lookback window for late approvals | `fct_spend` |
| **Snapshot (SCD Type 2)** on building master data | `snapshots/snp_projects.yml` |
| **Seeds** for reference mappings kept in Git | `seeds/` |
| **Source freshness**: warn after 24 h, error after 72 h | `models/staging/_sources.yml` |
| **Exposure**: the Power BI dashboard is declared, so its upstream lineage shows in the docs | `models/exposures.yml` |
| **Linting**: SQLFluff with the dbt templater, in CI and as a pre-commit hook | `.sqlfluff`, `.pre-commit-config.yaml` |
| **CI/CD**: lint, freshness, full build, a second incremental run, then publish the docs site to GitHub Pages | `.github/workflows/dbt.yml` |
| **Cross-database SQL**: `dbt.datediff`, `dbt.dateadd`, `dbt.date_spine`, so the same models run on DuckDB and Snowflake | All models |

The source data has the problems real hub exports have: codes typed with spaces and in lower case, statuses in mixed case, draft and deleted budget lines next to approved ones, the same apartment-month imported twice with the old copy soft-deleted, and blank money cells.

## Business rules

- **Revenue actual** = cash received in the month, late payments for earlier months included (a June fee paid in July counts in July), split across fee codes by the billing mix. **Expense actual** = approved spending for the month.
- **Budget status**: an expense code above 105% of budget is *Over budget*; a revenue code below 95% of target is *Below target*; anything else is *On track*.
- **Cash flow**: cash in = fees collected in the month (prepayments included); cash out = approved spending; forecast from the hub's cash-flow plan.
- **Receivables**: fees fall due on the 15th of the fee month and are aged on `var('as_of_date')` (default 2026-12-31): *Not due*, *1-30*, *31-90*, *Over 90 days*. As on the hub, each apartment is also banded by the number of fee months it still owes: *1-3*, *4-6*, *over 6 months*.
- **Collection rate** = collected ÷ billed for the fee months in view.

## Sample output

FY2026, all 7 buildings (VND billion):

| | Budget | Actual |
| --- | ---: | ---: |
| Revenue | 40.37 | 38.83 |
| Expense | 37.43 | 33.99 |

Collection rate: 98.8% of 2025 billing, 92.6% of 2026 billing so far; 3.63 bn outstanding, of which 1.31 bn sits with 26 apartments that owe more than 6 months. Billing history starts in July 2024, so arrears carry into the reporting window. Data volume: 1,508 apartments, 449 budget lines, 4.8k spending requests, 45.2k apartment-month debts with 113k fee lines.

## Run it

```bash
python -m venv .venv
source .venv/bin/activate            # Windows: .venv\Scripts\activate
pip install -r requirements-dev.txt

make data      # generate synthetic hub tables and load the raw schema
make build     # seeds, snapshot, 24 models, 63 data tests, 4 unit tests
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
    Project ||--o{ "Budget vs Actual" : "Project ID"
    Project ||--o{ "Cash Flow" : "Project ID"
    Project ||--o{ Receivables : "Project ID"
    Project ||--o{ "Fee Periods" : "Project ID"
    "Budget Code" ||--o{ "Budget vs Actual" : Code
    Date ||--o{ "Budget vs Actual" : "Month Start"
    Date ||--o{ "Cash Flow" : "Month Start"
    Date ||--o{ Receivables : "Fee Month"
    Date ||--o{ "Fee Periods" : "Fee Month"
    Receivables ||--o{ "Fee Lines" : "Debt ID"
```

Six pages on a 1600 × 900 canvas, each with a year and a building slicer. Cards show amounts in billions with two decimals; tables show VND millions.

| Page | Shows | Key DAX |
| --- | --- | --- |
| Overview | Revenue, expense, surplus, cash in, collection rate, outstanding; monthly revenue vs. expense; expense mix (donut); cumulative net cash; collection rate gauge against a 95% target; table by building | `Net Surplus`, `Cumulative Net Cash Flow` (running total over the selected period) |
| Revenue & Expense | Revenue against budget and expense against budget by month (two line charts); matrix by section → group → item; expense by report group with data labels | `Budget Net` / `Actual Net` give the planned and actual surplus on the matrix total instead of adding revenue to expense |
| Cash Flow | Cash in vs. out by month, actual vs. forecast net cash flow, net cash flow by building | `Forecast Net` |
| Receivables | Outstanding by age (donut, green → red), by building and age, billed vs. collected with the debt balance, apartments that owe the most | `Debt Balance` (closing balance of the last month in view), `Overdue 90+` |
| Collection | Billed vs. collected by fee month with the collection rate, gauge against the target, rate by building | `Collection Rate`, `Paid-in-Full Rate` |
| Debt Monitor | The hub's debt screen: apartments by months owed, outstanding by fee, month-end debt balance, building × months-owed matrix, prepayments | `Change vs Last Month`, `Outstanding by Fee`, `Prepaid` |

### Screenshots

| | |
| --- | --- |
| **Revenue & Expense** ![Revenue and expense vs budget](docs/images/revenue-expense.png) | **Cash Flow** ![Cash flow](docs/images/cash-flow.png) |
| **Receivables** ![Receivables](docs/images/receivables.png) | **Collection** ![Collection rate](docs/images/collection.png) |
| **Debt Monitor** ![Debt monitor](docs/images/debt-monitor.png) | **Overview** ![Overview](docs/images/overview.png) |

To open it:

1. `make data build export` (writes the CSVs to `exports/`).
2. Open `powerbi/PropertyFinance.pbip` in Power BI Desktop.
3. **Home → Transform data → Edit parameters**: set `DataFolder` to the full path of `exports\` (keep the trailing backslash), then **Refresh**.

## Project structure

```
├── .github/workflows/dbt.yml   CI: lint → build → publish docs
├── analyses/                   ad hoc SQL (top overdue apartments)
├── docs/images/                dashboard screenshots
├── macros/                     clean_code, schema naming, custom generic tests
├── powerbi/                    Power BI Project: TMDL model + DAX, PBIR report (01_overview … 06_debt_monitor)
├── models/
│   ├── staging/                stg_* views, sources, freshness, unit tests
│   ├── intermediate/           int_billing_lines
│   ├── marts/core/             dimensions (contracts)
│   ├── marts/finance/          facts, reports, unit tests
│   ├── docs.md                 shared doc blocks for business rules
│   └── exposures.yml           Power BI dashboard
├── snapshots/                  snp_projects (SCD2)
├── scripts/                    generate, load, export, Snowflake DDL
├── seeds/                      fee name → revenue code, report groups
└── tests/                      singular reconciliation tests
```

## License

[MIT](LICENSE)

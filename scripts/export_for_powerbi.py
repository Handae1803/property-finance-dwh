"""Export the dimension, fact and report tables to CSV for Power BI.

Power BI Desktop: Get data > Folder > exports/, or load each CSV.
Relationships: fct_* and rpt_* -> dim_project (project_id), dim_account (account_code),
dim_date (month_start / billing_month / spend_month -> date_day).

Usage: python scripts/export_for_powerbi.py [--db warehouse.duckdb] [--out exports]
"""

from __future__ import annotations

import argparse
from pathlib import Path

import duckdb

TABLES = [
    "core.dim_date", "core.dim_project", "core.dim_unit", "core.dim_account",
    "finance.fct_budget", "finance.fct_spend", "finance.fct_invoices", "finance.fct_payments",
    "finance.rpt_budget_vs_actual", "finance.rpt_cashflow_monthly", "finance.rpt_receivable_aging",
]


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--db", default="warehouse.duckdb")
    ap.add_argument("--out", default="exports")
    args = ap.parse_args()
    out = Path(args.out)
    out.mkdir(exist_ok=True)
    con = duckdb.connect(args.db, read_only=True)
    for table in TABLES:
        path = out / f"{table.split('.')[1]}.csv"
        con.execute(f"copy {table} to '{path.as_posix()}' (header, delimiter ',')")
        print(f"{path}")
    con.close()


if __name__ == "__main__":
    main()

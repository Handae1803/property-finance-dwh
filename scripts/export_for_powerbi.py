"""Export the dimension, fact and report tables to CSV for Power BI.

Power BI Desktop: Get data > Folder > exports/, or load each CSV.
Relationships: facts -> dim_project (project_id), dim_budget_code (budget_code),
dim_date (month columns -> date_day).

Usage: python scripts/export_for_powerbi.py [--db warehouse.duckdb] [--out exports]
"""

from __future__ import annotations

import argparse
from pathlib import Path

import duckdb

TABLES = [
    "core.dim_date", "core.dim_project", "core.dim_unit", "core.dim_budget_code",
    "finance.fct_receivables", "finance.fct_billing", "finance.fct_fee_periods",
    "finance.rpt_budget_vs_actual", "finance.rpt_cashflow_monthly",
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

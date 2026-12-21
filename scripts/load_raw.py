"""Load the raw CSV exports into the `raw` schema of the local DuckDB warehouse.

This is the "EL" of ELT: files land as-is (all columns as text), and dbt does
the typing and cleaning in the staging layer. For Snowflake, see
scripts/snowflake_load.sql, which does the same with a stage and COPY INTO.

Usage: python scripts/load_raw.py [--src data/raw] [--db warehouse.duckdb]
"""

from __future__ import annotations

import argparse
from pathlib import Path

import duckdb


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--src", default="data/raw")
    ap.add_argument("--db", default="warehouse.duckdb")
    args = ap.parse_args()

    con = duckdb.connect(args.db)
    con.execute("create schema if not exists raw")
    for csv in sorted(Path(args.src).glob("*.csv")):
        table = csv.stem
        con.execute(
            f"create or replace table raw.{table} as "
            f"select *, current_timestamp as _loaded_at "
            f"from read_csv(?, header = true, all_varchar = true)",
            [str(csv)],
        )
        rows = con.execute(f"select count(*) from raw.{table}").fetchone()[0]
        print(f"raw.{table:<16} {rows:>7,} rows")
    con.close()


if __name__ == "__main__":
    main()

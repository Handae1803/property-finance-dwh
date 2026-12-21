"""Generate synthetic source data for a property management company.

Seven residential buildings, ~1,560 apartments, two fiscal years (2025-2026).
The files mimic what the finance team exports from spreadsheets and the
billing system, including a few typical quality issues that the staging
layer has to clean:

- account codes and statuses typed with stray spaces and mixed case
- payments exported twice (duplicate rows)
- budget lines stored wide, one column per month (as in the budget workbook)

Usage: python scripts/generate_data.py [--out data/raw] [--seed 42]
"""

from __future__ import annotations

import argparse
import calendar
import csv
import random
from datetime import date, timedelta
from pathlib import Path

YEARS = [2025, 2026]
AS_OF = date(2026, 12, 15)

PROJECTS = [
    # id, name, district, handover, blocks, floors, units per floor, fee per m2 (VND)
    ("SUN", "Sunrise Tower", "Thu Duc", "2019-06-01", 2, 25, 6, 16500),
    ("LAK", "Lakeview Residence", "District 7", "2018-03-15", 2, 20, 6, 15000),
    ("MAP", "Maple Court", "Binh Thanh", "2020-09-01", 1, 22, 8, 17000),
    ("HAR", "Harbor Point", "District 4", "2017-11-20", 2, 18, 6, 13500),
    ("CEN", "Central Plaza", "District 1", "2021-01-10", 1, 30, 6, 22000),
    ("GRE", "Green Home", "Go Vap", "2016-05-05", 3, 12, 6, 9500),
    ("RIV", "Riverside Garden", "District 2", "2022-04-01", 2, 15, 6, 18500),
]

ACCOUNTS = [
    # code, name, type, group
    ("R100", "Management fee", "revenue", "Operating revenue"),
    ("R110", "Parking fee", "revenue", "Operating revenue"),
    ("R190", "Other income", "revenue", "Other revenue"),
    ("E200", "Staff salaries", "expense", "Personnel"),
    ("E210", "Security service", "expense", "Outsourced services"),
    ("E220", "Cleaning service", "expense", "Outsourced services"),
    ("E230", "Landscaping", "expense", "Outsourced services"),
    ("E300", "Common area electricity", "expense", "Utilities"),
    ("E310", "Common area water", "expense", "Utilities"),
    ("E400", "Elevator maintenance", "expense", "Maintenance"),
    ("E410", "Fire safety maintenance", "expense", "Maintenance"),
    ("E420", "Repairs", "expense", "Maintenance"),
    ("E500", "Office and admin", "expense", "Administration"),
    ("E510", "Community events", "expense", "Administration"),
    ("E600", "Equipment purchase", "expense", "Capital expenditure"),
]

VENDORS = {
    "E210": ["Guardian Security JSC", "SafeHome Services"],
    "E220": ["CleanPro Vietnam", "Sparkle Facility"],
    "E230": ["GreenLeaf Landscaping"],
    "E300": ["City Power Company"],
    "E310": ["City Water Supply"],
    "E400": ["LiftCare Engineering"],
    "E410": ["FireSafe Technical"],
    "E420": ["QuickFix Maintenance", "BuildRight Repairs"],
    "E500": ["OfficeMart", "PrintHub"],
    "E510": ["EventBox"],
    "E600": ["TechSupply Co", "OfficeMart"],
    "E200": ["Payroll"],
}


def months(year: int):
    return [date(year, m, 1) for m in range(1, 13)]


def messy(code: str, rng: random.Random) -> str:
    """Return a code as a person might type it into a sheet."""
    roll = rng.random()
    if roll < 0.05:
        return f" {code.lower()}"
    if roll < 0.10:
        return f"{code} "
    return code


def write(path: Path, header: list[str], rows: list[list]):
    path.parent.mkdir(parents=True, exist_ok=True)
    with path.open("w", newline="", encoding="utf-8") as f:
        w = csv.writer(f)
        w.writerow(header)
        w.writerows(rows)
    print(f"{path.name:<22} {len(rows):>7,} rows")


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--out", default="data/raw")
    ap.add_argument("--seed", type=int, default=42)
    args = ap.parse_args()
    rng = random.Random(args.seed)
    out = Path(args.out)

    # Projects and units -------------------------------------------------
    project_rows, unit_rows = [], []
    unit_info = {}  # unit_id -> (project_id, area, has_car)
    for pid, name, district, handover, blocks, floors, per_floor, fee in PROJECTS:
        count = 0
        for b in range(blocks):
            block = chr(ord("A") + b)
            for fl in range(2, floors + 2):
                for n in range(1, per_floor + 1):
                    unit_id = f"{pid}-{block}{fl:02d}{n:02d}"
                    area = round(rng.choice([48, 56, 65, 72, 85, 98, 110, 125]) * rng.uniform(0.97, 1.03), 1)
                    unit_type = "1BR" if area < 60 else "2BR" if area < 90 else "3BR"
                    has_car = rng.random() < (0.25 if unit_type == "1BR" else 0.45 if unit_type == "2BR" else 0.7)
                    unit_rows.append([unit_id, pid, block, fl, n, area, unit_type])
                    unit_info[unit_id] = (pid, area, has_car)
                    count += 1
        project_rows.append([pid, name, district, "Ho Chi Minh City", handover, count, fee])
    write(out / "projects.csv",
          ["project_id", "project_name", "district", "city", "handover_date", "total_units", "mgmt_fee_per_m2"],
          project_rows)
    write(out / "units.csv", ["unit_id", "project_id", "block", "floor", "unit_no", "area_m2", "unit_type"], unit_rows)
    write(out / "accounts.csv", ["account_code", "account_name", "account_type", "account_group"],
          [list(a) for a in ACCOUNTS])

    # Billing: invoices and payments ------------------------------------
    fee_rate = {p[0]: p[7] for p in PROJECTS}
    invoice_rows, payment_rows = [], []
    payer_profile = {u: rng.random() for u in unit_info}  # low = slow payer
    inv_no = pay_no = 0
    project_revenue = {}  # (pid, year, month, account) -> billed amount
    for year in YEARS:
        for m in months(year):
            if m > AS_OF:
                continue
            due = m + timedelta(days=14)
            for unit_id, (pid, area, has_car) in unit_info.items():
                lines = [("R100", "management", round(area * fee_rate[pid], -3))]
                if has_car:
                    lines.append(("R110", "parking", 1_200_000))
                for account, fee_type, amount in lines:
                    inv_no += 1
                    invoice_id = f"INV{inv_no:07d}"
                    invoice_rows.append([invoice_id, unit_id, m.isoformat(), fee_type, amount, due.isoformat()])
                    key = (pid, year, m.month, account)
                    project_revenue[key] = project_revenue.get(key, 0) + amount
                    profile = payer_profile[unit_id]
                    if profile < 0.04:
                        continue  # chronic non-payer
                    delay = int(rng.expovariate(1 / (6 if profile > 0.3 else 40)))
                    paid_on = m + timedelta(days=3 + delay)
                    if paid_on > AS_OF:
                        continue
                    pay_no += 1
                    row = [f"PAY{pay_no:07d}", invoice_id, paid_on.isoformat(), amount,
                           rng.choice(["bank_transfer", "bank_transfer", "bank_transfer", "cash", "qr"])]
                    payment_rows.append(row)
                    if rng.random() < 0.004:
                        payment_rows.append(list(row))  # duplicate export
    write(out / "invoices.csv", ["invoice_id", "unit_id", "billing_month", "fee_type", "amount", "due_date"],
          invoice_rows)
    write(out / "payments.csv", ["payment_id", "invoice_id", "payment_date", "amount", "method"], payment_rows)

    # Budgets: one wide row per project, year and account ----------------
    units_per_project = {p[0]: r[5] for p, r in zip(PROJECTS, project_rows)}
    expense_base = {  # monthly amount per apartment, VND
        "E200": 520_000, "E210": 330_000, "E220": 220_000, "E230": 45_000, "E300": 180_000,
        "E310": 35_000, "E400": 80_000, "E410": 30_000, "E420": 55_000, "E500": 25_000,
    }
    budget_rows = []
    budget_lookup = {}
    for year in YEARS:
        inflation = 1.0 if year == 2025 else 1.05
        for pid, *_ in PROJECTS:
            n = units_per_project[pid]
            for code, _name, typ, _grp in ACCOUNTS:
                monthly = []
                for mo in range(1, 13):
                    if typ == "revenue":
                        billed = project_revenue.get((pid, 2025, mo, code), 0)
                        base = billed if billed else (n * 60_000 if code == "R190" else 0)
                        if code == "R190":
                            base = n * 8_000
                        amt = base * inflation
                    elif code == "E200":
                        amt = n * expense_base[code] * inflation * (2.0 if mo == 1 else 1.0)  # Tet bonus
                    elif code == "E510":
                        amt = (n * 40_000 if mo in (1, 6, 9, 12) else 0) * inflation
                    elif code == "E600":
                        amt = (n * 150_000 if mo in (3, 8) else 0) * inflation
                    else:
                        seasonal = 1.25 if code == "E300" and mo in (4, 5, 6) else 1.0
                        amt = n * expense_base[code] * inflation * seasonal
                    amt = round(amt, -4)
                    monthly.append(amt)
                    budget_lookup[(pid, year, mo, code)] = amt
                budget_rows.append([f"BUD-{year}-{pid}-{code}", pid, year, messy(code, rng),
                                    rng.choice(["Approved", "approved", "Approved "])] + monthly)
    write(out / "budget_lines.csv",
          ["budget_id", "project_id", "fiscal_year", "account_code", "status"] + [f"m{m:02d}" for m in range(1, 13)],
          budget_rows)

    # Spend requests: actual spending, some over budget, some rejected -----
    spend_rows = []
    req_no = 0
    project_bias = {p[0]: rng.uniform(0.9, 1.12) for p in PROJECTS}
    for year in YEARS:
        for m in months(year):
            if m > AS_OF:
                continue
            last_day = calendar.monthrange(m.year, m.month)[1]
            for pid, *_ in PROJECTS:
                for code, _name, typ, _grp in ACCOUNTS:
                    if typ != "expense":
                        continue
                    budget = budget_lookup[(pid, year, m.month, code)]
                    if budget == 0 and rng.random() > 0.05:
                        continue
                    target = (budget or units_per_project[pid] * 20_000) * project_bias[pid] * rng.uniform(0.82, 1.15)
                    pieces = 1 if code in ("E200", "E210", "E220", "E300", "E310") else rng.randint(1, 3)
                    for i in range(pieces):
                        req_no += 1
                        amount = round(target / pieces, -3)
                        req_date = min(date(m.year, m.month, rng.randint(1, last_day)), AS_OF)
                        roll = rng.random()
                        if m.year == AS_OF.year and m.month == AS_OF.month and roll < 0.35:
                            status, approved = "Pending", ""
                        elif roll < 0.03:
                            status, approved = "rejected", ""
                        else:
                            status = rng.choice(["Approved", "approved", " Approved"])
                            approved = min(req_date + timedelta(days=rng.randint(0, 5)), AS_OF).isoformat()
                        spend_rows.append([f"SR{req_no:06d}", pid, messy(code, rng), req_date.isoformat(), amount,
                                           status, approved, rng.choice(VENDORS[code]),
                                           f"{dict((a[0], a[1]) for a in ACCOUNTS)[code]} {m:%m/%Y}"])
    write(out / "spend_requests.csv",
          ["request_id", "project_id", "account_code", "request_date", "amount", "status", "approved_date",
           "vendor", "description"], spend_rows)


if __name__ == "__main__":
    main()

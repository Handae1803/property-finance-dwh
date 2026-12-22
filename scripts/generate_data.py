"""Generate synthetic source data for a property management company.

The files follow the table layout of a real operations hub (Supabase/PostgreSQL)
used to run seven residential buildings: a two-level budget catalog of revenue
(DOANH THU) and expense (CHI PHÍ) codes, budget lines stored with one column per
month (t1..t12), spending requests, unit-month debts with their fee lines, a
monthly debt roll-forward per building, and a cash-flow forecast. Every name and
number here is made up.

Quality issues the staging layer has to handle, as in the real exports:
- budget and spending codes typed with stray spaces and lower case
- draft and deleted budget lines next to the approved ones
- debt rows re-imported, with the old copy soft-deleted (removed = true)
- blank money cells, statuses in mixed case

Usage: python scripts/generate_data.py [--out data/raw] [--seed 42]
"""

from __future__ import annotations

import argparse
import csv
import random
from datetime import date, datetime, timedelta
from pathlib import Path

YEARS = [2025, 2026]
AS_OF = date(2026, 12, 31)
DEBT_START = date(2024, 7, 1)   # billing history starts before the reporting window, so arrears carry in
FORECAST_TO = date(2027, 6, 1)

PROJECTS = [
    # id, name, district, handover, blocks, floors, units per floor, management fee per m2 (VND)
    ("SUN", "Sunrise Tower", "Thu Duc", "2019-06-01", 2, 25, 6, 16500),
    ("LAK", "Lakeview Residence", "District 7", "2018-03-15", 2, 20, 6, 15000),
    ("MAP", "Maple Court", "Binh Thanh", "2020-09-01", 1, 22, 8, 17000),
    ("HAR", "Harbor Point", "District 4", "2017-11-20", 2, 18, 6, 13500),
    ("CEN", "Central Plaza", "District 1", "2021-01-10", 1, 30, 6, 22000),
    ("GRE", "Green Home", "Go Vap", "2016-05-05", 3, 12, 6, 9500),
    ("RIV", "Riverside Garden", "District 2", "2022-04-01", 2, 15, 6, 18500),
]

REV, EXP = "DOANH THU", "CHI PHÍ"
OPS, MAINT = "Vận hành", "Bảo trì"

# Budget catalog: group rows and leaf codes, as in the hub's catalog table.
GROUPS = [
    ("RM", "Management fee", REV), ("RPa", "Monthly parking revenue", REV), ("RO", "Other revenue", REV),
    ("RI", "Recovered common-area costs", REV),
    ("EMH", "Staff & management", EXP), ("EMA", "Office & administration", EXP),
    ("EMB", "Bank & audit", EXP), ("ESC", "Community & events", EXP), ("ESS", "Service contracts", EXP),
    ("ESI", "Insurance", EXP), ("ESM", "M&E operation", EXP), ("EEE", "Energy - Electricity", EXP),
    ("EEW", "Energy - Water", EXP), ("EED", "Energy - Diesel", EXP), ("ERLM", "Elevators", EXP),
    ("ERF", "Fire safety", EXP), ("ERA", "Air-conditioning", EXP),
    ("ERC", "CCTV", EXP), ("ERPS", "Pumps", EXP), ("ERST", "Structure & finishing works", EXP),
    ("EN", "Capital expenditure", EXP),
]
# leaf: code, name, parent, report_group, fund, weight (VND m per month for an average building), budget_type
LEAVES = [
    ("RM.AP", "Management fee - apartments", "RM", "A. Nguồn thu", OPS, None, "Monthly"),
    ("RPa.CA", "Car parking - monthly", "RPa", "A. Nguồn thu", OPS, None, "Monthly"),
    ("RPa.MO", "Motorbike parking - monthly", "RPa", "A. Nguồn thu", OPS, None, "Monthly"),
    ("RO.AD", "Advertising on common areas", "RO", "A. Nguồn thu", OPS, 15, "Monthly"),
    ("RO.RE", "Common-area rental", "RO", "A. Nguồn thu", OPS, 22, "Monthly"),
    ("RO.UT", "Utility recharge to tenants", "RO", "A. Nguồn thu", OPS, 9, "Monthly"),
    ("RO.IN", "Bank interest", "RO", "A. Nguồn thu", OPS, 3, "Monthly"),
    ("RI.CA", "Recovered common-area operating costs", "RI", "A. Nguồn thu", OPS, 12, "Monthly"),
    ("EMH.SA", "Salaries", "EMH", "B.I", OPS, 180, "Monthly"),
    ("EMH.SI", "Social insurance", "EMH", "B.I", OPS, 38, "Monthly"),
    ("EMH.BO", "Bonus & allowances", "EMH", "B.I", OPS, 15, "Monthly"),
    ("EMA.ST", "Stationery & printing", "EMA", "B.I", OPS, 4, "Monthly"),
    ("EMA.IT", "Phone, internet & software", "EMA", "B.I", OPS, 6, "Monthly"),
    ("EMB.BF", "Bank fees", "EMB", "B.I", OPS, 1.5, "Monthly"),
    ("EMB.AU", "Annual audit", "EMB", "B.I", OPS, 2.5, "Yearly"),
    ("ESC.EV", "Community events", "ESC", "B.II", OPS, 8, "Monthly"),
    ("ESS.CL", "Cleaning contract", "ESS", "B.II", OPS, 85, "Monthly"),
    ("ESS.SE", "Security contract", "ESS", "B.II", OPS, 110, "Monthly"),
    ("ESS.LA", "Landscaping contract", "ESS", "B.II", OPS, 18, "Monthly"),
    ("ESS.PC", "Pest control", "ESS", "B.II", OPS, 5, "Monthly"),
    ("ESI.FI", "Property insurance", "ESI", "B.II", OPS, 5, "Yearly"),
    ("ESM.CO", "M&E consumables", "ESM", "B.II", OPS, 12, "Monthly"),
    ("EEE.CA", "Common-area electricity", "EEE", "B.III", OPS, 95, "Monthly"),
    ("EEW.CA", "Common-area water", "EEW", "B.III", OPS, 14, "Monthly"),
    ("EED.GE", "Generator diesel", "EED", "B.III", OPS, 4, "Monthly"),
    ("ERLM.PM", "Elevator preventive maintenance", "ERLM", "B.IV", MAINT, 22, "Monthly"),
    ("ERLM.RP", "Elevator repairs", "ERLM", "B.IV", MAINT, 8, "Monthly"),
    ("ERF.PM", "Fire system preventive maintenance", "ERF", "B.IV", MAINT, 9, "Monthly"),
    ("ERF.RP", "Fire system repairs", "ERF", "B.IV", MAINT, 3, "Monthly"),
    ("ERA.PM", "Air-conditioner maintenance", "ERA", "B.IV", MAINT, 12, "Monthly"),
    ("ERC.RP", "CCTV repairs", "ERC", "B.IV", MAINT, 3, "Monthly"),
    ("ERPS.PM", "Pump maintenance", "ERPS", "B.IV", MAINT, 5, "Monthly"),
    ("ERST.RP", "Structure & finishes repairs", "ERST", "B.IV", MAINT, 10, "Monthly"),
    ("EN.EQ", "Equipment purchase", "EN", "B.V", OPS, 13, "Monthly"),
    ("E#", "Emergency contingency", "", "B.VI", OPS, 10, "Monthly"),
]

# Fee lines on the debts, named as the billing export names them; a dbt seed maps them to budget codes.
FEE_MGMT, FEE_CAR, FEE_MOTO = "Phí quản lý", "Phí gửi xe ô tô", "Phí gửi xe máy"
CAR_FEE, MOTO_FEE = 1_200_000, 120_000

VENDORS = {
    "EMH": ["Payroll"], "EMA": ["OfficeMart", "NetLink Telecom"], "EMB": ["City Bank", "Delta Audit Co"],
    "ESC": ["EventBox"], "ESS": ["CleanPro Vietnam", "Guardian Security JSC", "GreenLeaf Landscaping", "PestAway"],
    "ESI": ["SafeGuard Insurance"], "ESM": ["TechSupply Co"], "EEE": ["City Power Company"],
    "EEW": ["City Water Supply"], "EED": ["Fuel Express"], "ERLM": ["LiftCare Engineering"],
    "ERF": ["FireSafe Technical"], "ERA": ["CoolAir Services"], "ERC": ["VisionTech"], "ERPS": ["AquaPump"],
    "ERST": ["BuildRight Repairs"], "EN": ["TechSupply Co"], "E#": ["Various"],
}


def months(start: date, end: date):
    d = date(start.year, start.month, 1)
    while d <= end:
        yield d
        d = date(d.year + (d.month == 12), d.month % 12 + 1, 1)


def add_months(d: date, n: int) -> date:
    m = d.month - 1 + n
    return date(d.year + m // 12, m % 12 + 1, 1)


def messy(code: str, rng: random.Random) -> str:
    """A code as a person types it into a sheet."""
    roll = rng.random()
    if roll < 0.04:
        return f" {code.lower()}"
    if roll < 0.08:
        return f"{code} "
    return code


def season(code: str, m: int) -> float:
    """Monthly seasonality of a cost line."""
    if code == "EEE.CA":
        return 1.2 if m in (4, 5, 6, 7) else 0.9 if m in (12, 1) else 1.0
    if code == "EMH.BO":
        return 6.0 if m == 1 else 0.55
    if code == "ESC.EV":
        return 3.0 if m in (1, 9) else 0.6
    return 1.0


def write(path: Path, header: list[str], rows: list[list]):
    path.parent.mkdir(parents=True, exist_ok=True)
    with path.open("w", newline="", encoding="utf-8") as f:
        w = csv.writer(f)
        w.writerow(header)
        w.writerows(rows)
    print(f"{path.name:<24} {len(rows):>7,} rows")


def money(x: float) -> int:
    return int(round(x, -3))


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--out", default="data/raw")
    ap.add_argument("--seed", type=int, default=42)
    args = ap.parse_args()
    rng = random.Random(args.seed)
    out = Path(args.out)

    # Projects and units -------------------------------------------------
    project_rows, unit_rows, units = [], [], {}
    for pid, name, district, handover, blocks, floors, per_floor, fee in PROJECTS:
        count = 0
        for b in range(blocks):
            block = chr(ord("A") + b)
            for fl in range(2, floors + 2):
                for n in range(1, per_floor + 1):
                    code = f"{pid}-{block}{fl:02d}{n:02d}"
                    area = round(rng.choice([48, 56, 65, 72, 85, 98, 110, 125]) * rng.uniform(0.97, 1.03), 1)
                    utype = "1BR" if area < 60 else "2BR" if area < 90 else "3BR"
                    cars = 1 if rng.random() < {"1BR": 0.25, "2BR": 0.45, "3BR": 0.7}[utype] else 0
                    unit_rows.append([code, pid, block, fl, n, area, utype])
                    units[code] = {"pid": pid, "area": area, "cars": cars, "motos": rng.choice([1, 1, 2, 2, 2, 3]),
                                   "payer": rng.random(), "prepay": rng.random() < 0.08,
                                   "cycle": rng.randint(3, 8), "offset": rng.randint(0, 7)}
                    count += 1
        project_rows.append([pid, name, district, "Ho Chi Minh City", handover, count, fee])
    write(out / "projects.csv",
          ["project_id", "project_name", "district", "city", "handover_date", "total_units", "mgmt_fee_per_m2"],
          project_rows)
    write(out / "units.csv", ["unit_id", "project_id", "block", "floor", "unit_no", "area_m2", "unit_type"], unit_rows)

    # Budget catalog -----------------------------------------------------
    cat_rows, order = [], 0
    for gcode, gname, kind in GROUPS:
        order += 1
        cat_rows.append([gcode, gname, kind, gname, "", "", "true", order, "", ""])
        for code, name, parent, rgroup, fund, _, _ in LEAVES:
            if parent == gcode:
                order += 1
                cat_rows.append([code, name, kind, gname, f"FC.{code.replace('.', '')}", fund, "false", order,
                                 rgroup, parent])
    order += 1
    cat_rows.append(["E#", "Emergency contingency", EXP, "Contingency", "FC.EH", OPS, "false", order, "B.VI", ""])
    write(out / "budget_catalog.csv",
          ["code", "name", "kind", "group_name", "fast_code", "fund", "is_group", "sort_order", "report_group",
           "parent_code"],
          cat_rows)

    # Billing drivers per building (revenue budget and debts) ---------------
    fee_rate = {p[0]: p[7] for p in PROJECTS}
    proj_bill = {}
    for code, u in units.items():
        b = proj_bill.setdefault(u["pid"], {"RM.AP": 0, "RPa.CA": 0, "RPa.MO": 0, "units": 0})
        b["RM.AP"] += money(u["area"] * fee_rate[u["pid"]])
        b["RPa.CA"] += u["cars"] * CAR_FEE
        b["RPa.MO"] += u["motos"] * MOTO_FEE
        b["units"] += 1

    # Budgets: one row per building, year and leaf code, months in t1..t12 ------
    budget_rows, budget_index, bno = [], {}, 0
    weights = {c: w for c, _, _, _, _, w, _ in LEAVES if w is not None}
    exp_weight = sum(w for c, w in weights.items() if not c.startswith("R"))
    leaf_name = {c: n for c, n, *_ in LEAVES}
    leaf_type = {c: t for c, *_, t in LEAVES}
    for pid, *_ in PROJECTS:
        b = proj_bill[pid]
        billed_month = b["RM.AP"] + b["RPa.CA"] + b["RPa.MO"]
        for year in YEARS:
            growth = 1.0 if year == 2025 else 1.04
            plan = {}
            for code in ("RM.AP", "RPa.CA", "RPa.MO"):
                plan[code] = [b[code] * growth * 1.01] * 12
            # Other revenue (RO, RI) is in the catalog but not budgeted: the hub records no actuals for it.
            exp_total = billed_month * 0.93 * growth   # plan a surplus of about 8% of billing
            for code, w in weights.items():
                if code.startswith("R"):
                    continue
                base = exp_total * w / exp_weight
                if leaf_type[code] == "Yearly":
                    month = 3 if code == "EMB.AU" else 6
                    plan[code] = [base * 12 if m == month else 0 for m in range(1, 13)]
                else:
                    plan[code] = [base * season(code, m) for m in range(1, 13)]
            for code, values in plan.items():
                bno += 1
                bid = f"BG{bno:05d}"
                t = [money(v) for v in values]
                kind = REV if code.startswith("R") else EXP
                carry = money(rng.uniform(5, 40) * 1e6) if year == 2026 and code.startswith("ER") and rng.random() < 0.3 else ""
                spent = money(sum(t) * rng.uniform(0.6, 0.95)) if kind == EXP else ""
                created = datetime(year - 1, 12, rng.randint(1, 20), 9, 0)
                budget_rows.append([bid, pid, messy(code, rng), leaf_name[code], leaf_type[code], year, *t, carry,
                                    sum(t), spent, "", rng.choice(["approved", "Approved", "approved "]), kind,
                                    created.isoformat(sep=" "), "finance.lead"])
                budget_index[(pid, year, code)] = (bid, t)
                if rng.random() < 0.04:  # an earlier draft of the same line, never approved
                    bno += 1
                    budget_rows.append([f"BG{bno:05d}", pid, code, leaf_name[code], leaf_type[code], year,
                                        *[money(v * 1.15) for v in t], "", money(sum(t) * 1.15), "", "first draft",
                                        "draft", kind, (created - timedelta(days=10)).isoformat(sep=" "), "site.manager"])
                if rng.random() < 0.02:  # a deleted duplicate
                    bno += 1
                    budget_rows.append([f"BG{bno:05d}", pid, code, leaf_name[code], leaf_type[code], year,
                                        *t, "", sum(t), "", "duplicate", "deleted", kind,
                                        created.isoformat(sep=" "), "finance.lead"])
    write(out / "budgets.csv",
          ["id", "project_id", "code", "name", "budget_type", "year", *[f"t{i}" for i in range(1, 13)], "carry",
           "planned", "spent", "note", "status", "kind", "created_at", "created_by"],
          budget_rows)

    # Spending requests ----------------------------------------------------
    spend_rows, sno = [], 0
    for (pid, year, code), (bid, t) in budget_index.items():
        if code.startswith("R"):
            continue
        for m in range(1, 13):
            month = date(year, m, 1)
            if month > AS_OF or t[m - 1] == 0:
                continue
            if code == "E#" and rng.random() > 0.15:   # contingency is rarely used
                continue
            actual = t[m - 1] * rng.uniform(0.82, 1.1) * (rng.uniform(1.2, 1.6) if rng.random() < 0.05 else 1)
            parts = rng.choice([1, 1, 2, 3]) if actual > 20e6 else 1
            recent = month == date(AS_OF.year, AS_OF.month, 1)
            for _ in range(parts):
                sno += 1
                status = rng.choices(["Approved", "Pending", "Rejected", "Deleted"],
                                     [91, 3, 4, 2] if recent else [94, 0, 4, 2])[0]
                created = datetime(year, m, rng.randint(1, 26), rng.randint(8, 17), rng.choice([0, 15, 30, 45]))
                if created.date() > AS_OF:
                    created = datetime(AS_OF.year, AS_OF.month, AS_OF.day, 9, 0)
                vendor = rng.choice(VENDORS.get(code.split(".")[0], ["Various"]))
                spend_rows.append([f"SP{sno:06d}", pid, bid, messy(code, rng), f"{vendor} - {leaf_name[code]}",
                                   month.strftime("%Y-%m"), money(actual / parts), rng.choice([status, status.lower()]),
                                   f"{leaf_name[code]} {m:02d}/{year}", created.isoformat(sep=" "), "site.manager"])
    write(out / "spends.csv",
          ["id", "project_id", "budget_id", "code", "name", "month", "amount", "status", "detail",
           "created_at", "created_by"],
          spend_rows)

    # Debts (unit x fee month), their fee lines and the monthly roll-forward --------
    debt_rows, fee_rows, dno, fno = [], [], 0, 0
    paid_in = {}        # (pid, pay month, fee month) -> amount collected
    receivable_by = {}  # (pid, fee month) -> billed
    last_month = date(AS_OF.year, AS_OF.month, 1)
    for code, u in units.items():
        pid, payer = u["pid"], u["payer"]
        for idx, month in enumerate(months(DEBT_START, last_month)):
            fees = [(FEE_MGMT, money(u["area"] * fee_rate[pid] * (1.04 if month.year == 2026 else 1.0)))]
            if u["cars"]:
                fees.append((FEE_CAR, u["cars"] * CAR_FEE))
            fees.append((FEE_MOTO, u["motos"] * MOTO_FEE))
            receivable = sum(a for _, a in fees)
            receivable_by[(pid, month)] = receivable_by.get((pid, month), 0) + receivable
            # Prepayers pay a quarter in advance; most pay within 0-3 months; slow payers let arrears build
            # up and clear them in one payment every few months (debt collection); about 1% never pay.
            if u["prepay"]:
                lag = -((month.month - 1) % 3)
            elif payer < 0.012:
                lag = None
            elif payer < 0.10:
                wait = (u["offset"] - idx - 1) % u["cycle"] + 1   # months to the next settlement
                lag = wait
            else:
                lag = rng.choices([0, 1, 2, 3], [60, 28, 9, 3])[0]
            pay_month = add_months(month, lag) if lag is not None else None
            collected = receivable if pay_month and pay_month <= last_month else 0
            if collected:
                key = (pid, pay_month, month)
                paid_in[key] = paid_in.get(key, 0) + collected
            dno += 1
            did = f"DB{dno:07d}"
            debt_rows.append([did, pid, messy(code, rng), f"Unit {code[4:]}", month.strftime("%Y-%m"),
                              receivable, collected if collected or rng.random() > 0.1 else "", receivable - collected,
                              "true" if (lag is not None and lag < 0) else "false", "false", "import",
                              f"debt_{pid.lower()}_{month:%Y%m}.xlsx", f"{month:%Y-%m}-20 10:00:00"])
            lines = []
            for pos, (fee_name, amount) in enumerate(fees, start=1):
                fno += 1
                lines.append([f"DF{fno:08d}", did, pid, month.strftime("%Y-%m"), fee_name, pos, amount,
                              money(collected * amount / receivable), 0])
            lines[0][7] = collected - sum(line[7] for line in lines[1:])   # lines add up to the debt exactly
            for line in lines:
                line[8] = line[6] - line[7]
            fee_rows.extend(lines)
            if rng.random() < 0.01:  # the unit-month imported twice; the older copy is soft-deleted
                dno += 1
                debt_rows.append([f"DB{dno:07d}", pid, code, f"Unit {code[4:]}", month.strftime("%Y-%m"),
                                  receivable, 0, receivable, "false", "true", "import",
                                  f"debt_{pid.lower()}_{month:%Y%m}_old.xlsx", f"{month:%Y-%m}-18 10:00:00"])
    write(out / "debts.csv",
          ["id", "project_id", "unit_code", "unit_name", "fee_month", "receivable", "collected", "remaining",
           "prepaid", "removed", "source", "source_file", "created_at"],
          debt_rows)
    write(out / "debt_fees.csv",
          ["id", "debt_id", "project_id", "fee_month", "fee_name", "position", "receivable", "collected", "remaining"],
          fee_rows)

    period_rows = []
    for pid, *_ in PROJECTS:
        opening = 0
        for month in months(DEBT_START, last_month):
            receivable = receivable_by.get((pid, month), 0)
            collected_in_month = sum(a for (p, pm, fm), a in paid_in.items() if p == pid and pm == month and fm <= month)
            prepaid_applied = sum(a for (p, pm, fm), a in paid_in.items() if p == pid and fm == month and pm < month)
            remaining = opening + receivable - collected_in_month - prepaid_applied
            period_rows.append([pid, month.strftime("%Y-%m"), opening, receivable, collected_in_month,
                                prepaid_applied, remaining])
            opening = remaining
    write(out / "fee_periods.csv",
          ["project_id", "fee_month", "opening", "receivable", "collected_in_month", "prepaid_applied", "remaining"],
          period_rows)

    # Cash-flow forecast by group code, Jan 2026 - Jun 2027 ------------------
    agg = {}
    for (pid, year, code), (_, t) in budget_index.items():
        if year != 2026:
            continue
        group = code.split(".")[0]
        for month in months(date(2026, 1, 1), FORECAST_TO):
            value = t[month.month - 1] * (1.04 if month.year == 2027 else 1.0)
            if code.startswith("R"):
                value *= rng.uniform(0.9, 0.98)      # expected collections run below billing
            key = (pid, month.year, month.month, group)
            agg[key] = agg.get(key, 0) + money(value)
    write(out / "cashflow_forecast.csv", ["project_id", "year", "month", "code", "amount"],
          [[*k, v] for k, v in sorted(agg.items())])


if __name__ == "__main__":
    main()

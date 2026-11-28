#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""Сборка data/stacker_database.csv из legacy/uploads/stacker_database_v2_167e.csv."""

from __future__ import annotations

import csv
import math
import statistics
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
SRC = ROOT / "legacy" / "uploads" / "stacker_database_v2_167e.csv"
OUT = ROOT / "data" / "stacker_database.csv"

NUMERIC_COLS = (
    "capacity_kg",
    "productivity_op_per_h",
    "speed_kmh",
    "lift_speed_ms",
    "cycle_time_s",
    "autonomy_h",
    "cost_mln_rub",
)


def parse_float(raw: str) -> float | None:
    s = (raw or "").strip()
    if not s:
        return None
    try:
        return float(s.replace(",", "."))
    except ValueError:
        return None


def geom_from_capacity(cap: float) -> tuple[int, int, int, int]:
    """Оценка геометрии по грузоподъёмности (мм), как в этапе 0."""
    mast = 1850.0 + 0.75 * cap
    fork = 850.0 + 0.18 * cap
    body_l = 2100.0 + 0.28 * cap
    body_w = 1050.0 + 0.06 * cap
    return round(mast), round(fork), round(body_l), round(body_w)


def lift_height_from_capacity(cap: float) -> int:
    return int(round(4200.0 + 0.9 * cap))


def power_kw_from_capacity(cap: float) -> float:
    return round(10.0 + cap / 180.0, 1)


def indices_from_capacity(cap: float) -> tuple[float, float]:
    rel = min(0.99, max(0.72, 0.78 + cap / 12000.0))
    oper = min(0.99, max(0.70, 0.76 + cap / 14000.0))
    return round(rel, 2), round(oper, 2)


def median_of(values: list[float]) -> float:
    if not values:
        return float("nan")
    return statistics.median(values)


def impute_row(row: dict[str, str], medians: dict[str, float]) -> dict[str, str]:
    cap = parse_float(row.get("capacity_kg", ""))
    if cap is None:
        cap = medians.get("capacity_kg", 1800.0)

    out = dict(row)
    for col in NUMERIC_COLS:
        if parse_float(out.get(col, "")) is None and col in medians and not math.isnan(medians[col]):
            val = medians[col]
            if col in ("reliability_index", "operability_index"):
                continue
            if abs(val - round(val)) < 1e-6:
                out[col] = str(int(round(val)))
            else:
                out[col] = f"{val:.2f}".rstrip("0").rstrip(".")

    rel, oper = indices_from_capacity(cap)
    if not (out.get("reliability_index") or "").strip():
        out["reliability_index"] = f"{rel:.2f}"
    if not (out.get("operability_index") or "").strip():
        out["operability_index"] = f"{oper:.2f}"

    mast, fork, bl, bw = geom_from_capacity(cap)
    out["lift_height_mm"] = str(lift_height_from_capacity(cap))
    out["power_kw"] = str(power_kw_from_capacity(cap))
    out["mast_height_mm"] = str(mast)
    out["fork_length_mm"] = str(fork)
    out["body_length_mm"] = str(bl)
    out["body_width_mm"] = str(bw)
    return out


def load_v2() -> list[dict[str, str]]:
    if not SRC.is_file():
        raise FileNotFoundError(f"Не найден исходник v2: {SRC}")
    with SRC.open(encoding="utf-8") as f:
        reader = csv.DictReader(f)
        return [dict(r) for r in reader]


def build_rows() -> list[dict[str, str]]:
    raw = load_v2()
    medians: dict[str, float] = {}
    for col in NUMERIC_COLS:
        vals = [parse_float(r.get(col, "")) for r in raw]
        vals = [v for v in vals if v is not None]
        medians[col] = median_of(vals)

    fieldnames = [
        "row_id",
        "name",
        "capacity_kg",
        "productivity_op_per_h",
        "speed_kmh",
        "lift_speed_ms",
        "cycle_time_s",
        "autonomy_h",
        "cost_mln_rub",
        "source",
        "reliability_index",
        "operability_index",
        "lift_height_mm",
        "power_kw",
        "mast_height_mm",
        "fork_length_mm",
        "body_length_mm",
        "body_width_mm",
    ]

    rows: list[dict[str, str]] = []
    for i, r in enumerate(raw, start=1):
        base = {
            "row_id": str(i),
            "name": (r.get("name") or "").strip(),
            "capacity_kg": (r.get("capacity_kg") or "").strip(),
            "productivity_op_per_h": (r.get("productivity_op_per_h") or "").strip(),
            "speed_kmh": (r.get("speed_kmh") or "").strip(),
            "lift_speed_ms": (r.get("lift_speed_ms") or "").strip(),
            "cycle_time_s": (r.get("cycle_time_s") or "").strip(),
            "autonomy_h": (r.get("autonomy_h") or "").strip(),
            "cost_mln_rub": (r.get("cost_mln_rub") or "").strip(),
            "source": (r.get("source") or "").strip(),
            "reliability_index": "",
            "operability_index": "",
            "lift_height_mm": "",
            "power_kw": "",
            "mast_height_mm": "",
            "fork_length_mm": "",
            "body_length_mm": "",
            "body_width_mm": "",
        }
        rows.append(impute_row(base, medians))

    return [{k: rows[i][k] for k in fieldnames} for i in range(len(rows))]


def main() -> None:
    rows = build_rows()
    OUT.parent.mkdir(parents=True, exist_ok=True)
    with OUT.open("w", newline="", encoding="utf-8") as f:
        w = csv.DictWriter(f, fieldnames=rows[0].keys())
        w.writeheader()
        w.writerows(rows)
    print(f"Записано {len(rows)} строк в {OUT} (из {SRC.name})")


if __name__ == "__main__":
    main()
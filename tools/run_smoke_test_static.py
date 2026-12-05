#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""Статический дымовой тест (без Octave/MATLAB) — зеркалит run_smoke_test.m, этапы 0–5."""

from __future__ import annotations

import csv
import json
import math
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]


def fail(msg: str) -> None:
    print(f"[FAIL] {msg}", file=sys.stderr)
    sys.exit(1)


def parse_float(raw: str | None) -> float | None:
    if raw is None:
        return None
    s = str(raw).strip()
    if not s:
        return None
    try:
        return float(s.replace(",", "."))
    except ValueError:
        return None


def median(vals: list[float]) -> float:
    if not vals:
        return float("nan")
    s = sorted(vals)
    n = len(s)
    mid = n // 2
    if n % 2:
        return s[mid]
    return (s[mid - 1] + s[mid]) / 2


def ranking_distance(row: dict[str, str], targets: dict[str, float], ranking_fields: list[dict]) -> float:
    d = 0.0
    for rf in ranking_fields:
        col = rf["column"]
        w = float(rf["weight"])
        v = parse_float(row.get(col))
        if v is None:
            v = targets.get(col, 0.0)
        if rf.get("inverseCost"):
            v = 1.0 / (v + 1.0) if v is not None else 0.0
            tval = 1.0 / (targets["budget_mln_rub"] + 1.0)
        elif rf.get("inverse"):
            tname = "budget_mln_rub" if col == "cost_mln_rub" else col
            tval = targets.get(tname, v if v is not None else 0.0)
        else:
            tname = "budget_mln_rub" if col == "cost_mln_rub" else col
            tval = targets.get(tname, v if v is not None else 0.0)
        if v is None:
            v = tval
        lo = min(v, tval)
        hi = max(v, tval)
        denom = hi - lo if hi != lo else 1.0
        d += w * abs((v - lo) / denom - (tval - lo) / denom)
    return d


def pass_filters(row: dict[str, str], targets: dict[str, float], rules: list[dict]) -> bool:
    for rule in rules:
        col = rule["column"]
        op = rule["op"]
        t_field = rule["targetField"]
        val = parse_float(row.get(col))
        t_val = targets[t_field]
        if op == ">=":
            if col == "capacity_kg" and val is None:
                continue
            if val is None or val < t_val:
                return False
        elif op == "<=":
            if val is not None and val > t_val:
                return False
    return True


def stage1_mirror(rows: list[dict[str, str]], profile: dict) -> None:
    targets = {
        tf["column"]: float(tf["default"])
        for tf in profile["targetFields"]
    }
    rules = profile["filterRules"]
    candidates = [r for r in rows if pass_filters(r, targets, rules)]
    if not candidates:
        cost_loose = []
        for r in rows:
            cap = parse_float(r.get("capacity_kg"))
            cost = parse_float(r.get("cost_mln_rub"))
            cap_ok = cap is None or cap >= targets["capacity_kg"]
            cost_ok = cost is None or cost <= targets["budget_mln_rub"] * 1.5
            if cap_ok and cost_ok:
                cost_loose.append(r)
        candidates = cost_loose
    if not candidates:
        fail("Этап 1: нет кандидатов после фильтрации")

    ranking = profile["rankingFields"]
    scored = [(ranking_distance(r, targets, ranking), r) for r in candidates]
    scored.sort(key=lambda x: x[0])
    analog = scored[0][1]

    cap_a = parse_float(analog.get("capacity_kg")) or targets["capacity_kg"]
    ratio = targets["capacity_kg"] / cap_a
    new_cap = targets["capacity_kg"]
    if abs(new_cap - 1800) > 1e-6:
        fail("Этап 1: целевая грузоподъёмность должна быть 1800 кг")

    geo_cols = profile["extrapolation"]["geometryColumns"]
    for col in geo_cols:
        g = parse_float(analog.get(col))
        if g is None or math.isnan(ratio):
            fail(f"Этап 1: нет геометрии у аналога ({col})")

    print(f"[OK] Этап 1: кандидатов {len(candidates)}, аналог: {analog.get('name', '?')}")


def build_matrix(rows: list[dict[str, str]], cols: list[str]) -> list[list[float]]:
    out: list[list[float]] = []
    for col in cols:
        col_vals: list[float] = []
        for r in rows:
            v = parse_float(r.get(col))
            col_vals.append(v if v is not None else float("nan"))
        med = median([x for x in col_vals if not math.isnan(x)])
        col_vals = [med if math.isnan(x) else x for x in col_vals]
        out.append(col_vals)
    # transpose to rows
    m = len(rows)
    return [[out[j][i] for j in range(len(cols))] for i in range(m)]


def relu(z: float) -> float:
    return z if z > 0 else 0.0


def train_mlp_mini(
    x: list[list[float]],
    t: list[list[float]],
    h: int = 8,
    epochs: int = 80,
    lr: float = 0.05,
) -> tuple[list[list[float]], list[float], list[list[float]], list[float]]:
    """Упрощённое зеркало trainNNFromProfile для статической проверки."""
    n_in = len(x[0])
    n_out = len(t[0])
    m = len(x)
    x_mu = [sum(row[i] for row in x) / m for i in range(n_in)]
    x_sig = [
        (sum((row[i] - x_mu[i]) ** 2 for row in x) / m) ** 0.5 or 1.0 for i in range(n_in)
    ]
    t_mu = [sum(row[i] for row in t) / m for i in range(n_out)]
    t_sig = [
        (sum((row[i] - t_mu[i]) ** 2 for row in t) / m) ** 0.5 or 1.0 for i in range(n_out)
    ]
    xn = [[(row[i] - x_mu[i]) / x_sig[i] for i in range(n_in)] for row in x]
    tn = [[(row[i] - t_mu[i]) / t_sig[i] for i in range(n_out)] for row in t]

    import random

    random.seed(0)
    w1 = [[random.gauss(0, (2 / n_in) ** 0.5) for _ in range(h)] for _ in range(n_in)]
    b1 = [0.0] * h
    w2 = [[random.gauss(0, (2 / h) ** 0.5) for _ in range(n_out)] for _ in range(h)]
    b2 = [0.0] * n_out

    for _ in range(epochs):
        for k in range(m):
            z1 = [sum(w1[i][j] * xn[k][i] for i in range(n_in)) + b1[j] for j in range(h)]
            a1 = [relu(z) for z in z1]
            y = [sum(w2[j][o] * a1[j] for j in range(h)) + b2[o] for o in range(n_out)]
            for o in range(n_out):
                dy = 2 * (y[o] - tn[k][o]) / m
                for j in range(h):
                    w2[j][o] -= lr * dy * a1[j]
                b2[o] -= lr * dy
            for j in range(h):
                dz = sum(dy * w2[j][o] for o in range(n_out)) * (1.0 if z1[j] > 0 else 0.0)
                for i in range(n_in):
                    w1[i][j] -= lr * dz * xn[k][i]
                b1[j] -= lr * dz

    return w1, b1, w2, b2


def predict_mlp_row(
    row: list[float],
    w1: list[list[float]],
    b1: list[float],
    w2: list[list[float]],
    b2: list[float],
    x_mu: list[float],
    x_sig: list[float],
    t_mu: list[float],
    t_sig: list[float],
) -> list[float]:
    n_in = len(row)
    h = len(b1)
    n_out = len(b2)
    xn = [(row[i] - x_mu[i]) / x_sig[i] for i in range(n_in)]
    z1 = [sum(w1[i][j] * xn[i] for i in range(n_in)) + b1[j] for j in range(h)]
    a1 = [relu(z) for z in z1]
    yn = [sum(w2[j][o] * a1[j] for j in range(h)) + b2[o] for o in range(n_out)]
    return [yn[o] * t_sig[o] + t_mu[o] for o in range(n_out)]


def stage2_mirror(rows: list[dict[str, str]], profile: dict) -> None:
    ext = profile["extrapolation"]
    inp_cols = ext["nnInputs"]
    out_cols = profile["extrapolation"]["nnOutputs"]
    for c in inp_cols + out_cols:
        if c not in (rows[0].keys() if rows else []):
            fail(f"Этап 2: нет столбца НН: {c}")

    x = build_matrix(rows, inp_cols)
    t = build_matrix(rows, out_cols)
    w1, b1, w2, b2 = train_mlp_mini(x, t)
    m = len(x)
    n_in = len(inp_cols)
    n_out = len(out_cols)
    x_mu = [sum(row[i] for row in x) / m for i in range(n_in)]
    x_sig = [
        (sum((row[i] - x_mu[i]) ** 2 for row in x) / m) ** 0.5 or 1.0 for i in range(n_in)
    ]
    t_mu = [sum(row[i] for row in t) / m for i in range(n_out)]
    t_sig = [
        (sum((row[i] - t_mu[i]) ** 2 for row in t) / m) ** 0.5 or 1.0 for i in range(n_out)
    ]
    pred = predict_mlp_row(x[0], w1, b1, w2, b2, x_mu, x_sig, t_mu, t_sig)
    if any(math.isnan(v) or math.isinf(v) for v in pred):
        fail("Этап 2: прогноз MLP содержит NaN/Inf")

    ds_text = (ROOT / "+nrtkk" / "NRTKKDesignSystem.m").read_text(encoding="utf-8")
    if "NeuralExtrapolator" not in ds_text or "loadDatabase" not in ds_text:
        fail("Этап 2: NRTKKDesignSystem без NeuralExtrapolator/loadDatabase")
    if "nn-fallback-linear" in ds_text:
        fail("Этап 2: устаревший nn-fallback-linear в NRTKKDesignSystem")

    print(f"[OK] Этап 2: мини-MLP {len(inp_cols)}→{len(out_cols)}, первый прогноз OK")


def stage3_static_gui() -> None:
    """Проверка наличия GUI и вынесенных callback-функций."""
    gui = ROOT / "create_NRTKK_GUI.m"
    if not gui.is_file():
        fail("Этап 3: нет create_NRTKK_GUI.m")
    text = gui.read_text(encoding="utf-8")
    for needle in (
        "function create_NRTKK_GUI",
        "nrtkk.guiExecuteDesign",
        "NRTKKDesignSystem",
        "applySensorCorrections",
    ):
        if needle not in text:
            fail(f"Этап 3: в create_NRTKK_GUI.m нет «{needle}»")
    if "rotate3d" not in text or "StackerGeometry3D" not in text:
        fail("Этап 3/4: в create_NRTKK_GUI.m нет 3D (rotate3d / StackerGeometry3D)")

    helpers = [
        ROOT / "+nrtkk" / "NRTKKGuiResources.m",
        ROOT / "+nrtkk" / "guiExecuteDesign.m",
        ROOT / "+nrtkk" / "parseGuiTargets.m",
        ROOT / "+nrtkk" / "applySensorCorrections.m",
        ROOT / "tests" / "test_stage3_gui_callbacks.m",
    ]
    for p in helpers:
        if not p.is_file():
            fail(f"Этап 3: нет файла {p.name}")

    res_text = (ROOT / "+nrtkk" / "NRTKKGuiResources.m").read_text(encoding="utf-8")
    if "lang.ru" not in res_text and "'ru'" not in res_text:
        fail("Этап 3: NRTKKGuiResources без lang.ru")
    if "Рассчитать" not in res_text:
        fail("Этап 3: нет русской подписи «Рассчитать»")

    sensor_text = (ROOT / "+nrtkk" / "applySensorCorrections.m").read_text(encoding="utf-8")
    if "cycle_time_s" not in sensor_text or "autonomy_h" not in sensor_text:
        fail("Этап 3: applySensorCorrections без cycle/autonomy")

    print("[OK] Этап 3: create_NRTKK_GUI.m и helper-функции на месте")


def stage4_static_geometry() -> None:
    """Проверка модуля 3D/STL и интеграции в GUI (статически)."""
    geom = ROOT / "+nrtkk" / "StackerGeometry3D.m"
    stl = ROOT / "+nrtkk" / "exportStlFromGeometry.m"
    test_m = ROOT / "tests" / "test_stage4_geometry.m"
    for p in (geom, stl, test_m):
        if not p.is_file():
            fail(f"Этап 4: нет файла {p.name}")

    gtxt = geom.read_text(encoding="utf-8")
    for needle in (
        "mast_height_mm",
        "fork_length_mm",
        "body_length_mm",
        "body_width_mm",
        "geoFromDesignResult",
        "combinedMesh",
        "units",
        "mm",
    ):
        if needle not in gtxt:
            fail(f"Этап 4: StackerGeometry3D без «{needle}»")

    stxt = stl.read_text(encoding="utf-8")
    if "stlwrite" not in stxt:
        fail("Этап 4: exportStlFromGeometry без stlwrite")
    if "millimeters" not in stxt:
        fail("Этап 4: нет маркировки единиц millimeters")

    gui = ROOT / "create_NRTKK_GUI.m"
    ggui = gui.read_text(encoding="utf-8")
    for needle in ("onRebuild3d", "onExportStl", "geoEdits", "btnExportStl", "uiputfile"):
        if needle not in ggui:
            fail(f"Этап 4: в GUI нет «{needle}»")
    if "stub3d" in ggui:
        fail("Этап 4: в GUI осталась заглушка stub3d")

    smoke = (ROOT / "run_smoke_test.m").read_text(encoding="utf-8")
    if "test_stage4_geometry" not in smoke:
        fail("run_smoke_test.m не вызывает test_stage4_geometry")

    print("[OK] Этап 4: StackerGeometry3D, exportStlFromGeometry, GUI 3D/STL")


def stage5_static_charts_mod() -> None:
    """Графики, модернизация, документация и GUI (статически)."""
    root = ROOT
    helpers = [
        root / "+nrtkk" / "plotCandidateMetrics.m",
        root / "+nrtkk" / "plotNewVsAnalog.m",
        root / "+nrtkk" / "applyModernization.m",
        root / "+nrtkk" / "recommendModernization.m",
        root / "+nrtkk" / "openModernizationWindow.m",
        root / "tests" / "test_stage5_acceptance.m",
        root / "docs" / "kompas-import.md",
        root / "docs" / "user-workflow.md",
    ]
    for p in helpers:
        if not p.is_file():
            fail(f"Этап 5: нет файла {p.name}")

    gui = (root / "create_NRTKK_GUI.m").read_text(encoding="utf-8")
    for needle in (
        "onPlotCandidates",
        "onPlotCompare",
        "onModernization",
        "plotCandidateMetrics",
        "plotNewVsAnalog",
        "openModernizationWindow",
        "plotCand",
        "plotCmp",
    ):
        if needle not in gui:
            fail(f"Этап 5: в GUI нет «{needle}»")

    res = (root / "+nrtkk" / "NRTKKGuiResources.m").read_text(encoding="utf-8")
    if "plotCandidates" not in res or "openModernization" not in res:
        fail("Этап 5: NRTKKGuiResources без строк графиков/модернизации")
    if "modernAuto" not in res:
        fail("Этап 5: NRTKKGuiResources без modernAuto")

    cand_txt = (root / "+nrtkk" / "plotCandidateMetrics.m").read_text(encoding="utf-8")
    if "candidatesTitleRu" not in cand_txt or "targetFields" not in cand_txt:
        fail("Этап 5: plotCandidateMetrics без профиля/подписей")

    cmp_txt = (root / "+nrtkk" / "plotNewVsAnalog.m").read_text(encoding="utf-8")
    if "compareMetrics" not in cmp_txt or "compareTitleRu" not in cmp_txt:
        fail("Этап 5: plotNewVsAnalog без compareMetrics")

    mod_txt = (root / "+nrtkk" / "applyModernization.m").read_text(encoding="utf-8")
    if "modernization" not in mod_txt or "deltaPercent" not in mod_txt:
        fail("Этап 5: applyModernization без правил профиля")

    rec_txt = (root / "+nrtkk" / "recommendModernization.m").read_text(encoding="utf-8")
    if "rankingDistances" not in rec_txt or "applyModernization" not in rec_txt:
        fail("Этап 5: recommendModernization без перебора/оценки")

    ow_txt = (root / "+nrtkk" / "openModernizationWindow.m").read_text(encoding="utf-8")
    if "recommendModernization" not in ow_txt or "modernAuto" not in ow_txt:
        fail("Этап 5: openModernizationWindow без автоподбора")

    smoke = (root / "run_smoke_test.m").read_text(encoding="utf-8")
    if "test_stage5_acceptance" not in smoke:
        fail("run_smoke_test.m не вызывает test_stage5_acceptance")

    kompas = (root / "docs" / "kompas-import.md").read_text(encoding="utf-8")
    if "STL" not in kompas or "миллиметр" not in kompas.lower() and "мм" not in kompas:
        fail("docs/kompas-import.md без единиц/ STL")

    workflow = (root / "docs" / "user-workflow.md").read_text(encoding="utf-8")
    if "create_NRTKK_GUI" not in workflow:
        fail("docs/user-workflow.md без запуска GUI")
    if "Подобрать автоматически" not in workflow and "автоподбор" not in workflow.lower():
        fail("docs/user-workflow.md без автоподбора модернизации")

    readme = (root / "README.md").read_text(encoding="utf-8")
    if "create_NRTKK_GUI" not in readme:
        fail("README без create_NRTKK_GUI")

    profile = json.loads((root / "profiles" / "stacker.json").read_text(encoding="utf-8"))
    if not profile.get("modernization"):
        fail("В профиле нет modernization")
    if len(profile.get("compareMetrics", [])) < 4:
        fail("compareMetrics слишком короткий")

    print("[OK] Этап 5: графики, модернизация, docs, приёмка")


def main() -> None:
    profile_path = ROOT / "profiles" / "stacker.json"
    db_path = ROOT / "data" / "stacker_database.csv"
    m_path = ROOT / "run_smoke_test.m"

    for p in (profile_path, db_path, m_path):
        if not p.is_file():
            fail(f"Не найден файл: {p}")

    core = [
        ROOT / "+nrtkk" / "MachineProfile.m",
        ROOT / "+nrtkk" / "LinearExtrapolator.m",
        ROOT / "+nrtkk" / "DesignResult.m",
        ROOT / "+nrtkk" / "NRTKKDesignSystem.m",
        ROOT / "+nrtkk" / "trainNNFromProfile.m",
        ROOT / "+nrtkk" / "NeuralExtrapolator.m",
        ROOT / "+nrtkk" / "NeuralNetworkPredictor.m",
        ROOT / "+nrtkk" / "plotNNDiagnostics.m",
        ROOT / "tests" / "test_stage1_design.m",
        ROOT / "tests" / "test_stage2_nn.m",
        ROOT / "create_NRTKK_GUI.m",
        ROOT / "+nrtkk" / "NRTKKGuiResources.m",
        ROOT / "+nrtkk" / "guiExecuteDesign.m",
        ROOT / "+nrtkk" / "parseGuiTargets.m",
        ROOT / "+nrtkk" / "applySensorCorrections.m",
        ROOT / "tests" / "test_stage3_gui_callbacks.m",
        ROOT / "+nrtkk" / "StackerGeometry3D.m",
        ROOT / "+nrtkk" / "exportStlFromGeometry.m",
        ROOT / "tests" / "test_stage4_geometry.m",
        ROOT / "+nrtkk" / "plotCandidateMetrics.m",
        ROOT / "+nrtkk" / "plotNewVsAnalog.m",
        ROOT / "+nrtkk" / "applyModernization.m",
        ROOT / "+nrtkk" / "openModernizationWindow.m",
        ROOT / "tests" / "test_stage5_acceptance.m",
        ROOT / "docs" / "kompas-import.md",
        ROOT / "docs" / "user-workflow.md",
    ]
    for p in core:
        if not p.is_file():
            fail(f"Нет файла ядра: {p}")

    smoke = m_path.read_text(encoding="utf-8")
    if "test_stage2_nn" not in smoke:
        fail("run_smoke_test.m не вызывает test_stage2_nn")
    if "test_stage3_gui_callbacks" not in smoke:
        fail("run_smoke_test.m не вызывает test_stage3_gui_callbacks")
    if "test_stage4_geometry" not in smoke:
        fail("run_smoke_test.m не вызывает test_stage4_geometry")
    if "test_stage5_acceptance" not in smoke:
        fail("run_smoke_test.m не вызывает test_stage5_acceptance")

    profile = json.loads(profile_path.read_text(encoding="utf-8"))
    must = [
        "machineType",
        "displayName",
        "targetFields",
        "rankingFields",
        "filterRules",
        "databaseRequiredColumns",
        "extrapolation",
        "compareMetrics",
        "modernization",
        "plotLabels",
    ]
    for f in must:
        if f not in profile:
            fail(f"В профиле отсутствует поле: {f}")

    if profile["extrapolation"].get("nnMinRows") != 50:
        fail("nnMinRows должен быть 50")

    if len(profile["targetFields"]) != 4:
        fail("Ожидается 4 целевых поля")

    diss_cols = ["name", "productivity_op_per_h", "speed_kmh", "lift_speed_ms", "source"]
    required = profile["databaseRequiredColumns"]
    with db_path.open(encoding="utf-8") as f:
        reader = csv.DictReader(f)
        rows = list(reader)
        headers = reader.fieldnames or []

    missing = [c for c in required if c not in headers]
    if missing:
        fail(f"В CSV нет столбцов: {', '.join(missing)}")

    for col in diss_cols:
        if col not in headers:
            fail(f"Нет столбца диссертации: {col}")

    n_rows = len(rows)
    nn_min = profile["extrapolation"]["nnMinRows"]
    if n_rows < nn_min:
        fail(f"Ожидалось не менее {nn_min} строк, получено {n_rows}")

    for col in profile["extrapolation"]["geometryColumns"]:
        if col not in headers:
            fail(f"Нет геометрии: {col}")

    geo = profile["extrapolation"]["geometryColumns"]
    empty_geo = sum(
        1 for r in rows if any(not (r.get(c) or "").strip() for c in geo)
    )
    if empty_geo > 0:
        fail(f"Пустая геометрия в {empty_geo} строках")

    stage1_mirror(rows, profile)
    stage2_mirror(rows, profile)
    stage3_static_gui()
    stage4_static_geometry()
    stage5_static_charts_mod()

    mode = "НН (MLP)" if n_rows >= nn_min else "линейный"
    print(f"[OK] Профиль: {profile['displayName']}")
    print(f"[OK] БД: {n_rows} строк, {len(headers)} столбцов")
    print(f"[OK] Режим экстраполяции: {mode}")
    print("Дымовой тест этапов 0–5 пройден (статическая проверка).")
    sys.exit(0)


if __name__ == "__main__":
    main()
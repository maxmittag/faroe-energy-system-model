"""Compare the results of this branch with commit 3f2ee1e and with the numbers of the report (deck).

    python tools/compare_results.py

1. Every results/**/*.csv that exists at 3f2ee1e is compared with `git show 3f2ee1e:<path>`: same case names in the
   same order, and the max abs difference of every numeric column (solve_s, the solve time, is skipped).
   PASS if cost columns (*_MEUR) differ by < 0.01 M EUR, capacity columns (*_MW, *_MWh) by < 0.1, scale factors
   (*scale*) by < 0.002 and text columns (status, input, profiles) are identical. Other numeric columns are printed
   for information only.
2. results/sensitivities.csv is compared with final_deck_v3/_build/numbers.json (values the report cites), one
   line per run, with the same tolerances.
Exit code 0 = all PASS.
"""
import io
import json
import math
import pathlib
import subprocess
import sys

import pandas as pd

ROOT = pathlib.Path(__file__).resolve().parent.parent
REF = "3f2ee1e"
NUMBERS = pathlib.Path("C:/Users/Alfred/Documents/Uni/Energy_48609/final_deck_v3/_build/numbers.json")
TOL_COST, TOL_CAP, TOL_SCALE = 0.01, 0.1, 0.002


def kind(col):
    if col.endswith("_MEUR"):
        return "cost"
    if col.endswith("_MW") or col.endswith("_MWh"):
        return "cap"
    if "scale" in col:
        return "scale"
    return "other"


TOL = {"cost": TOL_COST, "cap": TOL_CAP, "scale": TOL_SCALE}


def diff(a, b):
    """abs difference, NaN == NaN counts as 0"""
    if (a is None or (isinstance(a, float) and math.isnan(a))) and (b is None or (isinstance(b, float) and math.isnan(b))):
        return 0.0
    if a is None or b is None or math.isnan(a) or math.isnan(b):
        return math.inf
    return abs(float(a) - float(b))


def old_csv(rel):
    r = subprocess.run(["git", "-C", str(ROOT), "show", f"{REF}:{rel}"], capture_output=True)
    return pd.read_csv(io.BytesIO(r.stdout)) if r.returncode == 0 else None


# ----------------------------------------------------------------------------- 1) results vs 3f2ee1e
all_ok = True
print(f"== 1) results/*.csv vs {REF} (cost < {TOL_COST} M EUR, capacity < {TOL_CAP} MW, scale < {TOL_SCALE})\n")
for path in sorted((ROOT / "results").rglob("*.csv")):
    rel = path.relative_to(ROOT).as_posix()
    if rel == "results/sensitivities.csv":
        continue
    old = old_csv(rel)
    if old is None:
        print(f"{rel}: not in {REF} (new file), skipped")
        continue
    new = pd.read_csv(path)
    key = "case" if "case" in new.columns else ("set" if "set" in new.columns else None)
    names_ok = len(new) == len(old) and (key is None or list(new[key]) == list(old[key]))
    if key == "set":
        names_ok = names_ok and list(new["iteration"]) == list(old["iteration"])
    cols_ok = list(new.columns) == list(old.columns)
    worst = {"cost": (0.0, ""), "cap": (0.0, ""), "scale": (0.0, ""), "other": (0.0, "")}
    text_bad = []
    if names_ok:
        for c in old.columns:
            if c == "solve_s" or c not in new.columns:
                continue
            if not (pd.api.types.is_numeric_dtype(old[c]) and pd.api.types.is_numeric_dtype(new[c])):
                if old[c].dtype == bool or new[c].dtype == bool:
                    if list(old[c]) != list(new[c]):
                        worst["cap"] = (math.inf, c)
                elif list(old[c].astype(str)) != list(new[c].astype(str)):
                    text_bad.append(c)
                continue
            m = max(diff(a, b) for a, b in zip(old[c].astype(float), new[c].astype(float)))
            k = kind(c)
            if m > worst[k][0]:
                worst[k] = (m, c)
    ok = names_ok and cols_ok and not text_bad and all(worst[k][0] < TOL[k] for k in TOL)
    all_ok &= ok
    print(f"{'PASS' if ok else 'FAIL'}  {rel}: {len(new)} rows, case names {'same' if names_ok else 'DIFFERENT'}, "
          f"columns {'same' if cols_ok else 'DIFFERENT'}")
    if text_bad:
        print("        text columns differ:", ", ".join(text_bad))
    for k in ("cost", "cap", "scale", "other"):
        if worst[k][1]:
            print(f"        max abs diff {k:5s} {worst[k][0]:.3g} ({worst[k][1]})")

# ----------------------------------------------------------------------------- 2) sensitivities vs deck
print(f"\n== 2) results/sensitivities.csv vs {NUMBERS.name} (values cited in the report)\n")
N = json.load(open(NUMBERS, encoding="utf-8"))
SECTION = {"base_no_cable": "y2030", "is_variable_cap1000": "y2030",
           "c3s_nocable": "extra", "c3s_is": "extra", "phs100_nocable": "extra", "price_x2.0_is": "extra",
           "exwindpc_nocable": "extra5", "exwindpc_is": "extra5",
           "outage60_nooil_is": "outage", "outage60_oilbackup_is": "outage", "outage60_oil100_is": "outage2",
           "oilcap1_nocable": "oilcap", "oilcap1_is": "oilcap"}
for n in ("calm2021_nocable", "calm2021_is", "pv602_nocable", "pv602_is", "impcap50_is", "outfix60_oil100_is",
          "outfix60_oil250_is"):
    SECTION[n] = "extra4"
for n in ("demand_1.05_none", "demand_1.05_Iceland", "demand_1.1_none", "demand_1.1_Iceland"):
    SECTION[n] = "sweep_demand"
CAPS = ["ntc_MW", "new_wind_MW", "new_pv_MW", "new_bat_MW", "new_bat_MWh", "new_phs_MW"]

sens_path = ROOT / "results" / "sensitivities.csv"
if not sens_path.exists():
    print("results/sensitivities.csv missing: run julia --project=. sensitivities.jl first")
    sys.exit(1)
S = pd.read_csv(sens_path)
seen = set()
print(f"{'run':24s} {'cost':>8s} {'deck':>8s} {'d cost':>8s} {'ntc':>7s} {'deck':>7s} {'max d cap':>9s}  result")
for _, r in S.iterrows():
    name = r["name"]
    seen.add(name)
    if name in SECTION:
        ref = N[SECTION[name]][name]
        dc = diff(r.cost_MEUR, ref["cost_MEUR"])
        dcap = max(diff(r[c], ref[c]) for c in CAPS)
        extra = ""
        if "oil_GWh" in ref and ref["oil_GWh"] is not None and not math.isnan(r.oil_GWh):
            extra = f", oil {r.oil_GWh:.2f} vs {ref['oil_GWh']:.2f} GWh"
        ok = dc < TOL_COST and dcap < TOL_CAP
        print(f"{name:24s} {r.cost_MEUR:8.3f} {ref['cost_MEUR']:8.3f} {dc:8.4f} {r.ntc_MW:7.2f} {ref['ntc_MW']:7.2f} "
              f"{dcap:9.4f}  {'PASS' if ok else 'FAIL'}{extra}")
    elif name == "demand_breakeven":
        ref = N["demand_breakeven_factor"]
        dc = diff(r.demand_factor, ref)
        ok = dc < TOL_SCALE
        print(f"{name:24s} factor {r.demand_factor:.4f} vs deck {ref:.4f} (diff {dc:.4f})  {'PASS' if ok else 'FAIL'}")
    elif name.startswith("breakeven_"):
        ref = N["breakeven_demand"][name.replace("breakeven_", "")]["scale"]
        dc = diff(r.break_even_scale, ref)
        ok = dc < TOL_SCALE
        print(f"{name:24s} scale {r.break_even_scale:.4f} vs deck {ref:.4f} (diff {dc:.4f})  {'PASS' if ok else 'FAIL'}")
    else:
        ok = False
        print(f"{name:24s} no deck value to compare  FAIL")
    all_ok &= ok
expected = set(SECTION) | {"demand_breakeven"} | {f"breakeven_{k}" for k in N["breakeven_demand"]}
missing = sorted(expected - seen)
if missing:
    all_ok = False
    print("missing runs:", ", ".join(missing))

print("\nALL PASS" if all_ok else "\nSOME CHECKS FAILED")
sys.exit(0 if all_ok else 1)

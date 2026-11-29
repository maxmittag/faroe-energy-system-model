# Results

Written by `julia --project=. run.jl`. One file per scenario set (`summary_<set>.csv`, one row per case) and
`summary_2030.csv` / `summary_today.csv` (both neighbours together).

Main columns: `cost_MEUR` (extra system cost per year, M EUR), `ntc_MW` (cable size), `new_wind_MW`, `new_pv_MW`,
`new_bat_MW` / `new_bat_MWh`, `new_phs_MW`, `import_GWh`, `curtail_share`, cost split `c_*_MEUR`.
Checks (must be ~0): `check_cost_sum_err_EUR`, `check_balance_err_max_MW`, `check_oil_max_MW`, `check_export_max_MW`.

## Top-level summary files

`summary_*.csv` in this folder use the current defaults of `src/config.jl` (run 29.11.2026): 3.5 % cable losses,
Härtel cable cost x 1.2832 (CPI 2016-2026), power-curve wind for new wind, DEA 2030 costs (EUR2020).
2030: no cable 44.5; Iceland size chosen 41.6 (49.2 MW); Scotland size chosen 49.3 (37.9 MW) M EUR/yr.
The subfolders below were run with earlier defaults (cable x 1.6 unless stated).

## DEA costs in one price year (EUR2020), 2030 sets

New `technologies.csv` from the current DEA catalogues (el/DH v0019, storage v0011), see `docs/cost_data.md`.

| Folder | Settings | Result (M EUR/yr) |
|---|---|---|
| `dea_eur2020/` | `is_2030 gb_2030`, defaults (power-curve wind, cable x 1.6) | no cable 44.5; Iceland size chosen 50.1 (49.2 MW); Scotland 56.9 (36.8 MW) |
| `sens_cable_scale_1.41_eur2020/` | `is_2030 gb_2030 cable_scale=1.41` (cable also in EUR2020: 1.6 / 1.137) | no cable 44.5; Iceland 45.0 (49.2 MW); Scotland 52.4 (37.4 MW) |

The folders below were run with the OLD `technologies.csv` (mixed price years).

## Power-curve wind profile (default since 27.11.2026, 2030 sets)

| Folder | Settings |
|---|---|
| `wind_pc/` | defaults: new wind = ERA5 x V117 power curve x (1 - 12 %), capacity factor 0.41; existing wind = SEV |
| `wind_pc_both/` | `is_2030 existing_wind_profile=power_curve`: the same power-curve profile also for the existing 61.55 MW |

## Cable losses and cost test (Lukas' PR "Cable: losses (3.5 %) and realistic cost", 2030 sets, C3S wind profile)

| Folder | Settings |
|---|---|
| `test_isolation/` | `cable_loss=0`: only the new cable cost (test 1 of the PR) |

## Sensitivity: cable price factor (power-curve wind, 2030 sets, defaults otherwise)

| Folder | Settings | Result (M EUR/yr) |
|---|---|---|
| `sens_cable_scale_1.0/` | `is_2030 gb_2030 cable_scale=1.0` (unscaled Härtel formula) | no cable 40.4; Iceland size chosen 33.9 (48.8 MW), Scotland size chosen 42.7 (47.1 MW): **Iceland cable beats no cable** |
| `sens_cable_scale_2.0/` | `is_2030 gb_2030 cable_scale=2.0` | no cable 40.4; Iceland size chosen 60.5 (43.1 MW), Scotland 66.8 (37.5 MW) |

## Break-even cable price factor (DEA EUR2020 costs, 2030)

`break_even.jl` -> `break_even/break_even_cable_scale.csv` (every iteration; last row per set = break-even):
Iceland 1.39 (49 MW), Scotland 1.08 (39 MW). See `docs/cost_data.md`.

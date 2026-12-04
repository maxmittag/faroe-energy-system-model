# Results

Written by `julia --project=. run.jl`: one file per neighbour and demand case (`summary_<is|gb>_<2030|today>.csv`,
one row per case) and `summary_2030.csv` / `summary_today.csv` (both neighbours together).
Cases: `base_no_cable`; `<is|gb>_fixed_<5..100>` (cable size fixed); `is_variable_cap1000` / `gb_variable_cap500`
(size chosen by the model, limit in MW); `check_base_gb_input` (no cable with the Scotland file, must equal
`base_no_cable`).

Main columns: `cost_MEUR` (extra system cost per year, M EUR), `ntc_MW` (cable size), `new_wind_MW`, `new_pv_MW`,
`new_bat_MW` / `new_bat_MWh`, `new_phs_MW`, `import_GWh`, `curtail_share`, cost split `c_*_MEUR`.
Checks (must be ~0): `check_balance_err_max_MW`, `check_oil_max_MW`, `check_export_max_MW`.
`check_cost_sum_err_EUR` is minus the Landsnet per-MWh fees for Iceland (they are in the objective but not in the
cost split); 0 for no cable and Scotland.

## Top-level summary files

`summary_*.csv` in this folder use the settings at the top of `run.jl` (rerun 03.12.2026, commit 3f2ee1e, after the
Landsnet fee fix): 3.5 % cable losses, Härtel cable cost x 1.2832 (CPI 2016-2026) plus Landsnet fees for Iceland,
power-curve wind for new wind, DEA 2030 costs in EUR2025.
2030: no cable 52.1; Iceland size chosen 44.5 (49.2 MW); Scotland size chosen 51.0 (42.2 MW) M EUR/yr.
Today: no cable 32.1; Iceland 40.8 (35.8 MW); Scotland 44.8 (30.5 MW).

## Break-even cable price factor (current settings, 2030)

`break_even.jl` -> `break_even/break_even_cable_scale.csv` (every iteration; last row per neighbour = break-even):
Iceland 1.57 (48 MW), Scotland 1.33 (42 MW); ours 1.2832, so the Iceland cable may cost 22 % more.

## Sensitivities used in the report (`sensitivities.csv`)

Written by `julia --project=. sensitivities.jl`. 2030 demand, Iceland 450 km, settings as in `run.jl`; each block
changes one input or adds one constraint. One row per run: `name`, `description`, `neighbour` (`none` = going alone,
`Iceland` = cable size chosen by the model, limit 1,000 MW), `demand_factor` (on today's demand; 1.186 = 2030),
`cost_MEUR`, `ntc_MW`, new capacities (`new_wind_MW`, `new_pv_MW`, `new_bat_MW`, `new_bat_MWh`, `new_phs_MW`),
`import_GWh`, `curtail_share`, `oil_GWh`, and the run it is compared with in the report (`compare_name`,
`compare_cost_MEUR`).

| Runs | Change | Report value (M EUR/yr) |
|---|---|---|
| `base_no_cable`, `is_variable_cap1000` | none (reference) | alone 52.1, Iceland 44.5 |
| `c3s_nocable`, `c3s_is` | new wind with the Copernicus C3S profile (CF 0.64) | alone 33.7, Iceland 43.1 |
| `exwindpc_nocable`, `exwindpc_is` | existing wind on the power curve (CF 0.41) | alone 51.9, Iceland 42.4 |
| `calm2021_nocable`, `calm2021_is` | wind of the calmest ERA5 year 2020/21 | alone 48.6, Iceland 45.3 |
| `pv602_nocable`, `pv602_is` | solar at the Faroese pilot yield, 602 h | alone 53.1, Iceland 44.5 |
| `phs100_nocable` | pumped hydro site limit 100 MW instead of 40 | alone 49.8 |
| `price_x2.0_is` | Icelandic (Elma) price doubled | Iceland 48.9 |
| `impcap50_is` | import at most half the Elma volume (153.3 GWh) | Iceland 45.7 |
| `outage60_nooil_is` | foreseen 60-day cable outage, no oil | Iceland 58.6 |
| `outage60_oil100_is`, `outage60_oilbackup_is` | foreseen outage, oil backup at 100 / 250 EUR/MWh (fuel in the cost) | Iceland 48.3 / 53.1 |
| `outfix60_oil100_is`, `outfix60_oil250_is` | unforeseen outage: build of the Iceland case fixed, oil at 100 / 250 EUR/MWh | Iceland 48.7 / 57.4 |
| `oilcap1_nocable`, `oilcap1_is` | oil plant may cover 1 % of demand (fuel not in the cost) | alone 28.5, Iceland 43.9 |
| `demand_1.05_*`, `demand_1.1_*`, `demand_breakeven` | demand = today x 1.05 / 1.10; break-even demand linear between them | break-even at today x 1.10 |
| `breakeven_<Iceland|Scotland>_<f>` | break-even cable price factor at demand today x f (column `break_even_scale`) | Iceland 0.95 (today) to 2.09 (x 1.35) |

The 60-day outage window is the hardest one of the year (most demand left after existing wind, biogas and hydro):
hours 4846 to 6285, 20 April to 19 June.

## Earlier runs (subfolders)

The subfolders below were run with earlier settings and the old command-line switches of `run.jl` (before the
cleanup, `src/config.jl`); they are kept as a record and are not used in the report.

### DEA costs in one price year (EUR2020), 2030 sets

New `technologies.csv` from the current DEA catalogues (el/DH v0019, storage v0011), see `docs/cost_data.md`.

| Folder | Settings | Result (M EUR/yr) |
|---|---|---|
| `dea_eur2020/` | `is_2030 gb_2030`, defaults (power-curve wind, cable x 1.6) | no cable 44.5; Iceland size chosen 50.1 (49.2 MW); Scotland 56.9 (36.8 MW) |
| `sens_cable_scale_1.41_eur2020/` | `is_2030 gb_2030 cable_scale=1.41` (cable also in EUR2020: 1.6 / 1.137) | no cable 44.5; Iceland 45.0 (49.2 MW); Scotland 52.4 (37.4 MW) |

The folders below were run with the OLD `technologies.csv` (mixed price years).

### Power-curve wind profile (default since 27.11.2026, 2030 sets)

| Folder | Settings |
|---|---|
| `wind_pc/` | defaults: new wind = ERA5 x V117 power curve x (1 - 12 %), capacity factor 0.41; existing wind = SEV |
| `wind_pc_both/` | `is_2030 existing_wind_profile=power_curve`: the same power-curve profile also for the existing 61.55 MW |

### Cable losses and cost test (Lukas' PR "Cable: losses (3.5 %) and realistic cost", 2030 sets, C3S wind profile)

| Folder | Settings |
|---|---|
| `test_isolation/` | `cable_loss=0`: only the new cable cost (test 1 of the PR) |

### Sensitivity: cable price factor (power-curve wind, old costs, 2030 sets)

| Folder | Settings | Result (M EUR/yr) |
|---|---|---|
| `sens_cable_scale_1.0/` | `is_2030 gb_2030 cable_scale=1.0` (unscaled Härtel formula) | no cable 40.4; Iceland size chosen 33.9 (48.8 MW), Scotland size chosen 42.7 (47.1 MW): **Iceland cable beats no cable** |
| `sens_cable_scale_2.0/` | `is_2030 gb_2030 cable_scale=2.0` | no cable 40.4; Iceland size chosen 60.5 (43.1 MW), Scotland 66.8 (37.5 MW) |

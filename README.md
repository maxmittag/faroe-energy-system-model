# Faroe Islands without oil: local build-out or an import cable?

Group project in the CBS course *Energy System Economics and Modelling* (2026).

A linear capacity expansion model in Julia/JuMP for the Faroese main grid. It asks what it costs per year to run the
grid for one full year **without oil**, and how an **import cable to Iceland** (or Scotland) changes the new wind,
solar and storage that has to be built. Brownfield capacity expansion (course reader ch. 7) with a two-zone transport
model for the cable (reader ch. 6.4), one year in hourly steps (Oct 2025 to Sep 2026).

## What is handed in

The model and its inputs and results; the data preparation is not part of the hand-in.

```
src/model.jl        the model: data loading, parameters, variables, objective, constraints
src/report.jl       result table and checks (energy balance, oil = 0, cost components = objective)
run.jl              main scenarios -> results/summary_*.csv
break_even.jl       break-even cable price factor -> results/break_even/
sensitivities.jl    sensitivity runs used in the report -> results/sensitivities.csv
Project.toml, Manifest.toml   Julia packages (pinned versions)
data/processed/     the hourly input files and the technology table the model reads (see data/README.md)
results/            model results (see results/README.md)
docs/model.md       equations, all assumptions with sources, limitations
```

Not handed in (kept in the repository for reproducibility): `pipeline/` and `data/raw/` (data preparation, see
below), `tools/` (checks that the code cleanup did not change any result), `docs/cost_data.md`.

## Run it

Needs [Julia](https://julialang.org/downloads) 1.10 or newer (tested with 1.13.1). All data is included.

```
julia --project=. -e "using Pkg; Pkg.instantiate()"   # once: installs the pinned packages (JuMP, HiGHS, CSV, DataFrames)
julia --project=. run.jl                              # main scenarios, about 60-70 min
julia --project=. break_even.jl                       # break-even cable price factor, about 5 min
julia --project=. sensitivities.jl                    # sensitivity runs of the report, about 60 min
```

The settings (cable losses 3.5 %, cable price factor 1.2832, wind profiles) are named constants at the top of
`run.jl`, each with its source; `load_inputs` in `src/model.jl` uses the same values as defaults.
`run.jl` loops over the demand cases (2030, today) and the neighbours (Iceland, Scotland): no cable, fixed cable
sizes 5 to 100 MW, and the cable size chosen by the model. Each block of `sensitivities.jl` changes one input
(or adds one constraint) and solves the same cases again.

## Main results (2030 demand, default settings)

Extra system cost per year of an oil-free Faroese grid (`results/summary_2030.csv`):

- No cable: 52.1 M EUR/yr (new wind 156 MW, solar 252 MW, battery 708 MWh, pumped hydro 40 MW, 45 % curtailed).
- Cable to Iceland, size chosen by the model: 44.5 M EUR/yr (49.2 MW cable, 302 GWh imported, 6 MW new wind).
- Cable to Scotland, size chosen by the model: 51.0 M EUR/yr (42.2 MW cable).

So the Iceland cable is about 7.6 M EUR/yr cheaper than going alone. At today's demand going alone is cheaper
(32.1 vs 40.8 M EUR/yr). Break-even cable price factor: Iceland 1.57, Scotland 1.33 (ours: 1.2832).
See the limitations in [docs/model.md](docs/model.md#limitations).

## Other folders

```
data/raw/           original downloads (SEV, Copernicus C3S, ERA5, Elma, Elexon, DEA catalogues) with sources and licences
pipeline/           Python scripts that turn data/raw into data/processed (not part of the hand-in, see pipeline/README.md)
tools/              checks for the code cleanup (smoke test, comparison with the earlier results)
docs/cost_data.md   technology costs: DEA sheets, price year EUR2025, old vs new values
```

## Data pipeline (optional, not part of the hand-in)

The processed files are included, so this is only needed to check how they were made. AI tools were used to write
these scripts, which only format the public raw data listed under "Data sources". Python 3.10+,
`pip install -r requirements.txt`, then from the repository root:

```
python pipeline/1_prepare_base.py       # SEV + Elma -> demand, hydro inflow, biogas, Iceland price, SEV wind profile
python pipeline/2_add_c3s_profiles.py   # Copernicus C3S wind and solar profiles -> input_today_iceland.csv
python pipeline/3_add_gb_price.py       # Elexon GB price -> input_today_scotland.csv
python pipeline/4_scale_demand_2030.py  # demand x 1.186 -> input_2030_*.csv
python pipeline/5_add_power_curve_wind.py  # ERA5 wind speed x V117 power curve -> column ava_wind_pc in all input_*.csv
python pipeline/6_technologies_from_dea.py # DEA catalogues (data/raw/dea) -> technologies.csv, 2030 (EUR2020; the
                                          # committed file was then converted to EUR2025 by hand, see docs/cost_data.md)
python pipeline/7_calm_wind_year.py     # ERA5 2010-2026 -> wind_calm_2020_21.csv (calm wind year sensitivity)
```

Steps 1-5 and 7 reproduce the files in `data/processed/` byte for byte; `technologies.csv` was updated to 2025
prices after step 6. `pipeline/download/` documents how the raw data was downloaded; it is not needed.

## Main assumptions

- One model year for all hourly data: 1 Oct 2025 to 30 Sep 2026.
- No oil in any hour; demand is met in every hour.
- The cable only imports. The neighbour delivers any amount up to the cable size at its hourly day-ahead price
  (Iceland: Elma; Scotland: Elexon GB price).
- 2030 demand = today's hourly profile x 1.186 (578.5 GWh, peak 92.6 MW).
- Existing wind farms use SEV output / installed capacity (capacity factor 0.27). New wind: ERA5 100 m wind speed
  through a Vestas V117 power curve minus 12 % losses (0.41, group decision 20.11.2026; the Copernicus C3S profile,
  0.64, is a sensitivity in `sensitivities.jl`). New solar: Copernicus C3S.
- Wind, solar, battery and pumped hydro costs from the current Danish Energy Agency technology catalogues
  (el/DH v0019, storage v0011), year 2030, in 2025 prices (EUR2025; group update 29.11.2026); 5 % discount rate. Old vs new values, price years and
  caveats: [docs/cost_data.md](docs/cost_data.md).
- Cable 450 km to Iceland, 400 km to Scotland; cost = fixed part + part per MW (Härtel et al., 2017, 2016 prices
  incl. their 25 % mark-up, x 1.2832 = CPI increase 2016-2026, group decision 29.11.2026), plus the Landsnet
  transmission fees for Iceland; 3.5 % losses. Cable outages are not in the main model (sensitivity in
  `sensitivities.jl`, limitation in docs/model.md).

The full list with sources is in [docs/model.md](docs/model.md).

## Data sources

The hourly input files in `data/processed/` were built from these public sources (AI tools helped to write the
scripts that put the raw data into the model format):

- **SEV** (Faroese utility, sev.fo): hourly production per power plant, Oct 2025 to Sep 2026: demand, hydro inflow,
  biogas, availability of the existing wind farms; SEV plant list for existing capacities.
- **Copernicus Climate Change Service (C3S)**, *Climate and energy indicators for Europe* (ERA5 based, CC BY 4.0):
  hourly wind and solar capacity factors (new solar; new wind in the C3S sensitivity).
- **ERA5** (Copernicus/ECMWF) via the Open-Meteo archive (CC BY 4.0): hourly 100 m wind speed for the power-curve
  wind profile and the calm-year sensitivity.
- **Elma** (Icelandic power exchange, elma.is): hourly day-ahead price and volume (Iceland import price).
- **Elexon BMRS** (GB market index price, data.elexon.co.uk): Scotland import price.
- **European Central Bank**: ISK/EUR, USD/EUR exchange rates.
- **Danish Energy Agency** Technology Data catalogues (el/DH v0019, storage v0011, CC BY 4.0): technology costs.
- **Härtel et al. (2017)** cable cost parameters; **Landsnet** tariffs; **Ea Energy Analyses (2018)** hydro reservoir.

Details, licences and attribution: [data/README.md](data/README.md).

Code: MIT licence (see `LICENSE`). Data: see the licences of the sources.

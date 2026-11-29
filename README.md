# Faroe Islands without oil: local build-out or an import cable?

Group project in the CBS course *Energy System Economics and Modelling* (2026).

A linear capacity expansion model in Julia/JuMP for the Faroese main grid. It asks what it costs per year to run the
grid for one full year **without oil**, and how an **import cable to Iceland** (or Scotland) changes the new wind,
solar and storage that has to be built. Brownfield capacity expansion (course reader ch. 7) with a two-zone transport
model for the cable (reader ch. 6.4), one year in hourly steps (Oct 2025 to Sep 2026).

## Run it

Needs [Julia](https://julialang.org/downloads) 1.10 or newer (tested with 1.13.1). All data is included.

```
julia --project=. -e "using Pkg; Pkg.instantiate()"   # once: installs the pinned packages (JuMP, HiGHS, CSV, DataFrames)
julia --project=. run.jl                              # all scenarios, about 20-25 min
julia --project=. run.jl is_2030                      # only the main set (Iceland, 2030 demand), about 5 min
julia --project=. run.jl is_2030 cable_loss=0               # change settings (key=value)
```

All settings and their defaults (cable losses 3.5 %, output folder) are in
`src/config.jl`; see [docs/model.md](docs/model.md#settings).

Results are written to `results/` (one row per case: cost, new capacities, imports, cost split and checks).
Sets: `is_2030`, `gb_2030`, `is_today`, `gb_today` (`is` = Iceland, `gb` = Scotland).

## Main results (2030, default settings)

Extra system cost per year of an oil-free Faroese grid (`results/summary_2030.csv`):

- No cable: 44.5 M EUR/yr (new wind 156 MW, PV 249 MW, battery 712 MWh, pumped hydro 40 MW, 45 % curtailed).
- Cable to Iceland, size chosen by the model: 41.6 M EUR/yr (49.2 MW cable, 290 GWh imported, 9 MW new wind).
- Cable to Scotland, size chosen by the model: 49.3 M EUR/yr (37.9 MW cable).

So with the default cable cost the Iceland cable is about 2.9 M EUR/yr cheaper than no cable. This depends on the
cable price factor: with the earlier factor 1.6 no cable was cheapest (Iceland 50.1). See the limitations in
[docs/model.md](docs/model.md#limitations).

## Structure

```
run.jl              entry point: runs the scenarios, writes results/
break_even.jl       break-even cable price factor (cable_scale) vs. no cable
src/model.jl        the model: data loading, parameters, variables, objective, constraints
src/report.jl       result table and checks (energy balance, oil = 0, cost components = objective)
src/config.jl       all settings with their defaults
data/processed/     the CSV files the model reads (see data/README.md)
data/raw/           original downloads (SEV, Copernicus C3S, ERA5, Elma, Elexon, DEA catalogues) with sources and licences
pipeline/           Python scripts that turn data/raw into data/processed (optional, outputs are included)
results/            model results
docs/model.md       equations, all assumptions with sources, limitations
docs/cost_data.md   technology costs: DEA sheets, price year EUR2020, old vs new values
```

## Data pipeline (optional)

The processed files are included, so this is only needed to check how they were made. Python 3.10+,
`pip install -r requirements.txt`, then from the repository root:

```
python pipeline/1_prepare_base.py       # SEV + Elma -> demand, hydro inflow, biogas, Iceland price, SEV wind profile
python pipeline/2_add_c3s_profiles.py   # Copernicus C3S wind and solar profiles -> input_today_iceland.csv
python pipeline/3_add_gb_price.py       # Elexon GB price -> input_today_scotland.csv
python pipeline/4_scale_demand_2030.py  # demand x 1.186 -> input_2030_*.csv
python pipeline/5_add_power_curve_wind.py  # ERA5 wind speed x V117 power curve -> column ava_wind_pc in all input_*.csv
python pipeline/6_technologies_from_dea.py # DEA catalogues (data/raw/dea) -> technologies.csv, all costs EUR2020, 2030
```

The scripts reproduce the files in `data/processed/` byte for byte. `pipeline/download/` documents how the raw data was
downloaded; it is not needed.

## Main assumptions

- One model year for all hourly data: 1 Oct 2025 to 30 Sep 2026.
- No oil in any hour; demand is met in every hour.
- The cable only imports. The neighbour delivers any amount up to the cable size at its hourly day-ahead price
  (Iceland: Elma; Scotland: Elexon GB price).
- 2030 demand = today's hourly profile x 1.186 (578.5 GWh, peak 92.6 MW).
- Existing wind farms use SEV output / installed capacity (capacity factor 0.27). New wind: ERA5 100 m wind speed
  through a Vestas V117 power curve minus 12 % losses (0.41, group decision 20.11.2026; setting `wind_profile=c3s`
  switches back to the Copernicus C3S profile, 0.64). New solar: Copernicus C3S.
- Wind, solar, battery and pumped hydro costs from the current Danish Energy Agency technology catalogues
  (el/DH v0019, storage v0011), year 2030, all in EUR2020; 5 % discount rate. Old vs new values, price years and
  caveats: [docs/cost_data.md](docs/cost_data.md).
- Cable 450 km to Iceland, 400 km to Scotland; cost = fixed part + part per MW (Härtel et al., 2017, 2016 prices
  incl. their 25 % mark-up, x 1.2832 = CPI increase 2016-2026, group decision 29.11.2026); 3.5 % losses. Cable outages are not modelled (limitation, see docs/model.md).

The full list with sources is in [docs/model.md](docs/model.md).

## Data sources

SEV (Faroese utility, hourly production per plant) · Copernicus Climate Change Service (ERA5-based capacity
factors, CC BY 4.0) · Elma (Icelandic day-ahead market) · European Central Bank (exchange rates) · Elexon BMRS
(GB market index price) · ERA5 wind speed via Open-Meteo · Danish Energy Agency Technology Data. Details and attribution: [data/README.md](data/README.md).

Code: MIT licence (see `LICENSE`). Data: see the licences of the sources.

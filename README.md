# Faroe Islands without oil: build locally or import over a cable?

Group project for the CBS course Energy System Economics and Modelling (fall 2026):
Antonia Leuhusen, Connor Medeiros, Lukas Huber, Max Mittag.

The model asks what it costs per year to run the Faroese main grid without oil, and whether a cable to Iceland
or Scotland is cheaper than building more wind, solar and storage on the islands. It is a linear capacity
expansion model in Julia/JuMP (reader ch. 7) with a two-zone transport model for the cable (reader ch. 6.4),
for one year in hourly steps (Oct 2025 to Sep 2026).

## How to run

Julia 1.10 or newer (we used 1.13.1). All input data is in `data/processed/`.

```
julia --project=. -e "using Pkg; Pkg.instantiate()"   # once: installs JuMP, HiGHS, CSV, DataFrames
julia --project=. run.jl                              # main scenarios, about 35 min
julia --project=. break_even.jl                       # break-even cable price, about 5 min
julia --project=. sensitivities.jl                    # sensitivity runs of the report, about 50 min
```

## Files

```
src/model.jl        reads the inputs, computes the parameters, builds and solves the model
src/report.jl       one result row per case, with checks (energy balance, no oil, cost split)
run.jl              main scenarios -> results/summary_*.csv
break_even.jl       break-even cable price factor -> results/break_even/break_even_cable_scale.csv
sensitivities.jl    sensitivity runs -> results/sensitivities.csv
data/processed/     hourly input files and technologies.csv (see data/README.md)
docs/model.md       equations, notation and assumptions
docs/cost_data.md   cost data and sources
```

The hand-in ZIP has the model, `data/processed/` and `results/`. The data preparation (`pipeline/`, `data/raw/`)
and `docs/` are in the repository: https://github.com/maxmittag/faroe-energy-system-model

`results/summary_<is|gb>_<2030|today>.csv` has one row per case, `summary_2030.csv` and `summary_today.csv` have
both neighbours. Cases: `base_no_cable`, `<is|gb>_fixed_<MW>` (2030 only) and `is_variable_cap1000` /
`gb_variable_cap500` (cable size chosen by the model, at most 1000 / 500 MW). Main columns: `cost_MEUR` (extra
system cost per year), `ntc_MW` (cable size), `new_*_MW`, `import_GWh`. The `check_*` columns should be about 0
(for Iceland `check_cost_sum_err_EUR` equals minus the Landsnet fee per MWh, which is not in the cost split).

## Data sources

- SEV, Faroese utility, hourly production per plant: demand, hydro inflow, biogas, existing wind (https://www.sev.fo)
- Copernicus C3S, Climate and energy indicators for Europe: wind and solar capacity factors
  (https://cds.climate.copernicus.eu/datasets/sis-energy-derived-reanalysis)
- ERA5 wind speed at 100 m via the Open-Meteo archive: power-curve wind profile (https://open-meteo.com)
- Elma, Icelandic power exchange: Iceland import price (https://elma.is)
- Elexon BMRS market index price: Scotland import price (https://data.elexon.co.uk)
- European Central Bank exchange rates (https://data.ecb.europa.eu)
- Danish Energy Agency technology catalogues, el/DH v0019 and storage v0011 (https://ens.dk/media/8615/download,
  https://ens.dk/media/6589/download)
- Härtel et al. (2017), cable cost parameters (https://core.ac.uk/download/249983198.pdf); Landsnet tariff
  (https://www.landsnet.is); Ea Energy Analyses (2018), hydro reservoir

The Python scripts in pipeline/ that download and format the public raw data were written with help from generative AI; the model reads only data/processed/.

Code: MIT licence. Data: licences of the sources (details in `data/README.md`). The wind and solar profiles contain
modified Copernicus Climate Change Service information (2026), CC BY 4.0; the GB price contains BMRS data
© Elexon Limited 2026.

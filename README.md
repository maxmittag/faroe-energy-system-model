# Faroe Islands without oil: build locally or import over a cable?

Group project, Energy System Economics and Modelling, CBS, fall 2026:
Antonia Leuhusen, Connor Medeiros, Lukas Huber, Max Mittag.

What does it cost per year to run the Faroese main grid without oil in 2030, and is an import cable to Iceland or
Scotland cheaper than more local wind, solar and storage? Linear capacity expansion model (reader ch. 7) in
Julia/JuMP. The cable is an import link (reader ch. 6.4) priced at the neighbour's hourly market price. One year in
hourly steps, Oct 2025 to Sep 2026.

## Run

Julia 1.10 or newer (we used Julia 1.13, JuMP 1.32, HiGHS 1.26). All inputs are in `data/processed/`.

```
julia -e 'using Pkg; Pkg.add(["JuMP", "HiGHS", "CSV", "DataFrames"])'   # once
julia run.jl             # main cases, cable sizes, today's demand, hourly results (about 35 min)
julia sensitivities.jl   # sensitivities and break-even runs (about 30 min)
```

## Files

```
src/model.jl       inputs and parameters (load_inputs), the LP (solve_model)
src/report.jl      result row per case, hourly results, break-even cable price
run.jl             -> results/summary_2030.csv, summary_today.csv, hourly_2030.csv
sensitivities.jl   -> results/sensitivities.csv
data/processed/    hourly inputs and technologies.csv
```

Cases: `base_no_cable` (Self-Sufficient), `<is|gb>_fixed_<MW>` (fixed cable size), `is_variable_cap1000` and
`gb_variable_cap500` (cable size chosen by the model). The `check_*` columns test the cost split, the energy
balance, no oil and the cable limit. Equations, assumptions and data preparation (`docs/`, `pipeline/`):
https://github.com/maxmittag/faroe-energy-system-model

## Data

SEV (production per plant), Copernicus C3S and ERA5 via Open-Meteo (wind, solar), Elma and Elexon BMRS (prices),
ECB (exchange rates), Danish Energy Agency technology catalogues (costs), Härtel et al. (2017) (cable cost), Landsnet
(tariff). Contains modified Copernicus Climate Change Service information (2026), CC BY 4.0, and BMRS data
© Elexon Limited 2026. Code: MIT licence.

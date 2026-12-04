# Data preparation (not part of the hand-in)

These Python scripts turn the public raw data in `data/raw/` into the hourly input files in `data/processed/`.
They are not part of the hand-in and are kept only so that the data can be reproduced. AI tools were used to write
these scripts; they only format the public raw data (sources: `data/README.md` and the main `README.md`).
The model reads only `data/processed/`.

| Step | Script | Output |
|---|---|---|
| 1 | `1_prepare_base.py` | SEV + Elma -> `base_sev_elma.csv` (demand, hydro inflow, biogas, Iceland price, SEV wind profile) |
| 2 | `2_add_c3s_profiles.py` | Copernicus C3S wind and solar profiles -> `input_today_iceland.csv` |
| 3 | `3_add_gb_price.py` | Elexon GB price -> `input_today_scotland.csv` |
| 4 | `4_scale_demand_2030.py` | demand x 1.186 -> `input_2030_*.csv` |
| 5 | `5_add_power_curve_wind.py` | ERA5 wind speed x V117 power curve -> column `ava_wind_pc` in all `input_*.csv` |
| 6 | `6_technologies_from_dea.py` | DEA catalogues -> `technologies.csv` in EUR2020 (the committed file is EUR2025, converted afterwards, see `docs/cost_data.md`) |
| 7 | `7_calm_wind_year.py` | ERA5 2010-2026 -> `wind_calm_2020_21.csv` (calm wind year sensitivity) |

`download/` documents how the raw data was downloaded. Python 3.10+, `pip install -r requirements.txt`.

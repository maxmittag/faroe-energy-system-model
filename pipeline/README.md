# Data preparation

The Python scripts in pipeline/ that download and format the public raw data were written with help from generative AI; the model reads only data/processed/.
Run from the repository root (Python 3.10+, `pip install -r requirements.txt`):

1. `1_prepare_base.py`: SEV + Elma -> `base_sev_elma.csv` (demand, hydro inflow, biogas, Iceland price)
2. `2_add_c3s_profiles.py`: C3S wind and solar -> `input_today_iceland.csv`
3. `3_add_gb_price.py`: Elexon GB price -> `input_today_scotland.csv`
4. `4_scale_demand_2030.py`: demand x 1.186 -> `input_2030_*.csv`
5. `5_add_power_curve_wind.py`: ERA5 wind speed x V117 power curve -> column `ava_wind_pc`
6. `6_technologies_from_dea.py`: DEA catalogues -> `technologies.csv` in EUR2020 (we converted it to EUR2025 afterwards, see `docs/cost_data.md`)

`download/` shows how the raw data was downloaded.

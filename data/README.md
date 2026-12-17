# Data

The model reads only `processed/`. `raw/` has the original downloads, `pipeline/` turns them into `processed/`.

| File in `processed/` | Content |
|---|---|
| `input_2030_iceland.csv`, `input_2030_scotland.csv` | 2030 demand (today x 1.186) with the Iceland or Scotland price |
| `input_today_iceland.csv`, `input_today_scotland.csv` | today's demand with the Iceland or Scotland price |
| `base_sev_elma.csv` | availability of the existing wind farms (SEV output / installed capacity) |
| `technologies.csv` | costs (DEA, 2030, EUR2025, see `docs/cost_data.md`), lifetimes, efficiencies, existing capacities |

The hourly files have 8,760 rows (1 Oct 2025 00:00 to 30 Sep 2026 23:00 UTC) and the columns `hour, time_utc,
demand` (MW), `ava_wind, ava_pv` (C3S capacity factor), `ava_wind_pc` (power-curve wind), `hydro_inflow` (MWh per
hour), `biogas` (MW) and `pi` (import price, EUR/MWh).

Raw data (`raw/`): `sev/` SEV production per plant; `c3s/` Copernicus C3S capacity factors (cell 62.25 N / 6.75 W);
`era5/` ERA5 100 m wind speed via Open-Meteo (62.06 N / 6.85 W); `elma/` Elma prices and ECB exchange rates;
`elexon/` GB market index price; `dea/` DEA catalogues el/DH v0019 and storage v0011, unchanged.

Licences: C3S and ERA5 CC BY 4.0 (generated using / contains modified Copernicus Climate Change Service
information 2026; weather data by Open-Meteo.com). Elexon: contains BMRS data © Elexon Limited copyright and
database right 2026. DEA: CC BY 4.0. ECB: source European Central Bank. SEV and Elma: public on sev.fo and elma.is,
no licence stated, included only to make this student project reproducible.

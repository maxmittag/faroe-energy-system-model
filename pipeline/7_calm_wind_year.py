"""7_calm_wind_year.py - wind availability of the calmest ERA5 year (input of the calm-year sensitivity).

Wind of Oct 2020 to Sep 2021, the calmest of 16 ERA5 years 2010/11 to 2025/26 (lowest yearly mean and calmest
14 days), with the SAME method as step 5: ERA5 100 m wind speed x Vestas V117 power curve x (1 - 12 % losses).
- ava_new:      new wind, this profile.
- ava_existing: existing wind, the same hourly timing scaled to the measured SEV fleet level of the model year
                (cf_sev / cf_power_curve), so both move together.
Raw data: data/raw/era5/era5_wind_speed_100m_2010_2026.json.gz, Open-Meteo ERA5 archive, same point as step 5
(62.06 N / 6.85 W, snapped to 62.11 N / 6.96 W), hourly wind_speed_100m, 1 Oct 2010 to 30 Sep 2026.
Output: data/processed/wind_calm_2020_21.csv (8,760 rows: hour, ava_new, ava_existing).
"""
import gzip
import json
import pathlib

import numpy as np
import pandas as pd

ROOT = pathlib.Path(__file__).resolve().parent.parent
RAW = ROOT / "data" / "raw" / "era5" / "era5_wind_speed_100m_2010_2026.json.gz"
OUT = ROOT / "data" / "processed"

# Vestas V117-3.45 MW, simplified power curve (m/s -> kW), as in step 5
V = np.array([0, 2.9, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 25, 25.01, 40])
P_KW = np.array([0, 0, 20, 120, 290, 540, 880, 1320, 1860, 2450, 2990, 3350, 3450, 3450, 0, 0])
LOSS = 0.12

j = json.load(gzip.open(RAW, "rt"))
ws = pd.Series(j["hourly"]["wind_speed_100m"], index=pd.to_datetime(j["hourly"]["time"]))
cf = pd.Series(np.interp(ws.values, V, P_KW / 3450.0) * (1 - LOSS), index=ws.index)

i30 = pd.read_csv(OUT / "input_2030_iceland.csv")
base = pd.read_csv(OUT / "base_sev_elma.csv")
own = cf.loc["2025-10-01":"2026-09-30 23:00"]
assert len(own) == 8760 and abs(own.mean() - i30.ava_wind_pc.mean()) < 0.005, "same method as step 5"
calm = cf.loc["2020-10-01":"2021-09-30 23:00"].values
assert len(calm) == 8760
k = base.ava_wind.mean() / i30.ava_wind_pc.mean()          # SEV level / power-curve level of the model year
pd.DataFrame({"hour": range(1, 8761), "ava_new": calm.round(5), "ava_existing": np.clip(calm * k, 0, 1).round(5)}) \
    .to_csv(OUT / "wind_calm_2020_21.csv", index=False, lineterminator="\n")
print(f"model year CF {own.mean():.3f} (input {i30.ava_wind_pc.mean():.3f}); calm year CF {calm.mean():.3f}; "
      f"existing scaled CF {np.clip(calm * k, 0, 1).mean():.3f} (SEV {base.ava_wind.mean():.3f})")

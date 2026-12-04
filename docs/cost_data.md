# Cost data

All technology costs are Danish Energy Agency (DEA) values for the year 2030 (central estimate) in EUR2025, with a
5 % discount rate. `pipeline/6_technologies_from_dea.py` reads the two catalogues in `data/raw/dea/` and writes
EUR2020 values; we converted `technologies.csv` to EUR2025 afterwards (wind, battery and pumped hydro x 1.1705, PV
as published by DEA in EUR2025). The `source` column in `technologies.csv` still names the EUR2020 sheets.

| Item | Value (EUR2025) | Lifetime | Annual cost in the model | Source |
|---|---|---|---|---|
| Onshore wind | 1.342 M EUR/MW, fixed O&M 19,504 EUR/MW/yr | 30 yr | 106,812 EUR/MW/yr | DEA el/DH v0019, sheet 20, EUR2020 x 1.1705 |
| Solar PV, utility scale | 0.556 M EUR/MW (AC), fixed O&M 9,880 EUR/MW/yr | 40 yr | 42,296 EUR/MW/yr | DEA el/DH v0019, sheet 22 (EUR2025 as published) |
| Li-ion battery | 98 k EUR/MW + 228 k EUR/MWh, fixed O&M 9,471 EUR/MW/yr, 91 % round trip | 20 yr | 17,360 EUR/MW/yr + 18,315 EUR/MWh/yr | DEA storage v0011, sheet 180, EUR2020 x 1.1705 |
| Pumped hydro | 4.979 M EUR/MW (turbine), fixed O&M 9,958 EUR/MW/yr, 75 % round trip | 50 yr | 282,682 EUR/MW/yr | DEA storage v0011, sheet 160, EUR2020 x 1.1705; site Mýruverkið II (SEV) |
| Storage discharge | 1 EUR/MWh | | | course model |
| Existing oil, hydro, wind, battery | capacities only (sunk cost) | | | SEV plant list |
| Hydro reservoir | 5,850 MWh usable (50 % of 11.7 GWh) | | | Ea Energy Analyses (2018), Table 3 |
| Cable | fixed part + part per MW, 2016 prices x 1.2832 (CPI 2016-2026) | 40 yr, O&M 1 %/yr | Iceland 31.9 M EUR/yr + 88,166 EUR/MW/yr (with Landsnet fees); Scotland 28.9 M EUR/yr + 48,167 EUR/MW/yr | Härtel et al. (2017), Table 1, Eq. 2, 3 and 7 |
| Landsnet fees (Iceland) | 71,290 USD/yr, 41,527 USD/MW/yr, 2.1 USD/MWh + 213.5 ISK/MWh | | | Landsnet tariff; ECB rates (1.1616 USD and 143.94 ISK per EUR) |
| Import prices | Elma (Iceland), Elexon (GB, x 1.16 EUR/GBP), nominal 2025/26 | | | Elma; Elexon |

Notes:

- Battery: the MW cost is the DEA power component, the MWh cost is the energy component plus other project costs.
  Charge and discharge efficiency are sqrt(0.91) each.
- Pumped hydro: the whole cost is on the turbine MW (DEA total greenfield plant). Sheet 160 is labelled EUR2020, but
  note C says the values are a 2011 price level. We use them as published.
- Wind variable O&M (1.98 EUR/MWh) is not in the model, about 8 % of the wind annual cost.
- PV is per MW AC (DEA DC/AC ratio 1.3).

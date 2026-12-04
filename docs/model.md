# Model description

## Question

How much new wind, solar and storage does the Faroese main grid need to run one year without oil, and how does an
import cable to Iceland (or Scotland) change the build-out and the yearly cost?

## Model

Brownfield capacity expansion model (course reader ch. 7.1-7.2) for the zone Faroe Islands (FO), plus a transport model
(reader ch. 6.4) with a second zone, the neighbour (Iceland IS or Scotland GB). The neighbour is represented only by its
hourly day-ahead price. One year, 8,760 hours, one linear program, solved with HiGHS (interior point).
Code: `src/model.jl` (equations), `src/report.jl` (result table and checks), `run.jl` (settings and main
scenarios), `break_even.jl` (break-even cable price), `sensitivities.jl` (sensitivity runs of the report).

**Sets.** $T$ hours; $P$ = {wind, pv, oil, hydro, battery, phs}; $RES$ = {wind, pv}; $DISP$ = {oil, hydro, battery, phs};
$S$ = {battery, phs} $\subset DISP$.

**Variables.** $G_{disp,t}$ output (storage: discharge); $D^{stor}_{s,t}$ charge; $L^{stor}_{s,t}$ storage level;
$CU_t$ curtailment; $CAP^G_p, CAP^D_s, CAP^L_s$ new capacity; $F_{FO,IS,t}$ export, $F_{IS,FO,t}$ import;
$L^{hyd}_t$ hydro reservoir level; $SPILL_t$ spilled water; $NTC$ cable size (only in the "size chosen by the model" cases).

**Parameters.** $d_t$ demand; $ava_{res,t}$ availability of new capacity (Copernicus C3S); $ava^{ex}_{res,t}$
availability of existing capacity (SEV output / installed capacity); $g^{max}_p, d^{max}_s, l^{max}_s$ existing capacity;
$\eta^{in}_s, \eta^{out}_s$ efficiencies; $vc_p$ variable cost; $ann_p$ annuity incl. fixed O&M; $ntc$ cable size;
$bio_t$ fixed biogas output; $inflow_t$ water into the hydro reservoir; $\pi_t$ import price; $fix_x$ fixed yearly cable
cost, $var_x$ yearly cable cost per MW; $build$ = 1 if the run has a cable, else 0 (a parameter, not a variable);
$loss$ cable losses.

**Objective** (reader 7.1, plus trade and cable):

$$\min C = \sum_{disp,t} vc_{disp} \, G_{disp,t} + \sum_{p \in \{wind,pv,battery,phs\}} ann_p \, CAP^G_p + \sum_{s} ann^L_s \, CAP^L_s + \sum_t \pi_t \,(F_{IS,FO,t} - F_{FO,IS,t}) + fix_x \cdot build + var_x \cdot ntc$$

with $ann_p = OC_p \cdot \frac{r(1+r)^{n_p}}{(1+r)^{n_p}-1} + fom_p$ and $r$ = 5 %.

**Cable cost** (Härtel et al. 2017, Eq. 2-3, average parameter set; port of Lukas' PR "Cable: losses (3.5 %) and
realistic cost", 27.11.2026), with $l$ the cable length
in km, two converter stations, $s$ = 1.2832 price-level factor (CPI increase 2016-2026, see A22), $af$ the 40-year
annuity factor, 1 % O&M per year and, for Iceland only, the Landsnet fees ($fee^{fix}$ per year, $fee^{MW}$ per MW
and year; the per-MWh fee is added to $\pi_t$ in the objective):

$$fix_x = s\,(af + 0.01)\,\big(B_l\, l + B_0 + 2 N_0\big) + fee^{fix}, \qquad var_x = s\,(af + 0.01)\,\big(B_{lp}\, l + 2 N_p\big) + fee^{MW}$$

$B_{lp}$ = 970 EUR/MW/km, $B_l$ = 0.68 M EUR/km, $B_0$ = 0.70 M EUR, $N_p$ = 80,880 EUR/MW per station, $N_0$ = 28.38 M EUR
per station (2016 prices; they already include the paper's 25 % mark-up on contracted cost, Eq. 7). Iceland
(450 km, incl. Landsnet fees): $fix_x$ = 31.9 M EUR/yr, $var_x$ = 88,166 EUR/MW/yr, so 100 MW cost 40.7 M EUR/yr
(without the fees 31.8 / 52,416 / 37.1; Scotland 400 km, no fees: 28.9 / 48,167 / 33.7). **Build or not** is answered by comparing a cable run with the no-cable run; this gives the
same answer as a 0/1 variable but keeps the model an LP. The size chosen by the model answers "if we build, which size?".

**Energy balance in FO** (reader 6.4; its dual is the Faroese price):

$$\sum_{disp} G_{disp,t} + \sum_{res} \left( ava^{ex}_{res,t}\, g^{max}_{res} + ava_{res,t}\, CAP^G_{res} \right) + bio_t - \sum_s D^{stor}_{s,t} - CU_t + (1 - loss)\, F_{IS,FO,t} - F_{FO,IS,t} = d_t \quad \forall t$$

**Constraints**

| Constraint | Equation |
|---|---|
| Output | $G_{disp,t} \le g^{max}_{disp} + CAP^G_{disp}$ |
| Charging | $D^{stor}_{s,t} \le d^{max}_s + CAP^D_s$ |
| Storage level | $L^{stor}_{s,t} \le l^{max}_s + CAP^L_s$ |
| Curtailment | $CU_t \le \sum_{res} \left( ava^{ex}_{res,t}\, g^{max}_{res} + ava_{res,t}\, CAP^G_{res} \right)$ |
| Storage balance (cyclic) | $L^{stor}_{s,t+1} = L^{stor}_{s,t} + \eta^{in}_s D^{stor}_{s,t} - G_{s,t}/\eta^{out}_s$ |
| Hydro reservoir (cyclic) | $L^{hyd}_{t+1} = L^{hyd}_t + inflow_t - G_{hydro,t} - SPILL_t$, $\;L^{hyd}_t \le l^{max}_{hydro}$ |
| Without oil | $G_{oil,t} = 0$ |
| No new hydro or oil plants | $CAP^G_{hydro} = CAP^G_{oil} = 0$ |
| Battery: one inverter | $CAP^G_{battery} = CAP^D_{battery}$ |
| Pumped hydro site | $CAP^D_{phs} = 1.75\,CAP^G_{phs}$, $\;CAP^L_{phs} = 20\,CAP^G_{phs}$, $\;CAP^G_{phs} \le 40$ |
| Cable (reader 6.4) | $F_{FO,IS,t} \le ntc$, $\;F_{IS,FO,t} \le ntc$, $\;F_{FO,IS,t} + F_{IS,FO,t} \le ntc$ |
| Import only | $F_{FO,IS,t} = 0$ |
| Cable size chosen by the model | $ntc = NTC$, $\;0 \le NTC \le cap$ (1,000 MW; Scotland 500 and 1,000 MW) |

All variables are $\ge 0$. "Cyclic" means the level in the last hour connects to the first hour.

## Settings

The settings are named constants at the top of `run.jl`, each with its source; `load_inputs` in `src/model.jl` has
the same values as defaults (keyword arguments). Cable losses and cost are a port of Lukas' PR "Cable: losses
(3.5 %) and realistic cost" (27.11.2026).

| Setting (`run.jl` / `load_inputs`) | Value | Meaning |
|---|---|---|
| `CABLE_LOSS` / `cable_loss` | 0.035 | share of the imported energy lost in cable and converters (only $1-loss$ arrives, all is paid) |
| `CABLE_SCALE` / `cable_scale` | 1.2832 | price-level factor on the Härtel cable cost: CPI increase 2016-2026 of 28.32 % (group decision 29.11.2026). 1.0 = unscaled formula; 1.6 = earlier default (Celtic / Shetland calibration) |
| `WIND_PROFILE` / `wind_profile` | `"power_curve"` | profile of NEW wind: `power_curve` = ERA5 wind speed x Vestas V117 power curve x (1 - 12 %), capacity factor 0.41 (column `ava_wind_pc`); `c3s` = Copernicus C3S, 0.64 (column `ava_wind`, sensitivity) |
| `EXISTING_WIND_PROFILE` / `existing_wind_profile` | `"sev"` | profile of the EXISTING 61.55 MW: `sev` = SEV output / installed capacity (0.27); `power_curve` = same profile as new wind (sensitivity) |

**Wind profile (power curve).** The C3S capacity factor of 0.64 is far above what Faroese parks deliver (Gellingaklettur
about 0.45, Húsahagi about 0.40, actual output after curtailment, so a lower bound). Following the group decision of
20.11.2026, new wind uses a profile built in `pipeline/5_add_power_curve_wind.py`: hourly ERA5 wind speed at 100 m
(Open-Meteo ERA5 archive, 62.06 N / 6.85 W, central Streymoy) through a simplified Vestas V117-3.45 MW power curve
(cut-in 3, rated 13, cut-out 25 m/s, hub ~100 m), minus 12 % for wake, availability and electrical losses (own
assumption, same idea as renewables.ninja: reanalysis wind -> power curve -> correction, Staffell & Pfenninger 2016).
Result: capacity factor 0.413, hourly correlation with C3S 0.87. The C3S column stays in the input files.

## Scenarios

`run.jl` loops over the two demand cases and the two neighbours:

| Demand | Neighbour, cable length | Cases | Output |
|---|---|---|---|
| 2030 (today x 1.186), main | Iceland, 450 km | no cable; fixed 5, 10, ..., 100 MW; size chosen by the model (limit 1,000 MW) | `summary_is_2030.csv` |
| 2030 | Scotland, 400 km | fixed 5 to 100 MW; size chosen (limit 500 MW, again with 1,000 MW if the limit binds); check: no cable with the GB file | `summary_gb_2030.csv` |
| today | Iceland | as above | `summary_is_today.csv` |
| today | Scotland | as above | `summary_gb_today.csv` |

`break_even.jl`: cable price factor at which the cable costs as much as going alone (2030). `sensitivities.jl`:
the sensitivity runs of the report, one block per changed input or extra constraint (see `results/README.md`).

## Assumptions

Type: **F** = fact from a source, **G** = group decision, **A** = own assumption.

| ID | Assumption | Value | Source | Type |
|---|---|---|---|---|
| A01 | Without oil | $G_{oil,t} = 0$ in every hour; demand met in every hour (no load shedding) | group | G |
| A02 | One model year for all hourly inputs | 1 Oct 2025 to 30 Sep 2026, 8,760 h, UTC | group; lecturer feedback | G |
| A03 | Import only | no export over the cable | group meeting 28.10.2026 | G |
| A04 | Neighbour = hourly price only | Elma (Iceland) or Elexon GB price; the neighbour always delivers up to $ntc$ at that price | Elma; Elexon | G |
| A05 | Imported power counts as renewable | Iceland's grid is almost fully hydro and geothermal | group | G |
| A06 | Demand today | sum of main-grid production per hour (no interconnector today): 487.8 GWh, peak 78.1 MW | SEV | F + A |
| A07 | Demand 2030 | today's hourly profile x 600/506 = 1.186: 578.5 GWh, peak 92.6 MW | group | G |
| A08 | Main grid only | Suðuroy (separate grid, about 7 % of Faroese demand) excluded | group | G |
| A09 | Existing wind | 61.55 MW (Neshagi 4.65, Húsahagi 11.7, Gellingaklettur 25.2, Flatnahagi 18, Vestmanna 2) | SEV plant list | F |
| A10 | Availability of existing wind | SEV output / installed capacity (capacity factor 0.27; contains curtailment) | SEV | G |
| A11 | Availability of new solar | Copernicus C3S, grid cell 62.25 N / 6.75 W (capacity factor 0.083) | C3S | F + A |
| A11b | Availability of new wind | ERA5 100 m wind speed (Open-Meteo archive, 62.06 N / 6.85 W) x Vestas V117-3.45 MW power curve x (1 - 12 % losses): capacity factor 0.41 (C3S: 0.64, sensitivity in `sensitivities.jl`) | group 20.11.2026; ERA5 (Copernicus/ECMWF) via Open-Meteo; Vestas datasheet (shape, rounded); losses own assumption after Staffell & Pfenninger (2016) | G + A |
| A12 | Existing PV in the main grid | 0 MW | SEV | F |
| A13 | One profile per technology, no site limits for new wind and PV | | stylised | A |
| A14 | Existing hydro | 37.3 MW, one aggregated reservoir, 5.85 GWh usable (50 % of 11.7 GWh) | SEV plant list; Ea Energy Analyses (2018) | F |
| A15 | Hydro inflow | monthly SEV hydro production, flat within the month | SEV | F + A |
| A16 | Biogas fixed as produced; existing battery 12 MW / 12.5 MWh | | SEV | F |
| A17 | Wind cost | 1.342 M EUR2025/MW, fixed O&M 19,504 EUR/MW/yr, 30 yr (variable O&M not modelled) | DEA el/DH v0019, sheet 20, 2030, EUR2020 x 1.1705 ([cost_data.md](cost_data.md)) | F |
| A18 | Solar cost | 0.556 M EUR2025/MW, fixed O&M 9,880 EUR/MW/yr, 40 yr | DEA el/DH v0019, sheet 22, 2030, EUR2025 as published (Danish, not Faroe-specific) | F |
| A19 | Battery cost | 98 k EUR2025/MW + 228 k EUR2025/MWh, fixed O&M 9,471 EUR/MW/yr, 20 yr, round trip 91 % (AC) | DEA storage v0011, sheet 180, 2030, EUR2020 x 1.1705 | F |
| A20 | Pumped hydro option | 4.98 M EUR2025/MW, fixed O&M 9,958 EUR/MW/yr, 50 yr, round trip 75 %; max 40 MW turbine, pump 1.75 x turbine, 20 h | DEA storage v0011, sheet 160 (header EUR2020, note C: 2011 level) x 1.1705; SEV Mýruverkið II | F |
| A21 | Storage discharge cost | 1 EUR/MWh | course model | F |
| A22 | Cable cost | fixed part + part per MW (see above), 2016 parameters x 1.2832 (CPI increase 2016-2026 of 28.32 %, so 2026 prices); the 25 % mark-up from contracted to total project cost is already in the parameters (Härtel et al. 2017, Eq. 7), no further mark-up; 40 yr, O&M 1 %/yr | Härtel et al. (2017), Table 1 and Eq. 7; CPI factor and "no extra mark-up" = group decision 29.11.2026 (Lukas), replaces the earlier factor 1.6; O&M own assumption | F + G |
| A23 | Cable length | Iceland 450 km, Scotland 400 km | NAEN (2016), p. 9 and Table 1 | F |
| A24 | Discount rate | 5 % real | common value | A |
| A25 | Existing plants are sunk | cost = additional yearly cost of the oil-free system | reader 7.2 | A |
| A26 | Cable losses | 3.5 % of imports | North Sea Link 3.5-4 % (futurewatt.co.uk, author's estimate) | A |
| A26b | Cable outages | not in the main model: the cable is always available; 60-day outages are a sensitivity (`sensitivities.jl`) | group decision 27.11.2026 | G |
| A27 | Curtailment free; perfect foresight over the year | | course model | F |
| A28 | No grid inside the Faroes, no frequency or inertia | | course model | F |
| A29 | One price year for technology costs | wind, PV, battery, pumped hydro in EUR2025 (DEA EUR2020 values x 1.1705; PV published in EUR2025); cable in 2026 prices (CPI, x 1.2832); import prices nominal 2025/26 | DEA el/DH v0019, storage v0011; group update 29.11.2026; [cost_data.md](cost_data.md) | A |
| A30 | GB price | Elexon Market Index (APXMIDP) x 1.16 EUR/GBP | Elexon | A |

## Limitations

- **Price-taking neighbour.** Elma is a thin market; a 25-100 MW cable is as large as its whole traded volume. The model
  assumes Iceland always delivers at that price, also in dry years. With the GB price and free cable size, the result
  only follows the size limit.
- **Wind availability.** Existing farms use curtailed SEV output (0.27), new wind an uncurtailed power-curve profile
  (0.41; C3S gives 0.64). Both levels are uncertain; the gap drives how much new wind is built. The 12 % loss factor
  and the single ERA5 point are own assumptions; real parks (~0.40-0.45 after curtailment) suggest 0.41 is not too high.
- **Cable cost decides the headline.** With the default (Härtel et al. 2017 x CPI 1.2832, plus Landsnet fees) the
  Iceland cable is cheaper than no cable (44.5 vs 52.1 M EUR/yr, 2030). Break-even factor: Iceland 1.57, Scotland
  1.33 (`results/break_even/`), so the Iceland cable may cost about 22 % more than estimated. Only the 25 % mark-up
  already in the source is used, no project-specific mark-up.
- **Price years.** The DEA technology costs are in 2025 prices, the cable cost is CPI-adjusted to 2026 prices. This
  slightly disadvantages the cable.
- **CPI is a general inflation index**, not a cable or HVDC cost index. Subsea cable prices rose faster than general
  inflation in recent years, so the cable cost here is likely a lower bound.
- **2017 parameter set, not the 2023 update.** Vrana & Härtel (2023, EEM, DOI 10.1109/EEM58374.2023.10161832, open
  access) give a new parameter set (IQEF, 2023 prices, different overhead method: owner's CAPEX = contracted cost
  x about 1.21). It is not used, because the group decision (CPI 2016-2026, 25 % mark-up) refers to the 2017
  parameters. Rough check: IQEF gives about 230 M EUR (2023 prices) for a 100 MW, 450 km link, against 543 M EUR
  (2026 prices) here, so the 2023 set would make the cable clearly cheaper still.
- **Cable outages are not in the main model** (group decision): the cable is always available and no backup plant is
  costed. A single subsea cable can fail for weeks (average repair about 60 days, ENTSO-E/Europacable), so the cable
  cases are optimistic on security of supply. `sensitivities.jl` tests a 60-day outage (block 8).
- **One weather year, perfect foresight, flat demand scaling** (the real 2030 profile is probably more winter-heavy).
- **No grid physics.** Frequency, inertia and reserves are not modelled; running with exactly zero oil may need extra
  equipment that is not costed.

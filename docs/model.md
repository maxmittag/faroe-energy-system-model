# Model description

## Question

How much new wind, solar and storage does the Faroese main grid need to run one year without oil, and how does an
import cable to Iceland (or Scotland) change the build-out and the yearly cost?

## Model

Capacity expansion model for the existing system (reader ch. 7.1-7.2) for the zone Faroe Islands (FO), plus a
transport model (reader ch. 6.4) with a second zone, the neighbour (Iceland IS or Scotland GB). The neighbour is only
its hourly day-ahead price. One year, 8,760 hours, one linear program, solved with HiGHS (interior point).

**Sets.** $T$ hours; $P$ = {wind, pv, oil, hydro, battery, phs}; $RES$ = {wind, pv}; $DISP$ = {oil, hydro, battery, phs};
$S$ = {battery, phs} $\subset DISP$.

**Variables.** $G_{disp,t}$ output (storage: discharge); $D^{stor}_{s,t}$ charge; $L^{stor}_{s,t}$ storage level;
$CU_t$ curtailment; $CAP^G_p, CAP^D_s, CAP^L_s$ new capacity; $F_{IS,FO,t}$ import (no export);
$L^{hyd}_t$ hydro reservoir level; $SPILL_t$ spilled water; $NTC$ cable size (only when the model chooses the size).

**Parameters.** $d_t$ demand; $ava_{res,t}$ availability of new capacity (wind: power curve, solar: C3S);
$ava^{ex}_{res,t}$ availability of existing capacity (SEV output / installed capacity); $g^{max}_p, d^{max}_s, l^{max}_s$
existing capacity; $\eta^{in}_s, \eta^{out}_s$ efficiencies; $vc_p$ variable cost; $ann_p$ annuity incl. fixed O&M;
$ntc$ cable size; $bio_t$ biogas output; $inflow_t$ water into the hydro reservoir; $\pi_t$ import price;
$fee^{MWh}$ Landsnet fee per imported MWh (Iceland only, else 0); $fix_x$ fixed yearly cable cost; $var_x$ yearly
cable cost per MW; $build$ = 1 if the run has a cable, else 0 (a parameter, not a variable); $loss$ cable losses.

**Objective** (reader 7.1, plus import and cable):

$$\min C = \sum_{disp,t} vc_{disp} \, G_{disp,t} + \sum_{p \in \{wind,pv,battery,phs\}} ann_p \, CAP^G_p + \sum_{s} ann^L_s \, CAP^L_s + \sum_t (\pi_t + fee^{MWh}) \, F_{IS,FO,t} + fix_x \cdot build + var_x \cdot ntc$$

with $ann_p = OC_p \cdot \frac{r(1+r)^{n_p}}{(1+r)^{n_p}-1} + fom_p$ and $r$ = 5 %.

**Cable cost** (Härtel et al. 2017, Eq. 2-3, average parameter set), with $l$ the cable length in km, two converter
stations, $s$ = 1.2832 (CPI increase 2016-2026), $af$ the 40-year annuity factor, 1 % O&M per year and, for Iceland
only, the Landsnet fees ($fee^{fix}$ per year, $fee^{MW}$ per MW and year; $fee^{MWh}$ = 3.29 EUR/MWh is in the
objective):

$$fix_x = s\,(af + 0.01)\,\big(B_l\, l + B_0 + 2 N_0\big) + fee^{fix}, \qquad var_x = s\,(af + 0.01)\,\big(B_{lp}\, l + 2 N_p\big) + fee^{MW}$$

$B_{lp}$ = 970 EUR/MW/km, $B_l$ = 0.68 M EUR/km, $B_0$ = 0.70 M EUR, $N_p$ = 80,880 EUR/MW per station, $N_0$ = 28.38 M EUR
per station (2016 prices, incl. the paper's 25 % mark-up on contracted cost, Eq. 7). Iceland (450 km, with fees):
$fix_x$ = 31.9 M EUR/yr, $var_x$ = 88,166 EUR/MW/yr. Scotland (400 km): 28.9 M EUR/yr, 48,167 EUR/MW/yr.
Whether to build a cable at all is answered by comparing a cable run with the no-cable run, so the model stays an LP.

**Energy balance in FO** (reader 6.4):

$$\sum_{disp} G_{disp,t} + \sum_{res} \left( ava^{ex}_{res,t}\, g^{max}_{res} + ava_{res,t}\, CAP^G_{res} \right) + bio_t - \sum_s D^{stor}_{s,t} - CU_t + (1 - loss)\, F_{IS,FO,t} = d_t \quad \forall t$$

Its dual $\lambda_t$ is the hourly price (EUR/MWh) in `results/hourly_2030.csv`.

**Constraints**

| Constraint | Equation |
|---|---|
| Output | $G_{disp,t} \le g^{max}_{disp} + CAP^G_{disp}$ |
| Charging | $D^{stor}_{s,t} \le d^{max}_s + CAP^D_s$ |
| Storage level | $L^{stor}_{s,t} \le l^{max}_s + CAP^L_s$ |
| Curtailment | $CU_t \le \sum_{res} \left( ava^{ex}_{res,t}\, g^{max}_{res} + ava_{res,t}\, CAP^G_{res} \right)$ |
| Storage balance (cyclic) | $L^{stor}_{s,t+1} = L^{stor}_{s,t} + \eta^{in}_s D^{stor}_{s,t} - G_{s,t}/\eta^{out}_s$ |
| Hydro reservoir (cyclic) | $L^{hyd}_{t+1} = L^{hyd}_t + inflow_t - G_{hydro,t} - SPILL_t$, $\;L^{hyd}_t \le l^{max}_{hydro}$ |
| No oil | $G_{oil,t} = 0$ |
| No new hydro or oil plants | $CAP^G_{hydro} = CAP^G_{oil} = 0$ |
| Battery: one inverter | $CAP^G_{battery} = CAP^D_{battery}$ |
| Pumped hydro site | $CAP^D_{phs} = 1.75\,CAP^G_{phs}$, $\;CAP^L_{phs} = 20\,CAP^G_{phs}$, $\;CAP^G_{phs} \le 40$ |
| Cable, import only (reader 6.4) | $F_{IS,FO,t} \le ntc$ |
| Cable size chosen by the model | $ntc = NTC$, $\;0 \le NTC \le cap$ (Iceland 1,000 MW, Scotland 500 MW) |

All variables are $\ge 0$. Cyclic means the level after the last hour connects to the first hour.

## Scenarios

`run.jl`: for 2030 demand, no cable, fixed cable sizes 5 to 100 MW and the size chosen by the model, for Iceland
(450 km) and Scotland (400 km). For today's demand, no cable and the size chosen by the model. The hourly operation
and prices of the three 2030 main cases go to `results/hourly_2030.csv`.
`break_even.jl`: the cable price factor at which the cable costs as much as going alone (2030), with the function
`break_even` in `src/report.jl` (also used in `sensitivities.jl` for other demand levels).
`sensitivities.jl`: one block per changed input or extra constraint (2030, Iceland).

## Assumptions

Type: F = fact from a source, G = group choice, A = own assumption.

| ID | Assumption | Value | Source | Type |
|---|---|---|---|---|
| A01 | No oil | $G_{oil,t} = 0$ in every hour; demand met in every hour | group | G |
| A02 | One model year for all hourly inputs | 1 Oct 2025 to 30 Sep 2026, 8,760 h, UTC | group | G |
| A03 | Import only | no export over the cable (no export variable in the model) | group | G |
| A04 | Neighbour = hourly price only | Elma (Iceland) or Elexon GB price; it always delivers up to $ntc$ at that price | Elma; Elexon | G |
| A05 | Imported power counts as renewable | Iceland's grid is almost all hydro and geothermal | group | G |
| A06 | Demand today | main-grid production per hour: 487.8 GWh, peak 78.1 MW | SEV | F + A |
| A07 | Demand 2030 | today's profile x 600/506 = 1.186: 578.5 GWh, peak 92.6 MW | group | G |
| A08 | Main grid only | Suðuroy (separate grid, about 7 % of demand) left out | group | G |
| A09 | Existing wind | 61.55 MW (Neshagi 4.65, Húsahagi 11.7, Gellingaklettur 25.2, Flatnahagi 18, Vestmanna 2) | SEV plant list | F |
| A10 | Availability of existing wind | SEV output / installed capacity, capacity factor 0.27 (includes curtailment) | SEV | G |
| A11 | Availability of new solar | C3S, cell 62.25 N / 6.75 W, capacity factor 0.083 | C3S | F + A |
| A12 | Availability of new wind | ERA5 100 m wind speed (62.06 N / 6.85 W) x Vestas V117-3.45 MW power curve x (1 - 10.2 % losses: 2 % availability, 2.5 % electrical, 6 % wake), capacity factor 0.42 (C3S: 0.64, sensitivity) | ERA5 via Open-Meteo; Vestas datasheet; losses from Vestas (2017) V117 LCA; NREL reference plant about 17 % (Stehly & Duffy 2021) | G + A |
| A13 | No existing PV in the main grid; one profile per technology, no site limits for new wind and PV | | SEV | F + A |
| A14 | Existing hydro | 37.3 MW, one reservoir, 5.85 GWh usable (50 % of 11.7 GWh) | SEV plant list; Ea Energy Analyses (2018) | F |
| A15 | Hydro inflow | monthly SEV hydro production, flat within the month | SEV | F + A |
| A16 | Biogas fixed as produced; existing battery 12 MW / 12.5 MWh | | SEV | F |
| A17 | Technology costs | DEA catalogues, year 2030, EUR2025, see [cost_data.md](cost_data.md) | DEA | F |
| A18 | Storage discharge cost | 1 EUR/MWh | course model | F |
| A19 | Cable cost | fixed part + part per MW, 2016 parameters x 1.2832 (CPI 2016-2026), no extra mark-up; 40 yr, O&M 1 %/yr | Härtel et al. (2017), Table 1 and Eq. 7 | F + G |
| A20 | Landsnet fees (Iceland) | per year, per MW and per MWh | Landsnet tariff | F |
| A21 | Cable length | Iceland 450 km, Scotland 400 km | NAEN (2016), p. 9 and Table 1 | F |
| A22 | Cable losses | 3.5 % of imports | North Sea Link 3.5-4 % (futurewatt.co.uk) | A |
| A23 | Cable always available | outages only as a sensitivity | group | G |
| A24 | Discount rate | 5 % real | | A |
| A25 | Existing plants are sunk | cost = extra yearly cost of the oil-free system | reader 7.2 | A |
| A26 | Curtailment is free; perfect foresight over the year | | course model | F |
| A27 | No grid inside the Faroes, no frequency or inertia | | course model | F |
| A28 | GB price | Elexon market index price x 1.16 EUR/GBP | Elexon | A |

## Limitations

- Price-taking neighbour: Elma is a thin market and a 25-100 MW cable is about as large as its whole traded volume.
  The model assumes Iceland always delivers at that price, also in dry years.
- Wind availability: existing farms use curtailed SEV output (0.27), new wind an uncurtailed power-curve profile
  (0.42; C3S gives 0.64). The gap between the two drives how much new wind is built.
- The cable cost decides the result. The break-even price factor is 1.57 for Iceland and 1.33 for Scotland (we use
  1.2832). CPI is a general index, not a cable cost index, so the cable cost may be too low.
- The cable is always available. A subsea cable can be out for weeks (average repair about 60 days, ENTSO-E and
  Europacable), so the cable cases are optimistic on security of supply.
- One weather year, perfect foresight, demand scaled by one factor (the real 2030 profile is probably more
  winter-heavy). No frequency, inertia or reserves.

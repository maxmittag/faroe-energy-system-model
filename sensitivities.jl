# =============================================================================
#  Sensitivity runs used in the report (2030 demand, Iceland 450 km, other settings as in run.jl).
#
#    julia --project=. sensitivities.jl          (about 60 min, about 70 model runs)
#
#  Each block changes ONE thing and solves the no-cable case ("alone") and/or the Iceland case with the cable
#  size chosen by the model (limit 1000 MW), as in run.jl. An input is changed by copying the inputs with
#  merge(d, (field = new value,)). A rule that is not in the main model (cable outage, oil backup, import limit)
#  is added as one extra constraint to the solved model, which is then solved again. src/model.jl is not changed.
#
#  Output: results/sensitivities.csv, one row per run: cost, cable size, new capacities, and the run it is
#  compared with in the report (compare_name, compare_cost_MEUR). Blocks 10 and 11 add the demand break-even
#  (demand_factor) and the break-even cable price factor per demand level (break_even_scale).
# =============================================================================
include(joinpath(@__DIR__, "src", "model.jl"))
include(joinpath(@__DIR__, "src", "report.jl"))

const OUTFILE = joinpath(@__DIR__, "results", "sensitivities.csv")
const CAP = 1000.0                    # size limit of the model-chosen Iceland cable (as in run.jl)

# inputs of the main case: 2030 demand, Iceland, settings as in run.jl (the defaults of load_inputs)
d = load_inputs("input_2030_iceland.csv"; cable_km = 450.0)
T = d.T

solve_alone(d) = solve_model(d, 0.0)                              # no cable
solve_cable(d) = solve_model(d, 0.0; endo = true, cap = CAP)      # Iceland cable, size chosen by the model
cost(m) = objective_value(m) / 1e6                                # M EUR per year

# Adds one row to the table and writes the file (so finished runs are kept if a later run fails).
rows = DataFrame()
function add_row!(name, description, m, d; neighbour, compare_name, compare_cost, demand_factor = 1.186,
                  oil_GWh = 0.0)
    r = report(name, m, d, 0.0; counterpart = neighbour, case_type = "sensitivity", demand_case = "2030",
               ntc_fixed = 0.0, cap = neighbour == "none" ? NaN : CAP)
    r.status[1] == "OPTIMAL" || error("$name: solver status ", r.status[1])
    append!(rows, DataFrame(name = name, description = description, neighbour = neighbour,
        demand_factor = demand_factor, cost_MEUR = r.cost_MEUR[1], ntc_MW = r.ntc_MW[1],
        new_wind_MW = r.new_wind_MW[1], new_pv_MW = r.new_pv_MW[1], new_bat_MW = r.new_bat_MW[1],
        new_bat_MWh = r.new_bat_MWh[1], new_phs_MW = r.new_phs_MW[1], import_GWh = r.import_GWh[1],
        curtail_share = r.curtail_share[1], oil_GWh = oil_GWh,
        compare_name = compare_name, compare_cost_MEUR = compare_cost), cols = :union)
    CSV.write(OUTFILE, rows)
end

# ----------------------------------------------------------------------------- 0) main cases (reference)
# Same as base_no_cable and is_variable_cap1000 in results/summary_2030.csv.
m_alone = solve_alone(d)
m_iceland = solve_cable(d)
cost_alone, cost_iceland = cost(m_alone), cost(m_iceland)
add_row!("base_no_cable", "main case: no cable", m_alone, d;
         neighbour = "none", compare_name = "is_variable_cap1000", compare_cost = cost_iceland)
add_row!("is_variable_cap1000", "main case: Iceland cable, size chosen by the model", m_iceland, d;
         neighbour = "Iceland", compare_name = "base_no_cable", compare_cost = cost_alone)

# ----------------------------------------------------------------------------- 1) new wind with the C3S profile
# Copernicus C3S capacity factor for new wind (CF 0.64) instead of the power-curve profile (CF 0.41).
d_c3s = load_inputs("input_2030_iceland.csv"; cable_km = 450.0, wind_profile = "c3s")
m1, m2 = solve_alone(d_c3s), solve_cable(d_c3s)
add_row!("c3s_nocable", "new wind with the Copernicus C3S profile (CF 0.64): alone", m1, d_c3s;
         neighbour = "none", compare_name = "c3s_is", compare_cost = cost(m2))
add_row!("c3s_is", "new wind with the Copernicus C3S profile (CF 0.64): Iceland", m2, d_c3s;
         neighbour = "Iceland", compare_name = "c3s_nocable", compare_cost = cost(m1))

# ----------------------------------------------------------------------------- 2) existing wind on the power curve
# The existing 61.55 MW get the same power-curve profile as new wind (CF 0.41) instead of the SEV output (CF 0.27).
d_ex = load_inputs("input_2030_iceland.csv"; cable_km = 450.0, existing_wind_profile = "power_curve")
m1, m2 = solve_alone(d_ex), solve_cable(d_ex)
add_row!("exwindpc_nocable", "existing wind on the power curve (CF 0.41): alone", m1, d_ex;
         neighbour = "none", compare_name = "exwindpc_is", compare_cost = cost(m2))
add_row!("exwindpc_is", "existing wind on the power curve (CF 0.41): Iceland", m2, d_ex;
         neighbour = "Iceland", compare_name = "exwindpc_nocable", compare_cost = cost(m1))

# ----------------------------------------------------------------------------- 3) calm wind year
# Wind of the calmest ERA5 year of 16 (Oct 2020 to Sep 2021), same power-curve method as the model year
# (data/processed/wind_calm_2020_21.csv, pipeline/7_calm_wind_year.py). Existing wind: same hourly timing,
# scaled to the SEV level of the model year. All other inputs of the model year.
calm = CSV.read(joinpath(DATA_DIR, "wind_calm_2020_21.csv"), DataFrame)
d_calm = merge(d, (availability = Dict("wind" => Vector(calm.ava_new), "pv" => d.availability["pv"]),
                   availability_existing = Dict("wind" => Vector(calm.ava_existing),
                                                "pv" => d.availability_existing["pv"])))
m1, m2 = solve_alone(d_calm), solve_cable(d_calm)
add_row!("calm2021_nocable", "wind of the calmest ERA5 year 2020/21: alone", m1, d_calm;
         neighbour = "none", compare_name = "calm2021_is", compare_cost = cost(m2))
add_row!("calm2021_is", "wind of the calmest ERA5 year 2020/21: Iceland", m2, d_calm;
         neighbour = "Iceland", compare_name = "calm2021_nocable", compare_cost = cost(m1))

# ----------------------------------------------------------------------------- 4) solar at pilot yield
# New solar at 602 full-load hours (mid of the Faroese pilot plants, 584-620 h, Tróndheim et al. 2021)
# instead of 731 h of the C3S profile: the whole PV profile is scaled down.
pv_factor = 602.0 / (sum(d.availability["pv"]) / length(T) * 8760)
d_pv = merge(d, (availability = Dict("wind" => d.availability["wind"], "pv" => d.availability["pv"] .* pv_factor),))
m1, m2 = solve_alone(d_pv), solve_cable(d_pv)
add_row!("pv602_nocable", "solar at the Faroese pilot yield (602 h): alone", m1, d_pv;
         neighbour = "none", compare_name = "pv602_is", compare_cost = cost(m2))
add_row!("pv602_is", "solar at the Faroese pilot yield (602 h): Iceland", m2, d_pv;
         neighbour = "Iceland", compare_name = "pv602_nocable", compare_cost = cost(m1))

# ----------------------------------------------------------------------------- 5) pumped hydro up to 100 MW
# Site limit of the pumped hydro plant 100 MW instead of 40 MW (going alone only).
d_phs = merge(d, (phs_cap_max = 100.0,))
m1 = solve_alone(d_phs)
add_row!("phs100_nocable", "pumped hydro site limit 100 MW instead of 40: alone", m1, d_phs;
         neighbour = "none", compare_name = "is_variable_cap1000", compare_cost = cost_iceland)

# ----------------------------------------------------------------------------- 6) Icelandic price doubled
# Elma price x 2 in every hour (thin market); the Landsnet fees stay as they are.
d_price = merge(d, (pi_import = d.pi_import .* 2.0,))
m2 = solve_cable(d_price)
add_row!("price_x2.0_is", "Icelandic (Elma) price doubled: Iceland", m2, d_price;
         neighbour = "Iceland", compare_name = "base_no_cable", compare_cost = cost_alone)

# ----------------------------------------------------------------------------- 7) Iceland sells at most half the Elma volume
# Extra constraint: yearly import <= half of the volume traded on Elma in the model year
# (306.6 GWh, sum of the hourly volumes in data/raw/elma/elma_dayahead.csv, Oct 2025 to Sep 2026).
m2 = solve_cable(d)
@constraint(m2, ImportLimit, sum(m2[:F_IS_FO][t] for t in T) * d.dispatch_scale <= 0.5 * 306.6e3)
optimize!(m2)
add_row!("impcap50_is", "Iceland sells at most half the Elma volume (153.3 GWh): Iceland", m2, d;
         neighbour = "Iceland", compare_name = "base_no_cable", compare_cost = cost_alone)

# ----------------------------------------------------------------------------- 8) 60-day cable outage
# Average repair time of a subsea cable: 60 days (ENTSO-E and Europacable 2019). The outage is put in the
# hardest 60-day window: the most demand left after existing wind, biogas and hydro inflow.
hours_out = 60 * 24
residual = d.demand .- d.availability_existing["wind"] .* d.g_max["wind"] .- d.bio .- d.inflow
window_sum = [sum(residual[i:i+hours_out-1]) for i in 1:length(T)-hours_out+1]
first_hour = argmax(window_sum)
W = first_hour:first_hour+hours_out-1              # hours 4846 to 6285 (20 April to 19 June)
println("\noutage window: hours ", first(W), " to ", last(W)); flush(stdout)

# 8a) foreseen outage, no oil allowed: the model plans the system (cable size and local backup) knowing the outage
m2 = solve_cable(d)
for t in W
    @constraint(m2, m2[:F_IS_FO][t] == 0)          # no import during the outage
end
optimize!(m2)
add_row!("outage60_nooil_is", "foreseen 60-day cable outage, no oil: Iceland", m2, d;
         neighbour = "Iceland", compare_name = "base_no_cable", compare_cost = cost_alone)

# 8b) foreseen outage, the existing oil plant may run during the outage only, fuel at 100 or 250 EUR/MWh
for (name, oil_price) in (("outage60_oil100_is", 100.0), ("outage60_oilbackup_is", 250.0))
    m = solve_cable(d)
    for t in W
        @constraint(m, m[:F_IS_FO][t] == 0)                                     # no import during the outage
        delete(m, m[:NoOil][t])                                                  # oil allowed in these hours
        set_objective_coefficient(m, m[:G]["oil", t], oil_price * d.dispatch_scale)   # fuel cost of oil
    end
    optimize!(m)
    oil = sum(value(m[:G]["oil", t]) for t in T)
    add_row!(name, "foreseen 60-day cable outage, oil backup at $(Int(oil_price)) EUR/MWh: Iceland", m, d;
             neighbour = "Iceland", compare_name = "base_no_cable", compare_cost = cost_alone, oil_GWh = oil / 1e3)
end

# 8c) unforeseen outage: the system of the Iceland main case is FIXED (built without knowing about the outage);
#     the oil plant covers the gap at 100 or 250 EUR/MWh
for (name, oil_price) in (("outfix60_oil100_is", 100.0), ("outfix60_oil250_is", 250.0))
    m = solve_cable(d)
    for p in d.P                                                                 # fix the build of the main case
        fix(m[:CAP_G][p], max(value(m_iceland[:CAP_G][p]), 0.0); force = true)
    end
    for s in d.S
        fix(m[:CAP_D][s], max(value(m_iceland[:CAP_D][s]), 0.0); force = true)
        fix(m[:CAP_L][s], max(value(m_iceland[:CAP_L][s]), 0.0); force = true)
    end
    fix(m[:NTC], value(m_iceland[:NTC]); force = true)
    for t in W
        @constraint(m, m[:F_IS_FO][t] == 0)
        delete(m, m[:NoOil][t])
        set_objective_coefficient(m, m[:G]["oil", t], oil_price * d.dispatch_scale)
    end
    optimize!(m)
    oil = sum(value(m[:G]["oil", t]) for t in T)
    add_row!(name, "unforeseen 60-day cable outage, build fixed, oil at $(Int(oil_price)) EUR/MWh: Iceland", m, d;
             neighbour = "Iceland", compare_name = "base_no_cable", compare_cost = cost_alone, oil_GWh = oil / 1e3)
end

# ----------------------------------------------------------------------------- 9) oil plant may cover 1 % of demand
# Not strictly 100 % renewable: the existing oil plant (or green fuel in it) may produce up to 1 % of the yearly
# demand. The fuel is NOT priced in the cost (the report adds 100-250 EUR/MWh outside the model).
function allow_oil_share!(m, d, share)
    for t in d.T
        delete(m, m[:NoOil][t])                                                  # oil allowed in every hour ...
    end
    @constraint(m, OilLimit, sum(m[:G]["oil", t] for t in d.T) <= share * sum(d.demand))   # ... up to 1 %
    optimize!(m)
    return m
end
m1 = allow_oil_share!(solve_alone(d), d, 0.01)
m2 = allow_oil_share!(solve_cable(d), d, 0.01)
add_row!("oilcap1_nocable", "oil plant may cover 1 % of demand (fuel not priced): alone", m1, d;
         neighbour = "none", compare_name = "oilcap1_is", compare_cost = cost(m2),
         oil_GWh = sum(value(m1[:G]["oil", t]) for t in T) / 1e3)
add_row!("oilcap1_is", "oil plant may cover 1 % of demand (fuel not priced): Iceland", m2, d;
         neighbour = "Iceland", compare_name = "oilcap1_nocable", compare_cost = cost(m1),
         oil_GWh = sum(value(m2[:G]["oil", t]) for t in T) / 1e3)

# ----------------------------------------------------------------------------- 10) demand break-even
# Demand level at which the Iceland cable and going alone cost the same. Demand = 2030 demand x f / 1.186, with f
# the growth on today's demand (1.0 = today, 1.186 = 2030). A sweep from f = 1.0 to 1.35 (deck) shows that the
# cable gets cheaper between f = 1.05 and f = 1.10; the break-even is linear between these two runs.
gap = Float64[]                                     # cost of the cable minus cost of going alone
factors = [1.05, 1.10]
for f in factors
    d_f = merge(d, (demand = d.demand .* (f / 1.186),))
    m_alone_f, m_cable_f = solve_alone(d_f), solve_cable(d_f)
    add_row!("demand_$(f)_none", "demand = today x $f: alone", m_alone_f, d_f; neighbour = "none",
             compare_name = "demand_$(f)_Iceland", compare_cost = cost(m_cable_f), demand_factor = f)
    add_row!("demand_$(f)_Iceland", "demand = today x $f: Iceland", m_cable_f, d_f; neighbour = "Iceland",
             compare_name = "demand_$(f)_none", compare_cost = cost(m_alone_f), demand_factor = f)
    push!(gap, cost(m_cable_f) - cost(m_alone_f))
end
gap[1] > 0 > gap[2] || @warn "the break-even is not between f = 1.05 and f = 1.10" gap
f_break_even = factors[1] - gap[1] * (factors[2] - factors[1]) / (gap[2] - gap[1])
println("\ndemand break-even: today x ", round(f_break_even, digits = 4))
append!(rows, DataFrame(name = "demand_breakeven",
    description = "demand factor (on today) at which the Iceland cable and going alone cost the same",
    neighbour = "Iceland", demand_factor = f_break_even), cols = :union)
CSV.write(OUTFILE, rows)

# ----------------------------------------------------------------------------- 11) break-even cable price over demand
# Break-even cable price factor (as in break_even.jl) at several demand levels: the cable_scale at which the
# model-chosen cable costs as much as going alone. Same fixed-point iteration as break_even.jl:
# s_new = (cost alone - cost without the cable part) / (cable cost at scale 1), until |s_new - s| < 0.001.
# Rows: break_even_scale = the factor, cost_MEUR = cost of going alone at that demand, ntc_MW = cable at break-even.
function break_even_scale(input_file, cable_km, cap, f)
    d0 = load_inputs(input_file; cable_km = cable_km)
    d0 = merge(d0, (demand = d0.demand .* (f / 1.186),))
    c_alone = cost(solve_model(d0, 0.0))
    s = 1.2832
    for it in 1:8
        d_s = load_inputs(input_file; cable_km = cable_km, cable_scale = s)
        d_s = merge(d_s, (demand = d_s.demand .* (f / 1.186),))
        r = report("be", solve_model(d_s, 0.0; endo = true, cap = cap), d_s, 0.0; counterpart = "cable",
                   case_type = "variable", demand_case = "2030", cap = cap)
        c, c_cable = r.cost_MEUR[1], r.c_cable_MEUR[1]
        s_new = (c_alone - (c - c_cable)) / (c_cable / s)
        if abs(s_new - s) < 1e-3
            return s_new, r.ntc_MW[1], c_alone
        end
        s = s_new
    end
    error("break-even did not converge for $input_file, demand x $f")
end

#                       neighbour    input file                 km     cap     demand factors (on today)
for (neighbour, input_file, km, cap, fs) in (("Iceland", "input_2030_iceland.csv", 450.0, 1000.0,
                                              [1.0, 1.05, 1.10, 1.15, 1.186, 1.25, 1.35]),
                                             ("Scotland", "input_2030_scotland.csv", 400.0, 500.0,
                                              [1.0, 1.10, 1.186, 1.35]))
    for f in fs
        s_be, ntc_be, c_alone = break_even_scale(input_file, km, cap, f)
        println("break-even $neighbour, demand x $f: cable_scale ", round(s_be, digits = 4)); flush(stdout)
        append!(rows, DataFrame(name = "breakeven_$(neighbour)_$(f)",
            description = "break-even cable price factor, demand = today x $f: $neighbour",
            neighbour = neighbour, demand_factor = f, cost_MEUR = c_alone, ntc_MW = ntc_be,
            break_even_scale = s_be), cols = :union)
        CSV.write(OUTFILE, rows)
    end
end
println("\nwritten ", OUTFILE)

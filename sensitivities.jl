# Sensitivity runs for the report. 2030 demand, cable to Iceland (450 km), other settings as in run.jl.
# Each block changes one thing and solves going alone (no cable) and/or the Iceland cable with the size
# chosen by the model (at most 1000 MW).
#   julia --project=. sensitivities.jl      (about 50 min)
# Writes results/sensitivities.csv, one row per run. compare_name / compare_cost_MEUR = the run it is compared
# with in the report.
include(joinpath(@__DIR__, "src", "model.jl"))
include(joinpath(@__DIR__, "src", "report.jl"))

outfile = joinpath(@__DIR__, "results", "sensitivities.csv")
d = load_inputs("input_2030_iceland.csv"; cable_km = 450.0)     # main case, defaults = settings of run.jl
T = d.T
cost(m) = objective_value(m) / 1e6                              # M EUR per year

# adds one row to the table and saves the file after every run
rows = DataFrame()
function add_row!(name, description, m, d; neighbour, compare_name, compare_cost, demand_factor = 1.186,
                  oil_GWh = 0.0)
    r = report(name, m, d, 0.0; counterpart = neighbour, case_type = "sensitivity", demand_case = "2030",
               ntc_fixed = 0.0, cap = neighbour == "none" ? NaN : 1000.0)
    r.status[1] == "OPTIMAL" || error("$name: solver status ", r.status[1])
    append!(rows, DataFrame(name = name, description = description, neighbour = neighbour,
        demand_factor = demand_factor, cost_MEUR = r.cost_MEUR[1], ntc_MW = r.ntc_MW[1],
        new_wind_MW = r.new_wind_MW[1], new_pv_MW = r.new_pv_MW[1], new_bat_MW = r.new_bat_MW[1],
        new_bat_MWh = r.new_bat_MWh[1], new_phs_MW = r.new_phs_MW[1], import_GWh = r.import_GWh[1],
        curtail_share = r.curtail_share[1], oil_GWh = oil_GWh,
        compare_name = compare_name, compare_cost_MEUR = compare_cost), cols = :union)
    CSV.write(outfile, rows)
end

# main cases, same as base_no_cable and is_variable_cap1000 in results/summary_2030.csv
m_alone = solve_model(d, 0.0)
m_iceland = solve_model(d, 0.0; endo = true, cap = 1000.0)
cost_alone = cost(m_alone)
add_row!("base_no_cable", "main case: no cable", m_alone, d;
         neighbour = "none", compare_name = "is_variable_cap1000", compare_cost = cost(m_iceland))
add_row!("is_variable_cap1000", "main case: Iceland cable, size chosen by the model", m_iceland, d;
         neighbour = "Iceland", compare_name = "base_no_cable", compare_cost = cost_alone)

# new wind with the Copernicus C3S profile (CF 0.64) instead of the power curve (CF 0.41)
d_c3s = load_inputs("input_2030_iceland.csv"; cable_km = 450.0, wind_profile = "c3s")
m1 = solve_model(d_c3s, 0.0)
m2 = solve_model(d_c3s, 0.0; endo = true, cap = 1000.0)
add_row!("c3s_nocable", "new wind with the Copernicus C3S profile (CF 0.64): alone", m1, d_c3s;
         neighbour = "none", compare_name = "c3s_is", compare_cost = cost(m2))
add_row!("c3s_is", "new wind with the Copernicus C3S profile (CF 0.64): Iceland", m2, d_c3s;
         neighbour = "Iceland", compare_name = "c3s_nocable", compare_cost = cost(m1))

# new solar at 602 full-load hours (Faroese pilot plants 584-620 h, Tróndheim et al. 2021) instead of 731 h
pv_factor = 602.0 / (sum(d.availability["pv"]) / length(T) * 8760)
d_pv = merge(d, (availability = Dict("wind" => d.availability["wind"], "pv" => d.availability["pv"] .* pv_factor),))
m1 = solve_model(d_pv, 0.0)
m2 = solve_model(d_pv, 0.0; endo = true, cap = 1000.0)
add_row!("pv602_nocable", "solar at the Faroese pilot yield (602 h): alone", m1, d_pv;
         neighbour = "none", compare_name = "pv602_is", compare_cost = cost(m2))
add_row!("pv602_is", "solar at the Faroese pilot yield (602 h): Iceland", m2, d_pv;
         neighbour = "Iceland", compare_name = "pv602_nocable", compare_cost = cost(m1))

# pumped hydro site limit 100 MW instead of 40 MW (going alone only)
d_phs = merge(d, (phs_cap_max = 100.0,))
m1 = solve_model(d_phs, 0.0)
add_row!("phs100_nocable", "pumped hydro site limit 100 MW instead of 40: alone", m1, d_phs;
         neighbour = "none", compare_name = "is_variable_cap1000", compare_cost = cost(m_iceland))

# Icelandic (Elma) price x 2 in every hour, Landsnet fees unchanged
d_price = merge(d, (pi_import = d.pi_import .* 2.0,))
m2 = solve_model(d_price, 0.0; endo = true, cap = 1000.0)
add_row!("price_x2.0_is", "Icelandic (Elma) price doubled: Iceland", m2, d_price;
         neighbour = "Iceland", compare_name = "base_no_cable", compare_cost = cost_alone)

# 60-day cable outage that the model knows about (average subsea cable repair, ENTSO-E and Europacable 2019).
# We put it in the hardest 60 days: most demand left after existing wind, biogas and hydro inflow.
hours_out = 60 * 24
residual = d.demand .- d.availability_existing["wind"] .* d.g_max["wind"] .- d.bio .- d.inflow
window_sum = [sum(residual[i:i+hours_out-1]) for i in 1:length(T)-hours_out+1]
first_hour = argmax(window_sum)
W = first_hour:first_hour+hours_out-1              # hours 4846 to 6285 (20 April to 19 June)
println("\noutage window: hours ", first(W), " to ", last(W)); flush(stdout)

# outage, no oil
m2 = solve_model(d, 0.0; endo = true, cap = 1000.0)
for t in W
    @constraint(m2, m2[:F_IS_FO][t] == 0)          # no import during the outage
end
optimize!(m2)
add_row!("outage60_nooil_is", "foreseen 60-day cable outage, no oil: Iceland", m2, d;
         neighbour = "Iceland", compare_name = "base_no_cable", compare_cost = cost_alone)

# outage, the existing oil plant may run during the outage, fuel at 100 or 250 EUR/MWh
for (name, oil_price) in (("outage60_oil100_is", 100.0), ("outage60_oilbackup_is", 250.0))
    m = solve_model(d, 0.0; endo = true, cap = 1000.0)
    for t in W
        @constraint(m, m[:F_IS_FO][t] == 0)                                     # no import
        delete(m, m[:NoOil][t])                                                  # oil allowed
        set_objective_coefficient(m, m[:G]["oil", t], oil_price * d.dispatch_scale)   # fuel cost
    end
    optimize!(m)
    oil = sum(value(m[:G]["oil", t]) for t in T)
    add_row!(name, "foreseen 60-day cable outage, oil backup at $(Int(oil_price)) EUR/MWh: Iceland", m, d;
             neighbour = "Iceland", compare_name = "base_no_cable", compare_cost = cost_alone, oil_GWh = oil / 1e3)
end

# the oil plant may produce up to 1 % of the yearly demand in any hour (fuel not in the cost)
m1 = solve_model(d, 0.0)
m2 = solve_model(d, 0.0; endo = true, cap = 1000.0)
for m in (m1, m2)
    for t in T
        delete(m, m[:NoOil][t])
    end
    @constraint(m, OilLimit, sum(m[:G]["oil", t] for t in T) <= 0.01 * sum(d.demand))
    optimize!(m)
end
add_row!("oilcap1_nocable", "oil plant may cover 1 % of demand (fuel not priced): alone", m1, d;
         neighbour = "none", compare_name = "oilcap1_is", compare_cost = cost(m2),
         oil_GWh = sum(value(m1[:G]["oil", t]) for t in T) / 1e3)
add_row!("oilcap1_is", "oil plant may cover 1 % of demand (fuel not priced): Iceland", m2, d;
         neighbour = "Iceland", compare_name = "oilcap1_nocable", compare_cost = cost(m1),
         oil_GWh = sum(value(m2[:G]["oil", t]) for t in T) / 1e3)

# demand break-even: demand = today x f (2030 = today x 1.186). The cable gets cheaper than going alone
# between f = 1.05 and 1.10, so we interpolate linearly between these two runs.
gap = Float64[]                                     # cost with cable - cost alone
factors = [1.05, 1.10]
for f in factors
    d_f = merge(d, (demand = d.demand .* (f / 1.186),))
    m_alone_f = solve_model(d_f, 0.0)
    m_cable_f = solve_model(d_f, 0.0; endo = true, cap = 1000.0)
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
CSV.write(outfile, rows)

# break-even cable price factor (same method as break_even.jl) for several demand levels today x f
# neighbour, input file, cable km, max cable size, demand factors
for (neighbour, input_file, km, cap, fs) in (("Iceland", "input_2030_iceland.csv", 450.0, 1000.0,
                                              [1.0, 1.05, 1.10, 1.15, 1.186, 1.25, 1.35]),
                                             ("Scotland", "input_2030_scotland.csv", 400.0, 500.0,
                                              [1.0, 1.10, 1.186, 1.35]))
    for f in fs
        d0 = load_inputs(input_file; cable_km = km)
        d0 = merge(d0, (demand = d0.demand .* (f / 1.186),))
        c_alone = cost(solve_model(d0, 0.0))
        s = 1.2832
        s_be, ntc_be = NaN, NaN
        for it in 1:8
            d_s = load_inputs(input_file; cable_km = km, cable_scale = s)
            d_s = merge(d_s, (demand = d_s.demand .* (f / 1.186),))
            r = report("be", solve_model(d_s, 0.0; endo = true, cap = cap), d_s, 0.0; counterpart = "cable",
                       case_type = "variable", demand_case = "2030", cap = cap)
            c, c_cable = r.cost_MEUR[1], r.c_cable_MEUR[1]
            s_new = (c_alone - (c - c_cable)) / (c_cable / s)
            if abs(s_new - s) < 1e-3
                s_be, ntc_be = s_new, r.ntc_MW[1]
                break
            end
            s = s_new
        end
        isnan(s_be) && error("break-even did not converge for $input_file, demand x $f")
        println("break-even $neighbour, demand x $f: cable_scale ", round(s_be, digits = 4)); flush(stdout)
        append!(rows, DataFrame(name = "breakeven_$(neighbour)_$(f)",
            description = "break-even cable price factor, demand = today x $f: $neighbour",
            neighbour = neighbour, demand_factor = f, cost_MEUR = c_alone, ntc_MW = ntc_be,
            break_even_scale = s_be), cols = :union)
        CSV.write(outfile, rows)
    end
end
println("\nwritten ", outfile)

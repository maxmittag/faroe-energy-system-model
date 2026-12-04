# =============================================================================
#  Runs all main scenarios of the Faroe model and writes the result tables to results/.
#
#    julia --project=. run.jl          (about 60-70 min, 88 model runs)
#
#  For each demand case ("2030" and "today") and each neighbour (Iceland, Scotland):
#    1. no cable (once per demand case)
#    2. fixed cable sizes 5, 10, ..., 100 MW
#    3. cable size chosen by the model (NTC is a variable, 0 <= NTC <= cap)
#  Output: results/summary_<is|gb>_<2030|today>.csv (one row per case) and
#          results/summary_2030.csv, results/summary_today.csv (both neighbours together).
#  The model itself is in src/model.jl, the result table in src/report.jl.
# =============================================================================
include(joinpath(@__DIR__, "src", "model.jl"))
include(joinpath(@__DIR__, "src", "report.jl"))

# ----------------------------------------------------------------------------- settings
# Cable losses (cable + two converter stations), share of the imported energy.
# North Sea Link 3.5-4 % (futurewatt.co.uk, author's estimate); our cable is shorter, so 3.5 % is on the safe side.
const CABLE_LOSS = 0.035
# Price-level factor on the Härtel et al. (2017) cable cost. Group decision 29.11.2026: no extra project mark-up
# (the earlier factor 1.6 is dropped), only inflation: CPI increase 2016-2026 of 28.32 %, so 1.2832.
# The 2017 parameters are in 2016 prices and already include a 25 % mark-up on contracted cost (Eq. 7 there).
const CABLE_SCALE = 1.2832
# Wind profile of NEW wind capacity (column of the input file):
#   "power_curve" = ERA5 100 m wind speed x Vestas V117 power curve x (1 - 12 % losses), CF 0.41 (ava_wind_pc).
#                   Group decision 20.11.2026: from 0.64 to about 0.42 (real parks: Gellingaklettur ~0.45, Húsahagi ~0.40).
#   "c3s"         = Copernicus C3S capacity factor, CF 0.64 (ava_wind; used in sensitivities.jl)
const WIND_PROFILE = "power_curve"
# Wind profile of the EXISTING 61.55 MW: "sev" = SEV output / installed capacity, CF 0.27 (Antonia's PR, group
# setting since 23.11.2026); "power_curve" = same profile as new wind (used in sensitivities.jl)
const EXISTING_WIND_PROFILE = "sev"
# Output folder
const RESULTS = joinpath(@__DIR__, "results")

# ----------------------------------------------------------------------------- one case
# Solves one case and returns its row of the result table.
#   endo = false: cable size fixed at ntc MW (ntc = 0: no cable)
#   endo = true:  cable size chosen by the model, 0 <= NTC <= cap
function run_case(d, case_name; neighbour, case_type, demand, ntc = 0.0, endo = false, cap = NaN)
    t0 = time()
    if endo
        m = solve_model(d, 0.0; endo = true, cap = cap)
    else
        m = solve_model(d, ntc)
    end
    solve_s = round(time() - t0, digits = 1)
    return report(case_name, m, d, solve_s; counterpart = neighbour, case_type = case_type, demand_case = demand,
                  ntc_fixed = ntc, cap = cap)
end

# ----------------------------------------------------------------------------- all cases
mkpath(RESULTS)
for demand in ("2030", "today")
    rows_both = DataFrame()                                   # both neighbours: summary_<demand>.csv

    #                         tag   neighbour   cable km  size limit for the model-chosen size
    for (tag, neighbour, cable_km, cap) in (("is", "Iceland", 450.0, 1000.0),
                                            ("gb", "Scotland", 400.0, 500.0))
        input_file = "input_$(demand)_$(lowercase(neighbour)).csv"     # e.g. input_2030_iceland.csv
        d = load_inputs(input_file; cable_km = cable_km, cable_scale = CABLE_SCALE, cable_loss = CABLE_LOSS,
                        wind_profile = WIND_PROFILE, existing_wind_profile = EXISTING_WIND_PROFILE,
                        is_iceland = (neighbour == "Iceland"))
        println("\n== $(tag)_$(demand): $neighbour, $demand demand ($input_file), cable $cable_km km, fix_x ",
                round(d.fix_x / 1e6, digits = 2), " MEUR/yr + var_x ", round(d.var_x), " EUR/MW/yr, demand ",
                round(sum(d.demand) / 1e3, digits = 1), " GWh, peak ", round(maximum(d.demand), digits = 1), " MW")
        flush(stdout)
        rows = DataFrame()                                    # this neighbour: summary_<tag>_<demand>.csv

        # 1. no cable: the neighbour does not matter, so it runs once per demand case (with the Iceland file)
        if neighbour == "Iceland"
            append!(rows, run_case(d, "base_no_cable"; neighbour = "none", case_type = "base", demand = demand),
                    cols = :union)
        end

        # 2. fixed cable sizes 5, 10, ..., 100 MW
        for ntc in 5.0:5.0:100.0
            append!(rows, run_case(d, "$(tag)_fixed_$(Int(ntc))"; neighbour = neighbour, case_type = "fixed",
                                   demand = demand, ntc = ntc), cols = :union)
        end

        # 3. cable size chosen by the model, limit `cap`
        r = run_case(d, "$(tag)_variable_cap$(Int(cap))"; neighbour = neighbour, case_type = "variable",
                     demand = demand, endo = true, cap = cap)
        append!(rows, r, cols = :union)
        # Scotland: if the limit of 500 MW binds, run again with 1000 MW to show that the size moves with the limit
        if neighbour == "Scotland" && r.status[1] == "OPTIMAL" && r.ntc_hit_cap[1]
            append!(rows, run_case(d, "$(tag)_variable_cap1000"; neighbour = neighbour, case_type = "variable",
                                   demand = demand, endo = true, cap = 1000.0), cols = :union)
        end

        # check: the no-cable case with the Scotland file must cost the same as base_no_cable
        if neighbour == "Scotland"
            append!(rows, run_case(d, "check_base_gb_input"; neighbour = "none", case_type = "check",
                                   demand = demand), cols = :union)
        end

        CSV.write(joinpath(RESULTS, "summary_$(tag)_$(demand).csv"), rows)
        append!(rows_both, rows, cols = :union)
    end

    CSV.write(joinpath(RESULTS, "summary_$(demand).csv"), rows_both)
end
println("\nresults written to ", RESULTS)

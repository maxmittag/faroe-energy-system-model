# Main scenarios: no cable, fixed cable sizes and the cable size chosen by the model,
# for 2030 demand and today's demand, with a cable to Iceland or to Scotland.
#   julia --project=. run.jl      (about 35 min, 46 model runs)
# Writes results/summary_<is|gb>_<2030|today>.csv and results/summary_2030.csv, results/summary_today.csv.
include(joinpath(@__DIR__, "src", "model.jl"))
include(joinpath(@__DIR__, "src", "report.jl"))

# settings
const CABLE_LOSS = 0.035              # cable + converter losses, North Sea Link 3.5-4 % (futurewatt.co.uk)
const CABLE_SCALE = 1.2832            # price factor on the Härtel et al. (2017) cost: CPI increase 2016-2026
const WIND_PROFILE = "power_curve"    # new wind: ERA5 wind speed x Vestas V117 power curve x (1 - 12 %), CF 0.41
const EXISTING_WIND_PROFILE = "sev"   # existing 61.55 MW: SEV output / installed capacity, CF 0.27
const RESULTS = joinpath(@__DIR__, "results")

# solves one case and returns its result row
# endo = false: cable size fixed at ntc MW (0 = no cable); endo = true: size chosen by the model, at most cap MW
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

mkpath(RESULTS)
for demand in ("2030", "today")
    rows_both = DataFrame()          # both neighbours, summary_<demand>.csv

    # tag, neighbour, cable length in km, max cable size for the model-chosen case
    for (tag, neighbour, cable_km, cap) in (("is", "Iceland", 450.0, 1000.0),
                                            ("gb", "Scotland", 400.0, 500.0))
        input_file = "input_$(demand)_$(lowercase(neighbour)).csv"
        d = load_inputs(input_file; cable_km = cable_km, cable_scale = CABLE_SCALE, cable_loss = CABLE_LOSS,
                        wind_profile = WIND_PROFILE, existing_wind_profile = EXISTING_WIND_PROFILE,
                        is_iceland = (neighbour == "Iceland"))
        println("\n$neighbour, $demand demand ($input_file), cable $cable_km km")
        rows = DataFrame()           # this neighbour, summary_<tag>_<demand>.csv

        # no cable (does not depend on the neighbour, so only with the Iceland file)
        if neighbour == "Iceland"
            append!(rows, run_case(d, "base_no_cable"; neighbour = "none", case_type = "base", demand = demand),
                    cols = :union)
        end

        # fixed cable sizes 5, 10, ..., 100 MW (only for 2030 demand)
        if demand == "2030"
            for ntc in 5.0:5.0:100.0
                append!(rows, run_case(d, "$(tag)_fixed_$(Int(ntc))"; neighbour = neighbour, case_type = "fixed",
                                       demand = demand, ntc = ntc), cols = :union)
            end
        end

        # cable size chosen by the model
        append!(rows, run_case(d, "$(tag)_variable_cap$(Int(cap))"; neighbour = neighbour, case_type = "variable",
                               demand = demand, endo = true, cap = cap), cols = :union)

        CSV.write(joinpath(RESULTS, "summary_$(tag)_$(demand).csv"), rows)
        append!(rows_both, rows, cols = :union)
    end

    CSV.write(joinpath(RESULTS, "summary_$(demand).csv"), rows_both)
end
println("\nresults written to ", RESULTS)

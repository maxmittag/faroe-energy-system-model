# Main scenarios: going alone (Self-Sufficient case, no cable), fixed cable sizes and the cable size chosen
# by the model, for 2030 demand and today's demand, with a cable to Iceland or to Scotland.
#   julia --project=. run.jl      (about 35 min, 46 model runs)
# Writes results/summary_2030.csv, results/summary_today.csv and, for the three 2030 main cases,
# the hourly results results/hourly_2030.csv.
include(joinpath(@__DIR__, "src", "model.jl"))
include(joinpath(@__DIR__, "src", "report.jl"))

const RESULTS = joinpath(@__DIR__, "results")
mkpath(RESULTS)
hourly_rows = DataFrame()

for demand in ("2030", "today")
    rows = DataFrame()

    # tag, neighbour, cable length in km, max cable size for the model-chosen case
    for (tag, neighbour, cable_km, cap) in (("is", "Iceland", 450.0, 1000.0),
                                            ("gb", "Scotland", 400.0, 500.0))
        input_file = "input_$(demand)_$(lowercase(neighbour)).csv"
        d = load_inputs(input_file; cable_km = cable_km)      # other settings: defaults of load_inputs
        println("\n$neighbour, $demand demand ($input_file), cable $cable_km km")

        # no cable (does not depend on the neighbour, so only with the Iceland file)
        if neighbour == "Iceland"
            m = solve_model(d, 0.0)
            append!(rows, report("base_no_cable", m, d, 0.0; counterpart = "none", case_type = "base"))
            demand == "2030" && append!(hourly_rows, hourly("base_no_cable", m, d))
        end

        # fixed cable sizes 5, 10, ..., 100 MW (only for 2030 demand)
        if demand == "2030"
            for ntc in 5.0:5.0:100.0
                m = solve_model(d, ntc)
                append!(rows, report("$(tag)_fixed_$(Int(ntc))", m, d, ntc; counterpart = neighbour,
                                     case_type = "fixed"))
            end
        end

        # cable size chosen by the model
        case = "$(tag)_variable_cap$(Int(cap))"
        m = solve_model(d, 0.0; endo = true, cap = cap)
        append!(rows, report(case, m, d, 0.0; counterpart = neighbour, case_type = "variable"))
        demand == "2030" && append!(hourly_rows, hourly(case, m, d))
    end

    CSV.write(joinpath(RESULTS, "summary_$(demand).csv"), rows)
end
CSV.write(joinpath(RESULTS, "hourly_2030.csv"), hourly_rows)
println("\nresults written to ", RESULTS)

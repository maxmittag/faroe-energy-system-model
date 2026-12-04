# Break-even cable price: the cable_scale at which the cable (size chosen by the model) costs as much as
# going alone. 2030 demand, Iceland and Scotland.
#   julia --project=. break_even.jl      (about 5 min)
# Going alone does not depend on the cable price. With scale s the cable system costs C(s) = rest + s * k
# (k = cable cost at scale 1), so we repeat s_new = (C_alone - rest) / k until s changes by less than 0.001.
# Writes results/break_even/break_even_cable_scale.csv (every iteration, last row per neighbour = break-even).
include(joinpath(@__DIR__, "src", "model.jl"))
include(joinpath(@__DIR__, "src", "report.jl"))

const CABLE_SCALE = 1.2832            # start value, same as run.jl (CPI increase 2016-2026)
const OUTDIR = joinpath(@__DIR__, "results", "break_even")
mkpath(OUTDIR)

rows = DataFrame()
# set name, neighbour, input file, cable km, max cable size (as in run.jl)
for (set, neighbour, input_file, cable_km, cap) in (("is_2030", "Iceland", "input_2030_iceland.csv", 450.0, 1000.0),
                                                    ("gb_2030", "Scotland", "input_2030_scotland.csv", 400.0, 500.0))
    is_iceland = (neighbour == "Iceland")

    # no cable
    d0 = load_inputs(input_file; cable_km = cable_km, cable_scale = CABLE_SCALE, is_iceland = is_iceland)
    base = report("base_no_cable", solve_model(d0, 0.0), d0, 0.0; counterpart = "none", case_type = "base",
                  demand_case = "2030")
    c_base = base.cost_MEUR[1]
    println("\n$set: no cable $(round(c_base, digits = 3)) MEUR/yr"); flush(stdout)

    s = CABLE_SCALE
    for it in 1:8
        # cable at price factor s, size chosen by the model
        d = load_inputs(input_file; cable_km = cable_km, cable_scale = s, is_iceland = is_iceland)
        r = report("$(set)_variable_scale_$(round(s, digits = 4))", solve_model(d, 0.0; endo = true, cap = cap), d,
                   0.0; counterpart = neighbour, case_type = "variable", demand_case = "2030", cap = cap)
        c, c_cab = r.cost_MEUR[1], r.c_cable_MEUR[1]
        k = c_cab / s                    # cable cost at scale 1
        s_new = (c_base - (c - c_cab)) / k
        println("  it $it: scale $(round(s, digits = 4)) -> cable $(round(c, digits = 3)) MEUR/yr ",
                "($(round(r.ntc_MW[1], digits = 1)) MW), gap $(round(c - c_base, digits = 3)), next scale ",
                round(s_new, digits = 4)); flush(stdout)
        converged = abs(s_new - s) < 1e-3
        append!(rows, DataFrame(set = set, counterpart = neighbour, iteration = it, cable_scale = s,
            cost_cable_MEUR = c, cost_no_cable_MEUR = c_base, gap_MEUR = c - c_base, ntc_MW = r.ntc_MW[1],
            c_cable_MEUR = c_cab, rest_MEUR = c - c_cab, next_scale = s_new,
            break_even_scale = converged ? s_new : NaN), cols = :union)
        converged && break
        s = s_new
    end
end
CSV.write(joinpath(OUTDIR, "break_even_cable_scale.csv"), rows)
println("\nwritten ", joinpath(OUTDIR, "break_even_cable_scale.csv"))

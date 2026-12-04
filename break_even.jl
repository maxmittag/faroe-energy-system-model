# =============================================================================
#  Break-even cable price factor: the cable_scale at which the cheapest cable case (size chosen by the model)
#  costs exactly as much as the no-cable system. 2030 demand, Iceland and Scotland.
#
#    julia --project=. break_even.jl          (about 5 min)
#
#  Method: the no-cable cost does not depend on cable_scale. For a given scale s the cheapest cable system costs
#  C(s) = rest(s) + s * k(s)  (k = cable cost at scale 1). Fixed-point iteration s_new = (C_base - rest) / k,
#  each step a full re-optimisation (size chosen, limit as in run.jl), until |s_new - s| < 0.001.
#  C(s) is the minimum over designs of lines in s, i.e. concave, so the iteration converges in 2-4 solves.
#  Output: results/break_even/break_even_cable_scale.csv (every iteration, last row per neighbour = break-even).
# =============================================================================
include(joinpath(@__DIR__, "src", "model.jl"))
include(joinpath(@__DIR__, "src", "report.jl"))

# settings as in run.jl (cable losses 3.5 %, power-curve wind for new wind, SEV profile for existing wind)
const CABLE_SCALE = 1.2832            # starting value: CPI increase 2016-2026 (group decision 29.11.2026)
const OUTDIR = joinpath(@__DIR__, "results", "break_even")
mkpath(OUTDIR)

rows = DataFrame()
#                          set        neighbour   input file                 cable km  size limit (as run.jl)
for (set, neighbour, input_file, cable_km, cap) in (("is_2030", "Iceland", "input_2030_iceland.csv", 450.0, 1000.0),
                                                    ("gb_2030", "Scotland", "input_2030_scotland.csv", 400.0, 500.0))
    is_iceland = (neighbour == "Iceland")

    # no cable: cost C_base (does not depend on the cable price)
    d0 = load_inputs(input_file; cable_km = cable_km, cable_scale = CABLE_SCALE, is_iceland = is_iceland)
    base = report("base_no_cable", solve_model(d0, 0.0), d0, 0.0; counterpart = "none", case_type = "base",
                  demand_case = "2030")
    c_base = base.cost_MEUR[1]
    println("\n== $set: no cable $(round(c_base, digits = 3)) MEUR/yr"); flush(stdout)

    s = CABLE_SCALE
    for it in 1:8
        # cable case at price factor s, size chosen by the model
        d = load_inputs(input_file; cable_km = cable_km, cable_scale = s, is_iceland = is_iceland)
        r = report("$(set)_variable_scale_$(round(s, digits = 4))", solve_model(d, 0.0; endo = true, cap = cap), d,
                   0.0; counterpart = neighbour, case_type = "variable", demand_case = "2030", cap = cap)
        c, c_cab = r.cost_MEUR[1], r.c_cable_MEUR[1]
        k = c_cab / s                    # cable cost at scale 1 for this design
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

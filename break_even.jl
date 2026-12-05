# Break-even cable price: the price factor on the cable cost at which the cable (size chosen by the model)
# costs as much as going alone. 2030 demand, Iceland and Scotland. The method is break_even() in src/report.jl.
#   julia --project=. break_even.jl      (about 5 min)
# Writes results/break_even/break_even_cable_scale.csv (one row per neighbour).
include(joinpath(@__DIR__, "src", "model.jl"))
include(joinpath(@__DIR__, "src", "report.jl"))

rows = DataFrame()
# set name, neighbour, input file, cable km, max cable size (as in run.jl)
for (set, neighbour, input_file, cable_km, cap) in (("is_2030", "Iceland", "input_2030_iceland.csv", 450.0, 1000.0),
                                                    ("gb_2030", "Scotland", "input_2030_scotland.csv", 400.0, 500.0))
    println("\n$set")
    be = break_even(input_file, cable_km, cap)
    append!(rows, DataFrame(set = set, counterpart = neighbour, cost_no_cable_MEUR = be.cost_alone_MEUR,
                            ntc_MW = be.ntc_MW, break_even_scale = be.scale))
end
outfile = joinpath(@__DIR__, "results", "break_even", "break_even_cable_scale.csv")
mkpath(dirname(outfile))
CSV.write(outfile, rows)
println("\nwritten ", outfile)

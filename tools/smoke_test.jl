# =============================================================================
#  Quick smoke test of the simplified code (about 4-5 min): the Iceland 2030 no-cable case and the
#  model-chosen Iceland cable, called exactly as in run.jl, plus the C3S wind sensitivity (as in sensitivities.jl).
#  Expected (commit 3f2ee1e and deck): 52.095 / 44.531 M EUR/yr, 49.21 MW; C3S 33.66 alone / 43.13 Iceland.
#
#    julia --project=. tools/smoke_test.jl
# =============================================================================
const ROOT = dirname(@__DIR__)
include(joinpath(ROOT, "src", "model.jl"))
include(joinpath(ROOT, "src", "report.jl"))

expected = Dict("base_no_cable" => (52.09509186234487, 0.0), "is_variable_cap1000" => (44.530820929057704, 49.213441483680846),
                "c3s_nocable" => (33.66, 0.0), "c3s_is" => (43.13, 43.71))
rows = DataFrame()

# as run.jl
d = load_inputs("input_2030_iceland.csv"; cable_km = 450.0, cable_scale = 1.2832, cable_loss = 0.035,
                wind_profile = "power_curve", existing_wind_profile = "sev", is_iceland = true)
append!(rows, report("base_no_cable", solve_model(d, 0.0), d, 0.0; counterpart = "none", case_type = "base",
                     demand_case = "2030", ntc_fixed = 0.0), cols = :union)
append!(rows, report("is_variable_cap1000", solve_model(d, 0.0; endo = true, cap = 1000.0), d, 0.0;
                     counterpart = "Iceland", case_type = "variable", demand_case = "2030", cap = 1000.0), cols = :union)

# as sensitivities.jl, block 1
d_c3s = load_inputs("input_2030_iceland.csv"; cable_km = 450.0, wind_profile = "c3s")
append!(rows, report("c3s_nocable", solve_model(d_c3s, 0.0), d_c3s, 0.0; counterpart = "none", case_type = "sensitivity",
                     demand_case = "2030", ntc_fixed = 0.0), cols = :union)
append!(rows, report("c3s_is", solve_model(d_c3s, 0.0; endo = true, cap = 1000.0), d_c3s, 0.0; counterpart = "Iceland",
                     case_type = "sensitivity", demand_case = "2030", cap = 1000.0), cols = :union)

println("\ncase                  cost new    cost expected   ntc new   ntc expected")
ok = true
for r in eachrow(rows)
    c0, n0 = expected[r.case]
    tol = startswith(r.case, "c3s") ? 0.006 : 0.001          # the deck values for C3S are rounded to 0.01
    good = abs(r.cost_MEUR - c0) < tol && abs(r.ntc_MW - n0) < (startswith(r.case, "c3s") ? 0.006 : 0.01)
    global ok &= good
    println(rpad(r.case, 22), lpad(round(r.cost_MEUR, digits = 4), 10), lpad(round(c0, digits = 4), 14),
            lpad(round(r.ntc_MW, digits = 3), 10), lpad(round(n0, digits = 3), 14), good ? "   ok" : "   DIFFERENT")
end
println(ok ? "\nSMOKE TEST PASS" : "\nSMOKE TEST FAIL")

# Results of a solved model: one result row per case, the hourly results and the break-even cable price.

# Result row for one solved case: capacities, energy, cost split and checks.
# ntc: fixed cable size of the run in MW (not used when the model chooses the size).
function report(case, m, d, ntc; counterpart, case_type)
    T, DISP, NONDISP, S, INV = d.T, d.DISP, d.NONDISP, d.S, d.INV
    termination_status(m) == MOI.OPTIMAL || error(case, ": solver status ", termination_status(m))
    CAP_G, CAP_L, G, D_stor, CU, feed_in = m[:CAP_G], m[:CAP_L], m[:G], m[:D_stor], m[:CU], m[:feed_in]
    endo = haskey(m, :NTC)
    if endo
        ntc = value(m[:NTC])
    end
    imp = [value(m[:F_IS_FO][t]) for t in T]
    avail = sum(value(feed_in[n, t]) for n in NONDISP, t in T)
    cu = sum(value(CU[t]) for t in T)
    # energy balance error per hour (should be about 0)
    bal = [sum(value(G[g, t]) for g in DISP) + sum(value(feed_in[n, t]) for n in NONDISP) + d.bio[t] -
           sum(value(D_stor[s, t]) for s in S) - value(CU[t]) + (1 - d.cable_loss) * imp[t] - d.demand[t] for t in T]
    # cost split in EUR per year, adds up to the objective
    c_inv_gen = sum(d.ic_generation_cap[p] * value(CAP_G[p]) for p in INV)
    c_inv_sto = sum(d.ic_storage_cap[s] * value(CAP_L[s]) for s in S)
    c_var = sum(d.vc[g] * value(G[g, t]) for g in DISP, t in T)
    c_trade = sum((d.pi_import[t] + d.landsnet_fee_mwh) * imp[t] for t in T)    # import price + Landsnet fee
    c_cable_fix = (endo || ntc > 0) ? d.fix_x : 0.0                             # same rule as build in model.jl
    c_cable = c_cable_fix + d.var_x * ntc
    obj = objective_value(m)
    println(rpad(case, 22), round(obj / 1e6, digits = 2), " MEUR/yr | cable ", round(ntc, digits = 1),
            " MW | new wind ", round(value(CAP_G["wind"]), digits = 1), " MW, pv ", round(value(CAP_G["pv"]), digits = 1),
            " MW | import ", round(sum(imp) / 1e3, digits = 1), " GWh"); flush(stdout)
    return DataFrame(case = case, counterpart = counterpart, case_type = case_type,
        cost_MEUR = obj / 1e6, ntc_MW = ntc,
        new_wind_MW = value(CAP_G["wind"]), new_pv_MW = value(CAP_G["pv"]),
        new_bat_MW = value(CAP_G["battery"]), new_bat_MWh = value(CAP_L["battery"]), new_phs_MW = value(CAP_G["phs"]),
        import_GWh = sum(imp) / 1e3, import_share_demand = sum(imp) / sum(d.demand),
        import_price_mean = sum(imp) > 0 ? sum(d.pi_import .* imp) / sum(imp) : NaN,   # without the fee
        cable_util = ntc > 0 ? sum(imp) / (ntc * length(T)) : 0.0,
        curtail_share = avail > 0 ? cu / avail : 0.0,
        demand_GWh = sum(d.demand) / 1e3, peak_demand_MW = maximum(d.demand),
        fix_x_EUR = d.fix_x, var_x_EUR_per_MW = d.var_x, cable_loss = d.cable_loss,
        c_inv_gen_MEUR = c_inv_gen / 1e6, c_inv_storage_MEUR = c_inv_sto / 1e6, c_var_MEUR = c_var / 1e6,
        c_trade_MEUR = c_trade / 1e6, c_cable_MEUR = c_cable / 1e6, c_cable_fix_MEUR = c_cable_fix / 1e6,
        check_cost_sum_err_EUR = c_inv_gen + c_inv_sto + c_var + c_trade + c_cable - obj,
        check_balance_err_max_MW = maximum(abs.(bal)),
        check_oil_max_MW = maximum(value(G["oil", t]) for t in T),
        check_import_max_MW = maximum(imp))
end

# Hourly results of one solved case, in MW. price = dual of the energy balance in EUR/MWh,
# i.e. what one more MWh of demand in that hour would cost the system.
function hourly(case, m, d)
    T, G, D_stor, L_stor = d.T, m[:G], m[:D_stor], m[:L_stor]
    return DataFrame(case = case, hour = T, demand = d.demand, bio = d.bio,
        wind = [value(m[:feed_in]["wind", t]) for t in T],      # existing + new, before curtailment
        pv = [value(m[:feed_in]["pv", t]) for t in T],
        curt = [value(m[:CU][t]) for t in T],
        hydro = [value(G["hydro", t]) for t in T],
        bat_out = [value(G["battery", t]) for t in T], bat_in = [value(D_stor["battery", t]) for t in T],
        bat_level = [value(L_stor["battery", t]) for t in T],
        phs_out = [value(G["phs", t]) for t in T], phs_in = [value(D_stor["phs", t]) for t in T],
        phs_level = [value(L_stor["phs", t]) for t in T],
        hydro_level = [value(m[:L_hyd][t]) for t in T],           # MWh
        imp = [value(m[:F_IS_FO][t]) for t in T],                # import before losses
        price = [dual(m[:ElectricityBalance][t]) for t in T])
end

# Break-even cable price factor: the cable_scale at which the cable (size chosen by the model, at most cap MW)
# costs as much as going alone. Going alone does not depend on the cable price. With scale s the cable system
# costs C(s) = rest + s * k (k = cable cost at scale 1), so we repeat s_new = (C_alone - rest) / k until s
# changes by less than 0.001. demand_factor scales the demand of the input file.
function break_even(input_file, cable_km, cap; demand_factor = 1.0)
    d = load_inputs(input_file; cable_km = cable_km)
    d = merge(d, (demand = d.demand .* demand_factor,))
    c_alone = objective_value(solve_model(d, 0.0)) / 1e6
    s = 1.2832                                          # start value, same as run.jl (CPI increase 2016-2026)
    for it in 1:8
        d_s = load_inputs(input_file; cable_km = cable_km, cable_scale = s)
        d_s = merge(d_s, (demand = d_s.demand .* demand_factor,))
        m = solve_model(d_s, 0.0; endo = true, cap = cap)
        c = objective_value(m) / 1e6
        c_cable = (d_s.fix_x + d_s.var_x * value(m[:NTC])) / 1e6
        s_new = (c_alone - (c - c_cable)) / (c_cable / s)
        println("  it $it: scale $(round(s, digits = 4)) -> cable $(round(c, digits = 3)) MEUR/yr, alone ",
                "$(round(c_alone, digits = 3)), next scale $(round(s_new, digits = 4))"); flush(stdout)
        if abs(s_new - s) < 1e-3
            return (scale = s_new, ntc_MW = value(m[:NTC]), cost_alone_MEUR = c_alone)
        end
        s = s_new
    end
    error("break-even did not converge for $input_file, demand x $demand_factor")
end

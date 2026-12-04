# Faroe Islands main grid without oil: capacity expansion of the existing system (reader 7.1-7.2)
# with a cable to Iceland or Scotland as a transport model (reader 6.4).
# One year in hourly steps, one LP. Names follow the course file 09_investment.jl.
using JuMP
using HiGHS
using DataFrames, CSV

const DATA_DIR = joinpath(dirname(@__DIR__), "data", "processed")

annuity_factor(n, r) = r * (1 + r)^n / (((1 + r)^n) - 1)              # reader 7.1: ann = OC * af
successor(arr, x) = (x == length(arr)) ? 1 : x + 1                     # after the last hour comes the first hour

# Reads one input file (data/processed/input_<year>_<neighbour>.csv), the technology table and the
# availability of the existing wind farms (base_sev_elma.csv) and computes the model parameters.
# cable_km: Iceland 450, Scotland 400. cable_scale: price factor on the Härtel et al. (2017) cable cost.
# wind_profile: new wind, "power_curve" (column ava_wind_pc) or "c3s" (column ava_wind).
# existing_wind_profile: existing wind, "sev" (SEV output / capacity) or "power_curve".
# is_iceland: adds the Landsnet fees. The defaults are the settings we use in run.jl.
function load_inputs(input_file::String; cable_km::Float64, cable_scale = 1.2832, cable_loss = 0.035,
                     wind_profile = "power_curve", existing_wind_profile = "sev",
                     is_iceland::Bool = occursin("iceland", lowercase(input_file)))
    wind_profile in ("power_curve", "c3s") || error("wind_profile must be \"power_curve\" or \"c3s\"")
    existing_wind_profile in ("sev", "power_curve") || error("existing_wind_profile must be \"sev\" or \"power_curve\"")
    time_series = CSV.read(joinpath(DATA_DIR, input_file), DataFrame)
    # existing wind (and PV) use SEV output / installed capacity from base_sev_elma.csv
    time_series_existing = CSV.read(joinpath(DATA_DIR, "base_sev_elma.csv"), DataFrame)
    # ava_wind_pc = ERA5 wind speed x V117 power curve x (1 - 12 % losses), ava_wind = C3S
    ava_wind_new = time_series[:, wind_profile == "power_curve" ? :ava_wind_pc : :ava_wind]
    ava_wind_existing = existing_wind_profile == "power_curve" ? time_series[:, :ava_wind_pc] :
                        time_series_existing[:, :ava_wind]
    tech_data = CSV.read(joinpath(DATA_DIR, "technologies.csv"), DataFrame)
    tech_data.technology = String.(tech_data.technology)

    ### sets ###
    T = time_series[:, :hour] |> collect
    P = tech_data[:, :technology] |> Vector
    DISP = tech_data[tech_data[!, :dispatchable] .== 1, :technology]      # oil, hydro, battery, phs
    NONDISP = tech_data[tech_data[!, :dispatchable] .== 0, :technology]   # wind, pv
    S = ["battery", "phs"]                                                # storage (part of DISP)
    INV = tech_data[tech_data[!, :can_invest] .== 1, :technology]         # can be built: wind, pv, battery, phs

    ### parameters ###
    interest_rate = 0.05
    ic_generation_cap = Dict{String,Float64}()    # EUR per MW per year (annuity + fixed O&M)
    ic_storage_cap = Dict{String,Float64}()       # EUR per MWh per year
    g_max = Dict{String,Float64}()                # existing capacity, MW (reader 7.2)
    d_max = Dict{String,Float64}()                # existing charging power, MW
    l_max = Dict{String,Float64}()                # existing storage size, MWh
    eff_in = Dict{String,Float64}()
    eff_out = Dict{String,Float64}()
    vc = Dict{String,Float64}()                   # EUR/MWh

    for row in eachrow(tech_data)
        p = row.technology
        if row.can_invest == 1
            af = annuity_factor(row.lifetime, interest_rate)
            ic_generation_cap[p] = row.investment_generation * af + row.fom
            row.investment_storage > 0 && (ic_storage_cap[p] = row.investment_storage * af)
        end
        g_max[p] = row.g_max
        row.d_max >= 0 && (d_max[p] = row.d_max)
        row.l_max >= 0 && (l_max[p] = row.l_max)
        row.storage_efficiency_in > 0 && (eff_in[p] = row.storage_efficiency_in)
        row.storage_efficiency_out > 0 && (eff_out[p] = row.storage_efficiency_out)
        vc[p] = row.vc
    end
    ic_storage_cap["phs"] = 0.0                   # pumped hydro: whole cost on the turbine MW (DEA sheet 160)

    # cable cost = fixed part + part per MW, Härtel et al. (2017) Eq. 2 (cable) and Eq. 3 (converter):
    # cable B = B_lp*l*p + B_l*l + B_0, converter N = N_p*p + N_0, "average" set of Table 1 in 2016 prices
    # (includes their 25 % mark-up on contracted cost). https://core.ac.uk/download/249983198.pdf
    B_lp = 970.0             # EUR per MW and km
    B_l = 0.68e6             # EUR per km (fixed)
    B_0 = 0.70e6             # EUR per project (fixed)
    N_p = 80.88e3            # EUR per MW per converter station
    N_0 = 28.38e6            # EUR per converter station (fixed)
    n_stations = 2           # one converter station at each end
    cable_lifetime = 40      # years (own assumption)
    cable_om = 0.01          # O&M per year as share of the investment (own assumption)
    af_x = annuity_factor(cable_lifetime, interest_rate)
    inv_fix_x = (B_l * cable_km + B_0) + n_stations * N_0           # EUR
    inv_var_x = B_lp * cable_km + n_stations * N_p                  # EUR per MW
    # Landsnet tariff, Iceland only (USD -> EUR 1.1616); the fee per MWh is added in the objective
    landsnet_fix_delivery = is_iceland ? 71290 / 1.1616 : 0.0                # EUR per year if a cable is built
    landsnet_var_capacity = is_iceland ? 41527 / 1.1616 : 0.0                # EUR per MW and year
    # cable_scale 1.2832 = CPI increase 2016-2026, brings the 2016 prices to 2026
    fix_x = cable_scale * inv_fix_x * (af_x + cable_om) + landsnet_fix_delivery             # EUR per year, if a cable is built
    var_x = cable_scale * inv_var_x * (af_x + cable_om) + landsnet_var_capacity             # EUR per MW and year
    # Iceland 450 km: fix_x 31.9 M EUR/yr, var_x 88,166 EUR/MW/yr. Scotland 400 km: 28.9 M EUR/yr, 48,167 EUR/MW/yr

    return (
        input_file = input_file, T = T, P = P, DISP = DISP, NONDISP = NONDISP, S = S, INV = INV,
        ic_generation_cap = ic_generation_cap, ic_storage_cap = ic_storage_cap,
        g_max = g_max, d_max = d_max, l_max = l_max, eff_in = eff_in, eff_out = eff_out, vc = vc,
        # pumped hydro site Mýruverkið II (SEV): 70 MW pump / 40 MW turbine, 20 h at full turbine power
        phs_pump_ratio = 1.75, phs_hours = 20.0, phs_cap_max = 40.0,
        cable_km = cable_km, cable_scale = cable_scale, fix_x = fix_x, var_x = var_x,
        cable_loss = cable_loss, is_iceland = is_iceland,                     # share of the import lost in the cable
        demand = time_series[:, :demand] |> Vector,                           # d_t, MW
        wind_profile = wind_profile, existing_wind_profile = existing_wind_profile,
        availability = Dict("wind" => ava_wind_new, "pv" => time_series[:, :ava_pv]),
        availability_existing = Dict("wind" => ava_wind_existing,
                                     "pv" => time_series_existing[:, :ava_pv]),
        bio = time_series[:, :biogas] |> Vector,                              # biogas, fixed, MW
        inflow = time_series[:, :hydro_inflow] |> Vector,                     # water into the hydro reservoir, MWh per hour
        pi_import = time_series[:, :pi] |> Vector,                            # price of the neighbour, EUR/MWh
        dispatch_scale = 8760 / length(T),
    )
end

# Builds and solves the model for the inputs d (from load_inputs).
# ntc: fixed cable size in MW (0 = no cable). endo = true: the model chooses the size NTC, 0 <= NTC <= cap.
# no_export = true: the cable is only used for import.
function solve_model(d, ntc; endo = false, cap = 1000.0, no_export = true)
    T, P, DISP, NONDISP, S, INV = d.T, d.P, d.DISP, d.NONDISP, d.S, d.INV
    vc, g_max, d_max, l_max, eff_in, eff_out = d.vc, d.g_max, d.d_max, d.l_max, d.eff_in, d.eff_out

    m = Model(HiGHS.Optimizer)
    set_silent(m)
    set_attribute(m, "solver", "ipm")

    @variables m begin
        # dispatch
        G[DISP, T] >= 0        # output of oil, hydro and storage discharge
        CU[T] >= 0             # curtailment
        D_stor[S, T] >= 0      # storage charge
        L_stor[S, T] >= 0      # storage level
        # new capacity on top of g_max
        CAP_G[P] >= 0
        CAP_D[S] >= 0
        CAP_L[S] >= 0
        # hydro reservoir level and spilled water
        L_hyd[T] >= 0
        SPILL[T] >= 0
        # cable flows (reader 6.4)
        F_FO_IS[T] >= 0        # export Faroe Islands -> neighbour
        F_IS_FO[T] >= 0        # import neighbour -> Faroe Islands
    end

    # build = 1 if the run has a cable. It is a parameter, not a 0/1 variable, so the model stays an LP.
    # Whether to build at all is decided by comparing with the no-cable run.
    build = (endo || ntc > 0) ? 1.0 : 0.0

    # Landsnet fees per MWh, Iceland only (USD -> EUR 1.1616, ISK -> EUR 143.94)
    landsnet_mwh_fees = d.is_iceland ? (2.1 / 1.1616 + (107.45 + 106.05) / 143.94) : 0.0

    # cable size chosen by the model: ntc becomes the variable NTC (like CAP_G)
    if endo
        @variable(m, 0 <= NTC <= cap)
        ntc = NTC
    end

    # min C = C_gen + C_inv (reader 7.1) + import at pi_t + yearly cable cost
    @objective(m, Min,
        sum(vc[disp] * G[disp, t] for disp in DISP, t in T) * d.dispatch_scale
        + sum(d.ic_generation_cap[p] * CAP_G[p] for p in INV)
        + sum(d.ic_storage_cap[s] * CAP_L[s] for s in S)
        + sum((d.pi_import[t] + landsnet_mwh_fees) * (F_IS_FO[t] - F_FO_IS[t]) for t in T) * d.dispatch_scale
        + d.var_x * ntc          # cable: part per MW (Härtel et al. 2017)
        + d.fix_x * build        # cable: fixed part, paid once if there is a cable
    )

    # wind and solar feed-in before curtailment, existing + new capacity (reader 7.2)
    @expression(m, feed_in[ndisp = NONDISP, t = T],
        d.availability_existing[ndisp][t] * g_max[ndisp] + d.availability[ndisp][t] * CAP_G[ndisp]
    )

    # energy balance (reader 6.4)
    @constraint(m, ElectricityBalance[t = T],
        sum(G[disp, t] for disp in DISP)
        + sum(feed_in[ndisp, t] for ndisp in NONDISP)
        + d.bio[t]
        - sum(D_stor[s, t] for s in S)
        - CU[t]
        + (1 - d.cable_loss) * F_IS_FO[t]   # import, only (1 - loss) arrives
        - F_FO_IS[t]                        # export
        ==
        d.demand[t]
    )

    # max output (reader 7.2)
    @constraint(m, MaxGeneration[disp = DISP, t = T],
        G[disp, t] <= g_max[disp] + CAP_G[disp]
    )

    # only available wind and solar can be curtailed
    @constraint(m, MaxCurtailment[t = T],
        CU[t] <= sum(feed_in[ndisp, t] for ndisp in NONDISP)
    )

    # max charging (reader 7.2)
    @constraint(m, MaxCharge[s = S, t = T],
        D_stor[s, t] <= d_max[s] + CAP_D[s]
    )

    # battery: same inverter for charging and discharging (as in the course file)
    @constraint(m, SymmetricChargingPower,
        CAP_G["battery"] == CAP_D["battery"]
    )

    # pumped hydro site: pump size, storage hours and max size
    @constraint(m, PhsPump, CAP_D["phs"] == d.phs_pump_ratio * CAP_G["phs"])
    @constraint(m, PhsEnergy, CAP_L["phs"] == d.phs_hours * CAP_G["phs"])
    @constraint(m, PhsSite, CAP_G["phs"] <= d.phs_cap_max)

    # max storage level (reader 7.2)
    @constraint(m, MaxLevel[s = S, t = T],
        L_stor[s, t] <= l_max[s] + CAP_L[s]
    )

    # storage balance (reader 7.1), cyclic over the year
    @constraint(m, StorageLevel[s = S, t = T],
        L_stor[s, successor(T, t)]
        ==
        L_stor[s, t]
        + eff_in[s] * D_stor[s, t]
        - (1 / eff_out[s]) * G[s, t]
    )

    # existing hydro: one reservoir with inflow and spill, cyclic over the year
    @constraint(m, HydroLevel[t = T],
        L_hyd[successor(T, t)] == L_hyd[t] + d.inflow[t] - G["hydro", t] - SPILL[t]
    )
    @constraint(m, MaxHydroLevel[t = T], L_hyd[t] <= l_max["hydro"])

    # no new hydro or oil plants
    @constraint(m, NoNewCapacity[p = setdiff(P, INV)], CAP_G[p] == 0)

    # no oil in any hour
    @constraint(m, NoOil[t = T], G["oil", t] == 0)

    # cable (reader 6.4): flows up to ntc, one cable so import + export <= ntc
    @constraint(m, MaxExport[t = T], F_FO_IS[t] <= ntc)
    @constraint(m, MaxImport[t = T], F_IS_FO[t] <= ntc)
    @constraint(m, OneCable[t = T], F_FO_IS[t] + F_IS_FO[t] <= ntc)

    # import only, no export from the Faroes
    if no_export
        @constraint(m, NoExport[t = T], F_FO_IS[t] == 0)
    end

    optimize!(m)
    return m
end

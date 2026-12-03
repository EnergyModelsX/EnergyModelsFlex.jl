# Declare all resources of the case
power = ResourceCarrier("Power", 0.0)
co2 = ResourceEmit("CO₂", 0.0)

# Declare the investment model used in the case "Investments"
inv_modeltype = InvestmentModel(
    Dict(co2 => FixedProfile(10)),
    Dict(co2 => FixedProfile(0)),
    co2,
    0.0,
)

"""
    ccl_case(; kwargs...)

Create the `Case` and `modeltype` for the `CapacityCostLink` tests. A cheap source (price of
1) is connected to the sink through the `CapacityCostLink`, while an expensive source (price
of 4) is connected through a `Direct` link. Each strategic period consists of 8 operational
periods with durations of 2 h and 4 h, and `op_per_strat` is twice their total duration, so
that a unit of flow through the link saves 6 per hour. The sink has a base demand of 1 and a
peak of 10 and 9 in the first two operational periods, so that the model has to decide in
each price period between paying for link capacity and using the expensive source.
"""
function ccl_case(;
    𝒯 = TwoLevel([1, 2], SimpleTimes([2, 2, 4, 4, 2, 2, 4, 4]); op_per_strat = 48.0),
    cap = FixedProfile(10),
    capacity_price = StrategicProfile([
        OperationalProfile([30, 30, 60, 60, 40, 40, 100, 100]),
        FixedProfile(10),
    ]),
    cap_per_dur = 12,
    data = ExtensionData[],
    modeltype = OperationalModel(
        Dict(co2 => FixedProfile(10)),
        Dict(co2 => FixedProfile(0)),
        co2,
    ),
)
    # Define the different resources
    𝒫 = [power, co2]

    # Create the nodes
    𝒩 = [
        RefSource(
            "cheap source",
            FixedProfile(10),
            FixedProfile(1),
            FixedProfile(0),
            Dict(power => 1),
        ),
        RefSource(
            "expensive source",
            FixedProfile(10),
            FixedProfile(4),
            FixedProfile(0),
            Dict(power => 1),
        ),
        RefSink(
            "sink",
            OperationalProfile([10, 9, 1, 1, 1, 1, 1, 1]),
            Dict(:surplus => FixedProfile(4), :deficit => FixedProfile(100)),
            Dict(power => 1),
        ),
    ]

    # Connect the nodes
    ℒ = [
        Direct("Direct link", 𝒩[2], 𝒩[3], Linear()),
        CapacityCostLink(
            "Capacity cost link",
            𝒩[1],
            𝒩[3],
            cap,
            capacity_price,
            cap_per_dur,
            power,
            data,
        ),
    ]

    # Input data structure
    case = Case(𝒯, 𝒫, [𝒩, ℒ])

    return case, modeltype
end

function ccl_model(; kwargs...)
    case, modeltype = ccl_case(; kwargs...)
    m = create_model(case, modeltype)
    return m, case, modeltype
end

# Test that the fields of a `CapacityCostLink` are correctly checked
# - EMB.check_link(l::CapacityCostLink, 𝒯::TimeStructure, ::EnergyModel, ::Bool)
@testset "Check functions" begin
    # Set the global to true to suppress the error message
    EMB.TEST_ENV = true

    # Test that the capacity is non-negative in all strategic periods
    @test_throws AssertionError ccl_model(; cap = StrategicProfile([10, -5]))

    # Test that the capacity price is non-negative in all strategic periods
    @test_throws AssertionError ccl_model(; capacity_price = StrategicProfile([10, -10]))

    # Test that the period duration can be indexed by a price period
    @test_throws AssertionError ccl_model(; cap_per_dur = OperationalProfile(fill(12, 8)))

    # Test that the operational time structure can be partitioned by `period_duration`
    # (24 h cannot be partitioned into price periods of 16 h)
    @test_throws AssertionError ccl_model(; cap_per_dur = 16)

    # Test that all durations of the price periods are positive while the partitioning
    # itself is consistent (12 h + 2 h (a price period of 0 h still contains one
    # operational period) + 10 h = 24 h)
    @test_throws AssertionError ccl_model(; cap_per_dur = [12, 0, 10])

    # Set the global to false to allow for error messages again
    EMB.TEST_ENV = false
end

# Test that the utility functions of a `CapacityCostLink` return the correct values
@testset "Utility functions" begin
    # Create the case with the default capacity price and `EmptyData` as data, bound to
    # compare them, and extract the link and time structure
    capacity_price = StrategicProfile([
        OperationalProfile([30, 30, 60, 60, 40, 40, 100, 100]),
        FixedProfile(10),
    ])
    data = ExtensionData[EmptyData()]
    case, = ccl_case(; capacity_price, data)
    cc_link = get_links(case)[2]
    𝒯 = get_time_struct(case)
    𝒯ᵖᵈ = EMF.periods(cc_link, 𝒯)
    𝒯ᴵⁿᵛ = strategic_periods(𝒯)

    @testset "Identification functions" begin
        # New methods for functions of EnergyModelsBase
        @test has_capacity(cc_link)
        @test has_opex(cc_link)
    end

    @testset "Extraction functions" begin
        # Functions of EnergyModelsBase
        @test formulation(cc_link) == Linear()

        # New methods for functions of EnergyModelsBase
        @test EMB.link_data(cc_link) == data
        @test capacity(cc_link) == FixedProfile(10)
        @test all(capacity(cc_link, t) == 10 for t ∈ 𝒯)
        @test inputs(cc_link) == [power]
        @test outputs(cc_link) == [power]

        # New functions of EnergyModelsFlex
        @test EMF.cap_price(cc_link) == capacity_price
        @test all(EMF.cap_price(cc_link, t) == capacity_price[t] for t ∈ 𝒯)
        @test EMF.period_duration(cc_link) == FixedProfile(12)
        @test all(EMF.period_duration(cc_link, t_pd) == 12 for t_pd ∈ 𝒯ᵖᵈ)
        @test EMF.cap_resource(cc_link) == power
    end

    @testset "Price periods - FixedProfile" begin
        # Each strategic period (24 h) is partitioned into 2 price periods of 4 operational
        # periods (12 h) each
        @test length(collect(𝒯ᵖᵈ)) == 4
        @test all(length(collect(t_pd)) == 4 for t_pd ∈ 𝒯ᵖᵈ)
        @test all(sum(duration(t) for t ∈ t_pd) == 12 for t_pd ∈ 𝒯ᵖᵈ)
        @test all(length(collect(EMF.periods(cc_link, t_inv))) == 2 for t_inv ∈ 𝒯ᴵⁿᵛ)

        # Test that the price periods cover the time structure in order and that the price
        # periods of the strategic periods correspond to the price periods of the time
        # structure
        𝒯ᵖᵈ_inv = [t_pd for t_inv ∈ 𝒯ᴵⁿᵛ for t_pd ∈ EMF.periods(cc_link, t_inv)]
        @test vcat([collect(t_pd) for t_pd ∈ 𝒯ᵖᵈ]...) == collect(𝒯)
        @test vcat([collect(t_pd) for t_pd ∈ 𝒯ᵖᵈ_inv]...) == collect(𝒯)

        # Test that the average capacity price is weighted by the durations, i.e. differs
        # from the arithmetic mean of 70 in the second price period of sp1
        exp_val = StrategicProfile([
            PartitionProfile([
                (30 * 2 + 30 * 2 + 60 * 4 + 60 * 4) / 12,
                (40 * 2 + 40 * 2 + 100 * 4 + 100 * 4) / 12,
            ]),
            PartitionProfile([10.0, 10.0]),
        ])
        @test all(EMF.get_avg_cap_price(cc_link, t_pd) ≈ exp_val[t_pd] for t_pd ∈ 𝒯ᵖᵈ)
        @test !(EMF.get_avg_cap_price(cc_link, 𝒯ᵖᵈ[2]) ≈ (40 + 40 + 100 + 100) / 4)
    end

    @testset "Price periods - PartitionProfile" begin
        # Create the case with price periods of 8 h and 16 h
        case, = ccl_case(; cap_per_dur = PartitionProfile([8, 16]))
        cc_link = get_links(case)[2]
        𝒯 = get_time_struct(case)
        𝒯ᵖᵈ = EMF.periods(cc_link, 𝒯)

        # Test the partitioning of the time structure
        @test [length(collect(t_pd)) for t_pd ∈ 𝒯ᵖᵈ] == repeat([3, 5], 2)
        @test [sum(duration(t) for t ∈ t_pd) for t_pd ∈ 𝒯ᵖᵈ] == repeat([8, 16], 2)
        @test [EMF.period_duration(cc_link, t_pd) for t_pd ∈ 𝒯ᵖᵈ] == repeat([8, 16], 2)
        @test vcat([collect(t_pd) for t_pd ∈ 𝒯ᵖᵈ]...) == collect(𝒯)

        # Test the average capacity price in each price period. The second price period of
        # sp1 includes the operational periods 4 to 8
        exp_val = StrategicProfile([
            PartitionProfile([
                (30 * 2 + 30 * 2 + 60 * 4) / 8,
                (60 * 4 + 40 * 2 + 40 * 2 + 100 * 4 + 100 * 4) / 16,
            ]),
            PartitionProfile([10.0, 10.0]),
        ])
        @test all(EMF.get_avg_cap_price(cc_link, t_pd) ≈ exp_val[t_pd] for t_pd ∈ 𝒯ᵖᵈ)
    end
end

# Test that all constructors of a `CapacityCostLink` result in the same link
@testset "Constructor methods" begin
    # Create the case and extract the nodes and the time structure
    case, = ccl_case()
    src_cheap, _, sink = get_nodes(case)
    𝒯 = get_time_struct(case)
    args = ("Capacity cost link", src_cheap, sink, FixedProfile(10), FixedProfile(50))

    # Create the reference link through the inner constructor
    l_ref = CapacityCostLink(args..., FixedProfile(12), power, Linear(), ExtensionData[])
    fnames = fieldnames(CapacityCostLink)

    # Test that the constructors with a `Number` or a `TimeProfile` as period duration
    # result in the same link
    links = [
        CapacityCostLink(args..., 12, power),
        CapacityCostLink(args..., 12, power, ExtensionData[]),
        CapacityCostLink(args..., 12, power, Linear()),
        CapacityCostLink(args..., 12, power, Linear(), ExtensionData[]),
        CapacityCostLink(args..., FixedProfile(12), power),
        CapacityCostLink(args..., FixedProfile(12), power, ExtensionData[]),
        CapacityCostLink(args..., FixedProfile(12), power, Linear()),
    ]
    for l ∈ links
        @test all(getproperty(l, field) == getproperty(l_ref, field) for field ∈ fnames)
    end

    # Test that the constructors with a `Vector` as period duration result in a
    # `PartitionProfile`
    fnames = filter(f -> f ≠ :cap_period_duration, fieldnames(CapacityCostLink))
    links = [
        CapacityCostLink(args..., [8, 16], power),
        CapacityCostLink(args..., [8, 16], power, ExtensionData[]),
        CapacityCostLink(args..., [8, 16], power, Linear()),
        CapacityCostLink(args..., [8, 16], power, Linear(), ExtensionData[]),
    ]
    for l ∈ links
        @test isa(EMF.period_duration(l), PartitionProfile) &&
            [EMF.period_duration(l, t_pd) for t_pd ∈ EMF.periods(l, 𝒯)] ==
                repeat([8, 16], 2) &&
            all(getproperty(l, field) == getproperty(l_ref, field) for field ∈ fnames)
    end
end

# Test that the constraints of a `CapacityCostLink` are correctly implemented
@testset "Constraint implementation" begin
    function ccl_standard_test(m, case)
        # Extract the individual elements
        cc_link = get_links(case)[2]
        𝒯 = get_time_struct(case)
        𝒯ᵖᵈ = EMF.periods(cc_link, 𝒯)
        𝒯ᴵⁿᵛ = strategic_periods(𝒯)
        p_cap = EMF.cap_resource(cc_link)

        # Reassign the values of the variables
        var_in = value.(m[:link_in][cc_link, :, :])
        var_use_max = value.(m[:ccl_cap_use_max][cc_link, :])
        var_use_cost = value.(m[:ccl_cap_use_cost][cc_link, :])

        # Test that the variables are created for all price periods
        # - EMB.variables_element(m, ℒˢᵘᵇ::Vector{<:CapacityCostLink}, 𝒯::TimeStructure, ::EnergyModel)
        @test length(m[:ccl_cap_use_max][cc_link, :]) == length(collect(𝒯ᵖᵈ))
        @test length(m[:ccl_cap_use_cost][cc_link, :]) == length(collect(𝒯ᵖᵈ))

        # Test that the link has no losses
        # - EMB.create_link(m, l::CapacityCostLink, 𝒯::TimeStructure, 𝒫, modeltype::EnergyModel)
        @test all(
            isapprox(
                value(m[:link_out][cc_link, t, p_cap]),
                var_in[t, p_cap];
                atol = TEST_ATOL,
            )
        for t ∈ 𝒯)

        # Test that the installed capacity bounds the usage
        # - EMB.create_link(m, l::CapacityCostLink, 𝒯::TimeStructure, 𝒫, modeltype::EnergyModel)
        @test all(
            var_in[t, p_cap] ≲ value(m[:link_cap_inst][cc_link, t])
        for t ∈ 𝒯)

        # Test that the maximum capacity usage bounds the usage in all operational periods
        # of a price period and that it is tight in the optimal solution, as all prices are
        # positive
        # - EMB.create_link(m, l::CapacityCostLink, 𝒯::TimeStructure, 𝒫, modeltype::EnergyModel)
        @test all(
            var_in[t, p_cap] ≲ var_use_max[t_pd]
        for t_pd ∈ 𝒯ᵖᵈ for t ∈ t_pd)
        @test all(
            isapprox(
                var_use_max[t_pd],
                maximum(var_in[t, p_cap] for t ∈ t_pd);
                atol = TEST_ATOL,
            )
        for t_pd ∈ 𝒯ᵖᵈ)

        # Test that the capacity cost of a price period is given by the average price
        # - EMB.create_link(m, l::CapacityCostLink, 𝒯::TimeStructure, 𝒫, modeltype::EnergyModel)
        @test all(
            isapprox(
                var_use_cost[t_pd],
                var_use_max[t_pd] * EMF.get_avg_cap_price(cc_link, t_pd);
                atol = TEST_ATOL,
            )
        for t_pd ∈ 𝒯ᵖᵈ)

        # Test that the variable OPEX is the unweighted sum of the capacity costs of all
        # price periods within a strategic period
        # - EMB.create_link(m, l::CapacityCostLink, 𝒯::TimeStructure, 𝒫, modeltype::EnergyModel)
        @test all(
            isapprox(
                value(m[:link_opex_var][cc_link, t_inv]),
                sum(var_use_cost[t_pd] for t_pd ∈ EMF.periods(cc_link, t_inv));
                atol = TEST_ATOL,
            )
        for t_inv ∈ 𝒯ᴵⁿᵛ)

        # Test that the fixed OPEX is fixed to 0
        # - EMB.create_link(m, l::CapacityCostLink, 𝒯::TimeStructure, 𝒫, modeltype::EnergyModel)
        @test all(is_fixed(m[:link_opex_fixed][cc_link, t_inv]) for t_inv ∈ 𝒯ᴵⁿᵛ)
        @test all(value(m[:link_opex_fixed][cc_link, t_inv]) == 0 for t_inv ∈ 𝒯ᴵⁿᵛ)
    end

    # Create, optimize, and test the model through the standard tests
    ccl_optimize = (; kwargs...) -> element_optimize(ccl_model, ccl_standard_test; kwargs...)

    # The variable OPEX of the expensive source for a unit of flow over 1 h, scaled to the
    # strategic period
    opex_exp = 4 * 48 / 24

    @testset "Base case" begin
        # Create and optimize the model with price periods of 12 h, that is 2 price periods
        # in each strategic period
        m, case, modeltype = ccl_optimize()
        src_exp = get_nodes(case)[2]
        cc_link = get_links(case)[2]
        𝒯 = get_time_struct(case)
        𝒯ᵖᵈ = EMF.periods(cc_link, 𝒯)
        𝒯ᴵⁿᵛ = strategic_periods(𝒯)

        # Test that the installed capacity is fixed to the capacity
        # - EMB.create_link(m, l::CapacityCostLink, 𝒯::TimeStructure, 𝒫, modeltype::EnergyModel)
        @test all(is_fixed(m[:link_cap_inst][cc_link, t]) for t ∈ 𝒯)
        @test all(value(m[:link_cap_inst][cc_link, t]) == 10 for t ∈ 𝒯)

        # Test the maximum capacity usage in each price period. A unit of capacity saves
        # 6 * 12 h = 72 for the base demand, 6 * 4 h = 24 for the peak of 9 and 6 * 2 h = 12
        # for the peak of 10
        # Sp1: Only the base demand at the price of 50, not at 80 (arithmetic mean of 70)
        # Sp2: All demand, as the price of 10 is below all savings
        # - EMB.create_link(m, l::CapacityCostLink, 𝒯::TimeStructure, 𝒫, modeltype::EnergyModel)
        exp_val = StrategicProfile([PartitionProfile([1, 0]), PartitionProfile([10, 1])])
        @test all(
            isapprox(value(m[:ccl_cap_use_max][cc_link, t_pd]), exp_val[t_pd]; atol = TEST_ATOL)
        for t_pd ∈ 𝒯ᵖᵈ)

        # Test the OPEX of the `CapacityCostLink`
        # - EMB.create_link(m, l::CapacityCostLink, 𝒯::TimeStructure, 𝒫, modeltype::EnergyModel)
        exp_val = StrategicProfile([1 * 50 + 0 * 80, 10 * 10 + 1 * 10])
        @test all(
            value(m[:link_opex_var][cc_link, t_inv]) ≈ exp_val[t_inv]
        for t_inv ∈ 𝒯ᴵⁿᵛ)

        # Test the OPEX of the expensive source
        # Sp1: Peak of the first and complete demand of the second price period
        # Sp2: Not used
        # - EMB.create_link(m, l::CapacityCostLink, 𝒯::TimeStructure, 𝒫, modeltype::EnergyModel)
        exp_val = StrategicProfile([((10 - 1) * 2 + (9 - 1) * 2 + 1 * 12) * opex_exp, 0])
        @test all(
            isapprox(value(m[:opex_var][src_exp, t_inv]), exp_val[t_inv]; atol = TEST_ATOL)
        for t_inv ∈ 𝒯ᴵⁿᵛ)
    end

    @testset "Duration of periods" begin
        # Create and optimize the model with price periods of 8 h and 16 h
        cap_per_dur = PartitionProfile([8, 16])
        m, case, modeltype = ccl_optimize(; cap_per_dur)
        src_exp = get_nodes(case)[2]
        cc_link = get_links(case)[2]
        𝒯 = get_time_struct(case)
        𝒯ᵖᵈ = EMF.periods(cc_link, 𝒯)
        𝒯ᴵⁿᵛ = strategic_periods(𝒯)

        # Test the maximum capacity usage in each price period. A unit of capacity saves
        # 6 * 8 h = 48 and 6 * 16 h = 96 for the base demand and 24 and 12 for the peaks
        # Sp1: Only the base demand, as the prices of 45 and 75 are below 48 and 96
        # Sp2: All demand, as the price of 10 is below all savings
        # - EMB.create_link(m, l::CapacityCostLink, 𝒯::TimeStructure, 𝒫, modeltype::EnergyModel)
        exp_val = StrategicProfile([PartitionProfile([1, 1]), PartitionProfile([10, 1])])
        @test all(
            isapprox(value(m[:ccl_cap_use_max][cc_link, t_pd]), exp_val[t_pd]; atol = TEST_ATOL)
        for t_pd ∈ 𝒯ᵖᵈ)

        # Test the OPEX of the `CapacityCostLink`
        # - EMB.create_link(m, l::CapacityCostLink, 𝒯::TimeStructure, 𝒫, modeltype::EnergyModel)
        exp_val = StrategicProfile([1 * 45 + 1 * 75, 10 * 10 + 1 * 10])
        @test all(
            value(m[:link_opex_var][cc_link, t_inv]) ≈ exp_val[t_inv]
        for t_inv ∈ 𝒯ᴵⁿᵛ)

        # Test the OPEX of the expensive source
        # Sp1: Peak above the base demand
        # Sp2: Not used
        # - EMB.create_link(m, l::CapacityCostLink, 𝒯::TimeStructure, 𝒫, modeltype::EnergyModel)
        exp_val = StrategicProfile([((10 - 1) * 2 + (9 - 1) * 2) * opex_exp, 0])
        @test all(
            isapprox(value(m[:opex_var][src_exp, t_inv]), exp_val[t_inv]; atol = TEST_ATOL)
        for t_inv ∈ 𝒯ᴵⁿᵛ)
    end

    @testset "Operational scenarios and representative periods" begin
        # Create the time structures with 2 identical operational scenarios or
        # representative periods in each strategic period
        ops = SimpleTimes([2, 2, 4, 4, 2, 2, 4, 4])
        oscs = OperationalScenarios(2, ops)
        reps = RepresentativePeriods(2, 48, [0.5, 0.5], [ops, ops])
        𝒯_osc = TwoLevel([1, 2], oscs; op_per_strat = 48.0)
        𝒯_rp = TwoLevel([1, 2], reps; op_per_strat = 48.0)

        for 𝒯 ∈ [𝒯_osc, 𝒯_rp]
            # Create and optimize the model
            m, case, modeltype = ccl_optimize(; 𝒯)
            cc_link = get_links(case)[2]
            𝒯 = get_time_struct(case)
            𝒯ᵖᵈ = EMF.periods(cc_link, 𝒯)
            𝒯ᴵⁿᵛ = strategic_periods(𝒯)

            # Test that the price periods restart in each operational scenario or
            # representative period
            # - EMB.variables_element(m, ℒˢᵘᵇ::Vector{<:CapacityCostLink}, 𝒯::TimeStructure, ::EnergyModel)
            @test [length(collect(t_pd)) for t_pd ∈ 𝒯ᵖᵈ] == fill(4, 8)
            @test all(length(collect(EMF.periods(cc_link, t_inv))) == 4 for t_inv ∈ 𝒯ᴵⁿᵛ)
            @test vcat([collect(t_pd) for t_pd ∈ 𝒯ᵖᵈ]...) == collect(𝒯)

            # Test the maximum capacity usage in each price period. The capacity cost is
            # charged unweighted per scenario or representative period, while the saving
            # is weighted by 0.5: 36 for the base demand, 12 for the peak of 9 and 6 for the
            # peak of 10
            # This is the current behavior and planned to change
            # Sp1: Not used, as the prices of 50 and 80 are above 36
            # Sp2: Demand up to 9, as the price of 10 is between 6 and 12
            # - EMB.create_link(m, l::CapacityCostLink, 𝒯::TimeStructure, 𝒫, modeltype::EnergyModel)
            exp_val = StrategicProfile([PartitionProfile([0, 0]), PartitionProfile([9, 1])])
            @test all(
                isapprox(
                    value(m[:ccl_cap_use_max][cc_link, t_pd]),
                    exp_val[t_pd];
                    atol = TEST_ATOL,
                )
            for t_pd ∈ 𝒯ᵖᵈ)
        end
    end

    @testset "Investments" begin
        # Create and optimize the model with a link without installed capacity and the
        # option to invest, using price periods of 12 h
        inv_data = SingleInvData(
            FixedProfile(100),
            FixedProfile(10),
            ContinuousInvestment(FixedProfile(0), FixedProfile(10)),
        )
        data = ExtensionData[inv_data]
        m, case, modeltype =
            ccl_optimize(; cap = FixedProfile(0), data, modeltype = inv_modeltype)
        src_exp = get_nodes(case)[2]
        cc_link = get_links(case)[2]
        𝒯 = get_time_struct(case)
        𝒯ᵖᵈ = EMF.periods(cc_link, 𝒯)
        𝒯ᴵⁿᵛ = strategic_periods(𝒯)

        # Test the investment in the link capacity. The investment of 1 in sp1 saves more
        # than its capex of 100, while it does not pay off in sp2
        # - EMB.create_link(m, l::CapacityCostLink, 𝒯::TimeStructure, 𝒫, modeltype::EnergyModel)
        exp_add = StrategicProfile([1, 0])
        @test all(
            isapprox(value(m[:link_cap_add][cc_link, t_inv]), exp_add[t_inv]; atol = TEST_ATOL)
        for t_inv ∈ 𝒯ᴵⁿᵛ)
        @test all(isapprox(value(m[:link_cap_inst][cc_link, t]), 1; atol = TEST_ATOL) for t ∈ 𝒯)
        exp_capex = StrategicProfile([100, 0])
        @test all(
            isapprox(
                value(m[:link_cap_capex][cc_link, t_inv]),
                exp_capex[t_inv];
                atol = TEST_ATOL,
            )
        for t_inv ∈ 𝒯ᴵⁿᵛ)

        # Test the maximum capacity usage in each price period
        # Sp1: Demand up to 1, the installed capacity
        # Sp2: Demand up to 1, the installed capacity
        # - EMB.create_link(m, l::CapacityCostLink, 𝒯::TimeStructure, 𝒫, modeltype::EnergyModel)
        exp_val = StrategicProfile([PartitionProfile([1, 0]), PartitionProfile([1, 1])])
        @test all(
            isapprox(
                value(m[:ccl_cap_use_max][cc_link, t_pd]),
                exp_val[t_pd];
                atol = TEST_ATOL,
            )
        for t_pd ∈ 𝒯ᵖᵈ)

        # Test the variable OPEX of the expensive source, which covers the demand exceeding
        # the link capacity
        # - EMB.create_link(m, l::CapacityCostLink, 𝒯::TimeStructure, 𝒫, modeltype::EnergyModel)
        exp_val = StrategicProfile([46, 34] * opex_exp)
        @test all(
            isapprox(value(m[:opex_var][src_exp, t_inv]), exp_val[t_inv]; atol = TEST_ATOL)
        for t_inv ∈ 𝒯ᴵⁿᵛ)

        # Test the objective, the negated sum of the capex of 100 in sp1 and the variable
        # OPEX of both sources and the link per strategic period (durations 1 and 2). The
        # link charges 50 in sp1 (usage 1 in the first price period at the average price
        # of 50) and 20 in sp2 (usage 1 in both price periods at the price of 10)
        # - EMB.create_link(m, l::CapacityCostLink, 𝒯::TimeStructure, 𝒫, modeltype::EnergyModel)
        exp_obj = -(100 + (24 + 368 + 50) * 1 + (48 + 272 + 20) * 2)
        @test objective_value(m) ≈ exp_obj atol = TEST_ATOL
    end
end

# Test that a `CapacityCostLink` is read from and written to input files
@testset "Input processing" begin
    @testset "Reading" begin
        case, modeltype = ccl_case(; capacity_price = StrategicProfile([40, 10]))
        𝒯 = get_time_struct(case)
        case_data = EMInp.CaseData(𝒯, get_products(case), modeltype)
        src_cheap, _, sink = get_nodes(case)
        l_ref = get_links(case)[2]

        # Test that the link is created from the input data with the id built from the ids
        # of the connected nodes
        # - EMInp.create_single_link(link_type::Type{CapacityCostLink}, from::EMB.Node, to::EMB.Node, link_data::Dict, case_data::AbstractCaseData, storyline::AbstractStoryline, modeltype::EnergyModel)
        link_data = Dict(
            "type" => "CapacityCostLink",
            "formulation" => "Linear",
            "capacity" => 10,
            "capacity_price" => [40, 10],
            "capacity_price_periods" => 12,
            "resource" => "Power",
            "from" => "cheap source",
            "to" => "sink",
        )
        link_type = EMInp.LINK_MAP[link_data["type"]]
        args = (link_data, case_data, BaseStoryline(), modeltype)
        l = EMInp.create_single_link(link_type, src_cheap, sink, args...)
        @test typeof(l) == typeof(l_ref)
        @test l.id == "cheap source-sink"
        @test l.from == src_cheap
        @test l.to == sink
        @test capacity(l) == capacity(l_ref)
        @test all(EMF.cap_price(l, t) == EMF.cap_price(l_ref, t) for t ∈ 𝒯)
        @test EMF.period_duration(l) == EMF.period_duration(l_ref)
        @test EMF.cap_resource(l) == power
        @test isa(formulation(l), Linear)
        @test isempty(EMB.link_data(l))
    end

    @testset "Writing" begin
        # Test that the link is written to input files and read again, with the capacity
        # price in a CSV file and the duration of the price periods as a number
        # - EMInp.add_additional_fields!(map::OrderedDict{String,Any}, ::CapacityCostLink)
        case, modeltype = ccl_case()
        𝒯 = get_time_struct(case)
        dir = mktempdir()
        create_input_files(case, modeltype, dir; casename = "case_ccl")
        case_inp, _ = setup_case(dir, OperationalModel, 𝒯, BaseCase("case_ccl"))
        l = only(filter(l -> isa(l, CapacityCostLink), get_links(case_inp)))
        l_ref = get_links(case)[2]
        @test l.from.id == "cheap source"
        @test l.to.id == "sink"
        @test capacity(l) == capacity(l_ref)
        @test all(EMF.cap_price(l, t) == EMF.cap_price(l_ref, t) for t ∈ 𝒯)
        @test EMF.period_duration(l) == EMF.period_duration(l_ref)
        @test EMF.cap_resource(l) == power
        @test isa(formulation(l), Linear)
        @test isempty(EMB.link_data(l))
    end
end

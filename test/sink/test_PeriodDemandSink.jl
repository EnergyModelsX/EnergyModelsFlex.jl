# Declare all resources of the case
power = ResourceCarrier("Power", 0.0)
co2 = ResourceEmit("CO₂", 1.0)

# Declare the warnings logged by the checks of a `StratPeriodDemandSink`
warn_capacity =
    "The scaled summation of the capacity in each operational period is " *
    "smaller than the strategic demand in at least one strategic period. As a " *
    "consequence, a deficit for `demand_sink_strat_deficit` is guaranteed."
warn_min_cap =
    "The minimum demand of at least one demand period is larger than the capacity " *
    "within the demand period. As a consequence, a deficit for `demand_sink_deficit` " *
    "is guaranteed."
warn_min_sum =
    "The sum of the minimum period demands is in at least one strategic period " *
    "larger than 1. As a consequence, a deficit for `demand_sink_deficit` is " *
    "guaranteed."
warn_max_sum =
    "The sum of the maximum period demands is in at least one strategic period " *
    "smaller than 1. As a consequence, a surplus for `demand_sink_surplus` is " *
    "guaranteed."
warn_min_above_max =
    "The minimum demand through the field `period_min` is larger than the " *
    "maximum demand through the field `period_max` in at least one demand " *
    "period resulting in a guaranteed penalty"

# Declare the model type of the investment cases of both sinks and of the checks
inv_modeltype = InvestmentModel(
    Dict(co2 => FixedProfile(10)),
    Dict(co2 => FixedProfile(0)),
    co2,
    0.0,
)

"""
    per_dem_case(snk; kwargs...)

Create the `Case` and `modeltype` for the tests of the period demand sinks. A power source
with distinct prices within each demand period supplies the sink `snk`, so that the model
satisfies the demand of a demand period in its cheapest operational periods. The
default time structure has 2 strategic periods with 3 demand periods of 4 h consisting of
3, 3, and 2 operational periods of varying duration, and `op_per_strat` is twice the
duration of the operational periods, so that the strategic scaling factor of the costs is
2.
"""
function per_dem_case(
    snk;
    𝒯 = TwoLevel(2, 1, SimpleTimes([1, 1, 2, 2, 1, 1, 2, 2]); op_per_strat = 24.0),
    price = OperationalProfile([1, 2, 4, 5, 1, 3, 7, 8]),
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
            "power source",
            FixedProfile(10),
            price,
            FixedProfile(0),
            Dict(power => 1),
        ),
        snk,
    ]

    # Connect the nodes
    ℒ = [Direct("power source-sink", 𝒩[1], 𝒩[2])]

    # Input data structure
    case = Case(𝒯, 𝒫, [𝒩, ℒ])

    return case, modeltype
end

"""
    per_dem_snk_case(; kwargs...)

Create the `Case` and `modeltype` for the `PeriodDemandSink` tests through
[`per_dem_case`](@ref), to which the remaining keyword arguments are forwarded. The demand
of the third demand period exceeds the capacity of the sink in the first strategic period,
while all demands can be satisfied in the second strategic period.
"""
function per_dem_snk_case(;
    cap = FixedProfile(6),
    per_dur = 4,
    per_dem = StrategicProfile([PartitionProfile([12, 20, 30]), PartitionProfile([24, 12, 12])]),
    penalty = Dict(:surplus => FixedProfile(2), :deficit => FixedProfile(100)),
    input = Dict(power => 1),
    data = ExtensionData[],
    kwargs...,
)
    snk = PeriodDemandSink("period demand", cap, per_dur, per_dem, penalty, input, data)
    return per_dem_case(snk; kwargs...)
end

function per_dem_snk_model(; kwargs...)
    case, modeltype = per_dem_snk_case(; kwargs...)
    m = create_model(case, modeltype)
    return m, case, modeltype
end

"""
    strat_per_dem_snk_case(; kwargs...)

Create the `Case` and `modeltype` for the `StratPeriodDemandSink` tests through
[`per_dem_case`](@ref), to which the remaining keyword arguments are forwarded. The
strategic demands of 60 and 80 correspond to a total energy usage of 30 and 40 due to the
strategic scaling factor of 2. The fractions of the strategic demand bound the energy
usage of the demand periods to 6-15, 9-18, and 3-12 in the first and to 8-20, 12-24, and
4-16 in the second strategic period.
"""
function strat_per_dem_snk_case(;
    cap = FixedProfile(6),
    strat_demand = StrategicProfile([60, 80]),
    per_dur = 4,
    per_min = PartitionProfile([0.2, 0.3, 0.1]),
    per_max = PartitionProfile([0.5, 0.6, 0.4]),
    penalty = Dict(:surplus => FixedProfile(2), :deficit => FixedProfile(100)),
    input = Dict(power => 1),
    data = ExtensionData[],
    kwargs...,
)
    snk = StratPeriodDemandSink(
        "strategic period demand",
        cap,
        strat_demand,
        per_dur,
        per_min,
        per_max,
        penalty,
        input,
        data,
    )
    return per_dem_case(snk; kwargs...)
end

function strat_per_dem_snk_model(; kwargs...)
    case, modeltype = strat_per_dem_snk_case(; kwargs...)
    m = create_model(case, modeltype)
    return m, case, modeltype
end

# Test that the fields of the period demand sinks are correctly checked
@testset "Check functions" begin
    # Set the global to true to suppress the error message
    EMB.TEST_ENV = true

    # - EMB.check_node(n::PeriodDemandSink, 𝒯::TimeStructure, ::EnergyModel, ::Bool)
    @testset "PeriodDemandSink" begin
        # Test that the capacity is non-negative in all strategic periods
        @test_throws AssertionError per_dem_snk_model(; cap = StrategicProfile([6, -6]))

        # Test that the values of the dictionary `input` are non-negative
        @test_throws AssertionError per_dem_snk_model(; input = Dict(power => -1))

        # Test that the keys `:surplus` and `:deficit` are required in the penalties
        penalty = Dict(:surplus => FixedProfile(2))
        @test_throws AssertionError per_dem_snk_model(; penalty)
        penalty = Dict(:deficit => FixedProfile(100))
        @test_throws AssertionError per_dem_snk_model(; penalty)

        # Test that the penalties can be indexed by a demand period
        penalty = Dict(:surplus => OperationalProfile([2]), :deficit => FixedProfile(100))
        @test_throws AssertionError per_dem_snk_model(; penalty)
        penalty = Dict(:surplus => FixedProfile(2), :deficit => OperationalProfile([100]))
        @test_throws AssertionError per_dem_snk_model(; penalty)

        # Test that the sum of the penalties is non-negative in all strategic periods
        penalty = Dict(:surplus => StrategicProfile([2, -200]), :deficit => FixedProfile(100))
        @test_throws AssertionError per_dem_snk_model(; penalty)

        # Test that the period duration can be indexed by a demand period
        @test_throws AssertionError per_dem_snk_model(; per_dur = OperationalProfile([4]))

        # Test that the period duration tiles the time structure
        @test_throws AssertionError per_dem_snk_model(; per_dur = 3)

        # Test that the period demand can be indexed by a demand period
        @test_throws AssertionError per_dem_snk_model(; per_dem = OperationalProfile([12]))

        # Test that the period demand is non-negative in all strategic periods
        @test_throws AssertionError per_dem_snk_model(; per_dem = StrategicProfile([12, -12]))
    end

    # - EMB.check_node(n::StratPeriodDemandSink, 𝒯::TimeStructure, ::EnergyModel, ::Bool)
    @testset "StratPeriodDemandSink" begin
        # Test that the capacity is non-negative in all strategic periods
        @test_throws AssertionError strat_per_dem_snk_model(; cap = StrategicProfile([6, -6]))

        # Test that the values of the dictionary `input` are non-negative
        @test_throws AssertionError strat_per_dem_snk_model(; input = Dict(power => -1))

        # Test that the keys `:surplus` and `:deficit` are required in the penalties
        penalty = Dict(:surplus => FixedProfile(2))
        @test_throws AssertionError strat_per_dem_snk_model(; penalty)
        penalty = Dict(:deficit => FixedProfile(100))
        @test_throws AssertionError strat_per_dem_snk_model(; penalty)

        # Test that the penalties can be indexed by a strategic period
        penalty = Dict(:surplus => RepresentativeProfile([2]), :deficit => FixedProfile(100))
        @test_throws AssertionError strat_per_dem_snk_model(; penalty)
        penalty = Dict(:surplus => FixedProfile(2), :deficit => RepresentativeProfile([100]))
        @test_throws AssertionError strat_per_dem_snk_model(; penalty)

        # Test that the sum of the penalties is non-negative in all strategic periods
        penalty = Dict(:surplus => StrategicProfile([2, -200]), :deficit => FixedProfile(100))
        @test_throws AssertionError strat_per_dem_snk_model(; penalty)

        # Test that the strategic demand can be indexed by a strategic period
        strat_demand = OperationalProfile([60])
        @test_throws AssertionError strat_per_dem_snk_model(; strat_demand)

        # Test that the strategic demand is non-negative in all strategic periods
        strat_demand = StrategicProfile([60, -80])
        @test_throws AssertionError strat_per_dem_snk_model(; strat_demand)

        # Test that a warning is logged if the capacity cannot satisfy the strategic demand
        # (small minimum demands avoid the warning on the demand periods)
        cap = FixedProfile(2)
        per_min = PartitionProfile([0.1, 0.1, 0.1])
        @test_logs (:warn, warn_capacity) strat_per_dem_snk_model(; cap, per_min)

        # Test that a warning is logged if the capacity cannot satisfy the minimum demand of
        # a demand period (20 in the second strategic period against 4 * 4 = 16), but not if
        # the capacity can be increased through investments
        cap = FixedProfile(4)
        per_min = PartitionProfile([0.2, 0.5, 0.1])
        @test_logs (:warn, warn_min_cap) strat_per_dem_snk_model(; cap, per_min)
        inv_data = SingleInvData(
            FixedProfile(400),
            FixedProfile(20),
            ContinuousInvestment(FixedProfile(0), FixedProfile(20)),
        )
        data = ExtensionData[inv_data]
        @test_logs min_level = Logging.Warn strat_per_dem_snk_model(;
            cap,
            per_min,
            data,
            modeltype = inv_modeltype,
        )

        # Test that the period duration can be indexed by a demand period
        @test_throws AssertionError strat_per_dem_snk_model(; per_dur = OperationalProfile([4]))

        # Test that the period duration tiles the time structure
        @test_throws AssertionError strat_per_dem_snk_model(; per_dur = 3)

        # Test that the minimum period demand can be indexed by a demand period and is in
        # the range [0, 1] in all demand periods
        @test_throws AssertionError strat_per_dem_snk_model(; per_min = OperationalProfile([0.2]))
        per_min = PartitionProfile([0.2, 0.3, -0.1])
        @test_throws AssertionError strat_per_dem_snk_model(; per_min)
        per_min = PartitionProfile([0.2, 0.3, 1.1])
        @test_throws AssertionError strat_per_dem_snk_model(; per_min)

        # Test that no warning on the minimum above the maximum demand is logged if the
        # minimum period demand is not in the range [0, 1]
        @test_logs min_level = Logging.Warn @test_throws AssertionError strat_per_dem_snk_model(; per_min)

        # Test that the maximum period demand can be indexed by a demand period and is in
        # the range [0, 1] in all demand periods
        @test_throws AssertionError strat_per_dem_snk_model(; per_max = OperationalProfile([0.5]))
        per_max = PartitionProfile([0.5, 0.6, -0.1])
        @test_throws AssertionError strat_per_dem_snk_model(; per_max)
        per_max = PartitionProfile([0.5, 0.6, 1.1])
        @test_throws AssertionError strat_per_dem_snk_model(; per_max)

        # Test that no warning on the minimum above the maximum demand is logged if the
        # maximum period demand is not in the range [0, 1]
        per_max = PartitionProfile([0.5, 0.6, -0.1])
        @test_logs min_level = Logging.Warn @test_throws AssertionError strat_per_dem_snk_model(; per_max)

        # Test that warnings are logged if the period limits guarantee penalties
        per_min = PartitionProfile([0.6, 0.6, 0.6])
        per_max = PartitionProfile([0.6, 0.6, 0.6])
        @test_logs (:warn, warn_min_sum) strat_per_dem_snk_model(; per_min, per_max)
        per_max = PartitionProfile([0.3, 0.3, 0.3])
        @test_logs (:warn, warn_max_sum) strat_per_dem_snk_model(; per_max)
        per_min = PartitionProfile([0.55, 0.3, 0.1])
        @test_logs (:warn, warn_min_above_max) strat_per_dem_snk_model(; per_min)

        # Test that the sums of the period limits are weighted with the probability of the
        # operational scenarios, which each cover the strategic period (limits that sum to
        # 0.6 in each scenario do not exceed 1)
        ops = SimpleTimes(8, 1)
        oscs = OperationalScenarios(2, [ops, ops], [0.5, 0.5])
        𝒯 = TwoLevel(1, 1, oscs; op_per_strat = 16.0)
        strat_demand = FixedProfile(60)
        per_min = PartitionProfile([0.3, 0.3])
        @test_logs min_level = Logging.Warn strat_per_dem_snk_model(; 𝒯, strat_demand, per_min)

        # Test that the weighting distinguishes unequal probabilities of the scenarios
        # (sums of 1.5 in the first and 0.1 in the second scenario give 0.8 and 1.36)
        per_min = ScenarioProfile([PartitionProfile([0.75, 0.75]), PartitionProfile([0.05, 0.05])])
        per_max = PartitionProfile([0.8, 0.8])
        @test_logs min_level = Logging.Warn strat_per_dem_snk_model(; 𝒯, strat_demand, per_min, per_max)
        oscs = OperationalScenarios(2, [ops, ops], [0.9, 0.1])
        𝒯 = TwoLevel(1, 1, oscs; op_per_strat = 16.0)
        @test_logs (:warn, warn_min_sum) strat_per_dem_snk_model(; 𝒯, strat_demand, per_min, per_max)

        # Test that the sums of the period limits run over the demand periods of all
        # representative periods of a strategic period (4 demand periods in total)
        reps = RepresentativePeriods(2, 16, [0.5, 0.5], [ops, ops])
        𝒯 = TwoLevel(1, 1, reps; op_per_strat = 16.0)
        per_min = PartitionProfile([0.3, 0.3])
        @test_logs (:warn, warn_min_sum) strat_per_dem_snk_model(; 𝒯, strat_demand, per_min)
        per_min = PartitionProfile([0.1, 0.1])
        per_max = PartitionProfile([0.2, 0.2])
        @test_logs (:warn, warn_max_sum) strat_per_dem_snk_model(; 𝒯, strat_demand, per_min, per_max)
        per_max = PartitionProfile([0.3, 0.3])
        @test_logs min_level = Logging.Warn strat_per_dem_snk_model(; 𝒯, strat_demand, per_min, per_max)
    end

    # Set the global to false to allow for error messages again
    EMB.TEST_ENV = false
end

# Test that the utility functions of the period demand sinks return the correct values
@testset "Utility functions" begin
    # Create the cases with the default profiles, bound to compare the profiles, extract
    # the nodes, and create a time structure for the indexed extraction functions with 3
    # demand periods of 4 h in each of the 2 strategic periods
    per_dem = StrategicProfile([PartitionProfile([12, 20, 30]), PartitionProfile([24, 12, 12])])
    strat_dem = StrategicProfile([60, 80])
    per_min = PartitionProfile([0.2, 0.3, 0.1])
    per_max = PartitionProfile([0.5, 0.6, 0.4])
    case_per_dem, = per_dem_snk_case(; per_dem)
    case_strat, = strat_per_dem_snk_case(; strat_demand = strat_dem, per_min, per_max)
    per_dem_snk = get_nodes(case_per_dem)[2]
    strat_per_dem_snk = get_nodes(case_strat)[2]
    𝒯 = TwoLevel(2, 1, SimpleTimes(12, 1))
    𝒯ᴵⁿᵛ = strategic_periods(𝒯)
    𝒯ᵖᵈ = EMF.periods(per_dem_snk, 𝒯)

    @testset "Identification functions" begin
        # Functions of EnergyModelsBase
        nodes = [per_dem_snk, strat_per_dem_snk]
        @test all(has_input(n) for n ∈ nodes)
        @test all(!has_output(n) for n ∈ nodes)
        @test all(has_capacity(n) for n ∈ nodes)
        @test all(has_opex(n) for n ∈ nodes)
        @test all(!has_emissions(n) for n ∈ nodes)
    end

    @testset "Extraction functions" begin
        """
            per_dem_extraction_test(n, 𝒯)

        Test the extraction functions that both period demand sinks share for the node `n`
        with the field values of the nodes above and the time structure `𝒯`.
        """
        function per_dem_extraction_test(n, 𝒯)
            𝒯ᵖᵈ = EMF.periods(n, 𝒯)

            # Functions of EnergyModelsBase
            @test capacity(n) == FixedProfile(6)
            @test all(capacity(n, t) == 6 for t ∈ 𝒯)
            @test inputs(n) == [power]
            @test inputs(n, power) == 1
            @test outputs(n) == Resource[]
            @test surplus_penalty(n) == FixedProfile(2)
            @test all(surplus_penalty(n, t_pd) == 2 for t_pd ∈ 𝒯ᵖᵈ)
            @test deficit_penalty(n) == FixedProfile(100)
            @test all(deficit_penalty(n, t_pd) == 100 for t_pd ∈ 𝒯ᵖᵈ)
            @test node_data(n) == ExtensionData[]

            # New functions of EnergyModelsFlex, including the layout of the demand
            # periods, which restart in each strategic period
            @test EMF.period_duration(n) == FixedProfile(4)
            @test all(EMF.period_duration(n, t_pd) == 4 for t_pd ∈ 𝒯ᵖᵈ)
            @test EMF.periods(n, 𝒯) == partition_duration(𝒯, FixedProfile(4))
            @test all(collect(𝒯ᵖᵈ[k]) == collect(𝒯)[(4k-3):(4k)] for k ∈ 1:6)
            @test EMF.number_of_periods(n, 𝒯) == 6
        end

        @testset "PeriodDemandSink" begin
            # Test the shared extraction functions
            n = per_dem_snk
            per_dem_extraction_test(n, 𝒯)

            # New functions of EnergyModelsFlex for the period demand
            @test EMF.period_demand(n) == per_dem
            @test all(EMF.period_demand(n, t_pd) == per_dem[t_pd] for t_pd ∈ 𝒯ᵖᵈ)
        end

        @testset "StratPeriodDemandSink" begin
            # Test the shared extraction functions and the penalties indexed by strategic
            # periods
            n = strat_per_dem_snk
            per_dem_extraction_test(n, 𝒯)
            @test all(surplus_penalty(n, t_inv) == 2 for t_inv ∈ 𝒯ᴵⁿᵛ)
            @test all(deficit_penalty(n, t_inv) == 100 for t_inv ∈ 𝒯ᴵⁿᵛ)

            # New functions of EnergyModelsFlex for the strategic demand and its limits
            @test EMF.strategic_demand(n) == strat_dem
            @test all(EMF.strategic_demand(n, t_inv) == strat_dem[t_inv] for t_inv ∈ 𝒯ᴵⁿᵛ)
            @test EMF.period_demand_min(n) == per_min
            @test all(EMF.period_demand_min(n, t_pd) == per_min[t_pd] for t_pd ∈ 𝒯ᵖᵈ)
            @test EMF.period_demand_max(n) == per_max
            @test all(EMF.period_demand_max(n, t_pd) == per_max[t_pd] for t_pd ∈ 𝒯ᵖᵈ)
        end
    end
end

# Test that all constructors of the period demand sinks result in the same node
@testset "Constructor methods" begin
    """
        same_node(n, n_ref, 𝒯ᵖᵈ)

    Return `true` if the nodes `n` and `n_ref` have the same field values. The profiles
    indexed by demand periods are compared through their values in the demand periods
    `𝒯ᵖᵈ`, as `PartitionProfile`s cannot be compared directly.
    """
    function same_node(n, n_ref, 𝒯ᵖᵈ)
        pd_fields = (:period_duration, :period_demand, :period_min, :period_max)
        fnames = fieldnames(typeof(n_ref))
        bool_fields = all(
            getproperty(n, field) == getproperty(n_ref, field)
        for field ∈ fnames if field ∉ pd_fields)
        bool_profiles = all(
            getproperty(n, field)[t_pd] == getproperty(n_ref, field)[t_pd]
        for field ∈ fnames for t_pd ∈ 𝒯ᵖᵈ if field ∈ pd_fields)
        return bool_fields && bool_profiles
    end

    # Create the time structure for the comparison of the demand period profiles
    𝒯 = TwoLevel(1, 1, SimpleTimes(12, 1))
    𝒯ᵖᵈ = partition_duration(𝒯, FixedProfile(4))
    penalty = Dict(:surplus => FixedProfile(2), :deficit => FixedProfile(100))
    input = Dict(power => 1)

    @testset "PeriodDemandSink" begin
        # Create the reference node through the inner constructor
        args_1 = ("period demand", FixedProfile(6))
        args_2 = (PartitionProfile([12, 20, 30]), penalty, input)
        n_ref = PeriodDemandSink(args_1..., FixedProfile(4), args_2..., ExtensionData[])

        # Test the constructors with a number, a vector, and a time profile as period
        # duration, with and without the field `data`
        nodes = [
            PeriodDemandSink(args_1..., 4, args_2...),
            PeriodDemandSink(args_1..., 4, args_2..., ExtensionData[]),
            PeriodDemandSink(args_1..., [4, 4, 4], args_2...),
            PeriodDemandSink(args_1..., FixedProfile(4), args_2...),
        ]
        for n ∈ nodes
            @test same_node(n, n_ref, 𝒯ᵖᵈ)
        end

        # Test the legacy constructors with the period duration as integer and the period
        # demand as vector in the previous positions, which log a warning
        for data ∈ [(), (ExtensionData[],)]
            n = @test_logs (:warn, r"discontinued") PeriodDemandSink(
                "period demand",
                4,
                [12, 20, 30],
                FixedProfile(6),
                penalty,
                input,
                data...,
            )
            @test same_node(n, n_ref, 𝒯ᵖᵈ)
        end
    end

    @testset "StratPeriodDemandSink" begin
        # Create the reference node through the inner constructor
        args_1 = ("strategic period demand", FixedProfile(6), FixedProfile(60))
        args_2 = (
            PartitionProfile([0.2, 0.3, 0.1]),
            PartitionProfile([0.5, 0.6, 0.4]),
            penalty,
            input,
        )
        n_ref = StratPeriodDemandSink(args_1..., FixedProfile(4), args_2..., ExtensionData[])

        # Test the constructors with a number, a vector, and a time profile as period
        # duration, with and without the field `data`
        nodes = [
            StratPeriodDemandSink(args_1..., 4, args_2...),
            StratPeriodDemandSink(args_1..., 4, args_2..., ExtensionData[]),
            StratPeriodDemandSink(args_1..., [4, 4, 4], args_2...),
            StratPeriodDemandSink(args_1..., FixedProfile(4), args_2...),
        ]
        for n ∈ nodes
            @test same_node(n, n_ref, 𝒯ᵖᵈ)
        end
    end
end

# Test that the constraints of the period demand sinks are correctly implemented
@testset "Constraint implementation" begin
    @testset "PeriodDemandSink" begin
        function per_dem_snk_standard_test(m, case)
            # Extract the individual elements
            n = get_nodes(case)[2]
            𝒯 = get_time_struct(case)
            𝒯ᴵⁿᵛ = strategic_periods(𝒯)
            𝒯ᵖᵈ = EMF.periods(n, 𝒯)

            # Reassign the values of the variables
            var_use = value.(m[:cap_use][n, :])
            var_surplus = value.(m[:demand_sink_surplus][n, :])
            var_deficit = value.(m[:demand_sink_deficit][n, :])

            # Test that the demand period variables are created for all demand periods
            # - EMB.variables_element(m, 𝒩ˢⁱⁿᵏ::Vector{<:AbstractPeriodDemandSink}, 𝒯::TimeStructure, ::EnergyModel)
            pd_vars = [:demand_sink_surplus, :demand_sink_deficit]
            @test all(length(m[var][n, :]) == length(𝒯ᵖᵈ) for var ∈ pd_vars)
            @test all(lower_bound(m[var][n, t_pd]) == 0 for t_pd ∈ 𝒯ᵖᵈ for var ∈ pd_vars)

            # Test that the operational deficit is the unused capacity and that the
            # operational surplus is fixed to 0
            # - EMB.constraints_capacity(m, n::AbstractPeriodDemandSink, 𝒯::TimeStructure, ::EnergyModel)
            @test all(
                isapprox(
                    var_use[t] + value(m[:sink_deficit][n, t]),
                    value(m[:cap_inst][n, t]);
                    atol = TEST_ATOL,
                )
            for t ∈ 𝒯)
            @test all(is_fixed(m[:sink_surplus][n, t]) for t ∈ 𝒯)
            @test all(value(m[:sink_surplus][n, t]) == 0 for t ∈ 𝒯)

            # Test that the demand is balanced within each demand period
            # - EMB.constraints_capacity(m, n::AbstractPeriodDemandSink, 𝒯::TimeStructure, ::EnergyModel)
            @test all(
                isapprox(
                    var_deficit[t_pd] + sum(var_use[t] * duration(t) for t ∈ t_pd),
                    var_surplus[t_pd] + EMF.period_demand(n, t_pd);
                    atol = TEST_ATOL,
                )
            for t_pd ∈ 𝒯ᵖᵈ)

            # Test that the variable OPEX penalizes the demand period surplus and deficit
            # scaled to the strategic period
            # - EMB.constraints_opex_var(m, n::AbstractPeriodDemandSink, 𝒯ᴵⁿᵛ, ::EnergyModel)
            pd_penalty(t_pd) =
                var_surplus[t_pd] * surplus_penalty(n, t_pd) +
                var_deficit[t_pd] * deficit_penalty(n, t_pd)
            @test all(
                isapprox(
                    value(m[:opex_var][n, t_inv]),
                    sum(
                        pd_penalty(t_pd) * scale_op_sp(t_inv, first(t_pd)) /
                        duration(first(t_pd))
                    for t_pd ∈ EMF.periods(n, t_inv));
                    atol = TEST_ATOL,
                )
            for t_inv ∈ 𝒯ᴵⁿᵛ)
        end

        # Create, optimize, and test the model through the standard tests
        per_dem_snk_optimize =
            (; kwargs...) ->
                element_optimize(per_dem_snk_model, per_dem_snk_standard_test; kwargs...)

        @testset "Base case" begin
            # Create and optimize the model with the default time structure
            m, case, modeltype = per_dem_snk_optimize()
            n = get_nodes(case)[2]
            𝒯 = get_time_struct(case)
            𝒯ᴵⁿᵛ = strategic_periods(𝒯)
            𝒯ᵖᵈ = EMF.periods(n, 𝒯)

            # Test the dispatch of the sink. The demand of each demand period is balanced in
            # energy and served in its cheapest operational periods
            # Sp1: The demand of 20 needs a rate of 4 in the 2 h period 4, the demand of 30
            #      exceeds the capacity of 4 h * 6 = 24
            # Sp2: The demand of 24 requires the full capacity
            # - EMB.constraints_capacity(m, n::AbstractPeriodDemandSink, 𝒯::TimeStructure, ::EnergyModel)
            @test EMF.number_of_periods(n, 𝒯) == 6
            exp_val = StrategicProfile([
                OperationalProfile([6, 6, 0, 4, 6, 6, 6, 6]),
                OperationalProfile([6, 6, 6, 0, 6, 6, 6, 0]),
            ])
            @test all(
                isapprox(value(m[:cap_use][n, t]), exp_val[t]; atol = TEST_ATOL)
            for t ∈ 𝒯)
            exp_val = StrategicProfile([
                OperationalProfile([0, 0, 6, 2, 0, 0, 0, 0]),
                OperationalProfile([0, 0, 0, 6, 0, 0, 0, 6]),
            ])
            @test all(
                isapprox(value(m[:sink_deficit][n, t]), exp_val[t]; atol = TEST_ATOL)
            for t ∈ 𝒯)
            @test all(
                isapprox(value(m[:demand_sink_surplus][n, t_pd]), 0; atol = TEST_ATOL)
            for t_pd ∈ 𝒯ᵖᵈ)
            exp_val = StrategicProfile([PartitionProfile([0, 0, 6]), PartitionProfile([0, 0, 0])])
            @test all(
                isapprox(value(m[:demand_sink_deficit][n, t_pd]), exp_val[t_pd]; atol = TEST_ATOL)
            for t_pd ∈ 𝒯ᵖᵈ)

            # Test that the deficit is penalized with the strategic scaling factor of 2,
            # not weighted by the duration of the first operational period
            # - EMB.constraints_opex_var(m, n::AbstractPeriodDemandSink, 𝒯ᴵⁿᵛ, ::EnergyModel)
            exp_val = StrategicProfile([6 * 100 * 2, 0])
            @test all(
                isapprox(value(m[:opex_var][n, t_inv]), exp_val[t_inv]; atol = TEST_ATOL)
            for t_inv ∈ 𝒯ᴵⁿᵛ)
        end

        @testset "Rewarded surplus" begin
            # Create and optimize the model with a reward for a surplus in the first demand
            # period, which is allowed as the sum of the penalties remains non-negative
            penalty = Dict(:surplus => PartitionProfile([-5, 0, 0]), :deficit => FixedProfile(100))
            m, case, modeltype = per_dem_snk_optimize(; penalty)
            n = get_nodes(case)[2]
            𝒯 = get_time_struct(case)
            𝒯ᴵⁿᵛ = strategic_periods(𝒯)
            𝒯ᵖᵈ = EMF.periods(n, 𝒯)

            # Test the surplus of the sink. The reward of 5 exceeds all prices of the first
            # demand period, so it uses the full capacity of 24
            # Sp1: Surplus of 24 - 12
            # Sp2: No surplus, as the demand is 24
            # - EMB.constraints_capacity(m, n::AbstractPeriodDemandSink, 𝒯::TimeStructure, ::EnergyModel)
            exp_val = StrategicProfile([PartitionProfile([12, 0, 0]), PartitionProfile([0, 0, 0])])
            @test all(
                isapprox(value(m[:demand_sink_surplus][n, t_pd]), exp_val[t_pd]; atol = TEST_ATOL)
            for t_pd ∈ 𝒯ᵖᵈ)

            # Test that the reward reduces the penalty of the deficit
            # - EMB.constraints_opex_var(m, n::AbstractPeriodDemandSink, 𝒯ᴵⁿᵛ, ::EnergyModel)
            exp_val = StrategicProfile([(12 * (-5) + 6 * 100) * 2, 0])
            @test all(
                isapprox(value(m[:opex_var][n, t_inv]), exp_val[t_inv]; atol = TEST_ATOL)
            for t_inv ∈ 𝒯ᴵⁿᵛ)
        end

        @testset "Operational scenarios and representative periods" begin
            # Create and optimize the model with 2 operational scenarios and 2
            # representative periods of 8 operational periods, in which the demands of the
            # 2 demand periods differ between the containers
            ops = SimpleTimes(8, 1)
            oscs = OperationalScenarios(2, [ops, ops], [0.3, 0.7])
            reps = RepresentativePeriods(2, 16, [0.3, 0.7], [ops, ops])
            for (𝒯, prof) ∈ [
                (TwoLevel(1, 1, oscs; op_per_strat = 16.0), ScenarioProfile),
                (TwoLevel(1, 1, reps; op_per_strat = 16.0), RepresentativeProfile),
            ]
                per_dem = prof([PartitionProfile([12, 30]), PartitionProfile([24, 12])])
                m, case, modeltype = per_dem_snk_optimize(; 𝒯, per_dem)
                n = get_nodes(case)[2]
                𝒯ᵖᵈ = EMF.periods(n, 𝒯)

                # Test the dispatch of the sink. The demand periods restart in each
                # container, so only the demand of 30 of the first container exceeds the
                # capacity of 24
                # - EMB.constraints_capacity(m, n::AbstractPeriodDemandSink, 𝒯::TimeStructure, ::EnergyModel)
                @test EMF.number_of_periods(n, 𝒯) == 4
                exp_val = prof([
                    OperationalProfile([6, 6, 0, 0, 6, 6, 6, 6]),
                    OperationalProfile([6, 6, 6, 6, 6, 6, 0, 0]),
                ])
                @test all(
                    isapprox(value(m[:cap_use][n, t]), exp_val[t]; atol = TEST_ATOL)
                for t ∈ 𝒯)
                exp_val = prof([PartitionProfile([0, 6]), PartitionProfile([0, 0])])
                @test all(
                    isapprox(
                        value(m[:demand_sink_deficit][n, t_pd]),
                        exp_val[t_pd];
                        atol = TEST_ATOL,
                    )
                for t_pd ∈ 𝒯ᵖᵈ)
            end
        end

        @testset "Investments" begin
            # Create and optimize the model with investments in the capacity of the sink;
            # one unit of capacity avoids a deficit of 4 (penalty 4 * 100 * 2 = 800) at a
            # capex of 100
            inv_data = SingleInvData(
                FixedProfile(100),
                FixedProfile(20),
                ContinuousInvestment(FixedProfile(0), FixedProfile(20)),
            )
            data = ExtensionData[inv_data]
            m, case, modeltype = per_dem_snk_optimize(; data, modeltype = inv_modeltype)
            n = get_nodes(case)[2]
            𝒯 = get_time_struct(case)
            𝒯ᴵⁿᵛ = strategic_periods(𝒯)

            # Test the investment of 6 / 4 = 1.5 units in sp1, which avoids the deficit. The
            # objective is the scaled cost of the source (2 * 296.5 in sp1, 2 * 163.5 in
            # sp2) plus the capex of 150
            # - EMB.constraints_capacity(m, n::AbstractPeriodDemandSink, 𝒯::TimeStructure, ::EnergyModel)
            exp_val = StrategicProfile([1.5, 0])
            @test all(
                isapprox(value(m[:cap_add][n, t_inv]), exp_val[t_inv]; atol = TEST_ATOL)
            for t_inv ∈ 𝒯ᴵⁿᵛ)
            @test all(isapprox(value(m[:cap_inst][n, t]), 7.5; atol = TEST_ATOL) for t ∈ 𝒯)
            exp_val = StrategicProfile([100 * 1.5, 0])
            @test all(
                isapprox(value(m[:cap_capex][n, t_inv]), exp_val[t_inv]; atol = TEST_ATOL)
            for t_inv ∈ 𝒯ᴵⁿᵛ)
            @test objective_value(m) ≈ -(593 + 327 + 150)
        end
    end

    @testset "StratPeriodDemandSink" begin
        function strat_per_dem_snk_standard_test(m, case)
            # Extract the individual elements
            n = get_nodes(case)[2]
            𝒯 = get_time_struct(case)
            𝒯ᴵⁿᵛ = strategic_periods(𝒯)
            𝒯ᵖᵈ = EMF.periods(n, 𝒯)

            # Reassign the values of the variables
            var_use = value.(m[:cap_use][n, :])
            var_surplus = value.(m[:demand_sink_surplus][n, :])
            var_deficit = value.(m[:demand_sink_deficit][n, :])
            var_surplus_strat = value.(m[:demand_sink_strat_surplus][n, :])
            var_deficit_strat = value.(m[:demand_sink_strat_deficit][n, :])

            # Test that the demand period variables are created for all demand periods
            # - EMB.variables_element(m, 𝒩ˢⁱⁿᵏ::Vector{<:AbstractPeriodDemandSink}, 𝒯::TimeStructure, ::EnergyModel)
            pd_vars = [:demand_sink_surplus, :demand_sink_deficit]
            @test all(length(m[var][n, :]) == length(𝒯ᵖᵈ) for var ∈ pd_vars)
            @test all(lower_bound(m[var][n, t_pd]) == 0 for t_pd ∈ 𝒯ᵖᵈ for var ∈ pd_vars)

            # Test that the strategic variables are created for all strategic periods
            # - EMB.variables_element(m, 𝒩ˢⁱⁿᵏ::Vector{<:StratPeriodDemandSink}, 𝒯::TimeStructure, ::EnergyModel)
            strat_vars = [:demand_sink_strat_surplus, :demand_sink_strat_deficit]
            @test all(length(m[var][n, :]) == length(𝒯ᴵⁿᵛ) for var ∈ strat_vars)
            @test all(
                lower_bound(m[var][n, t_inv]) == 0
            for t_inv ∈ 𝒯ᴵⁿᵛ for var ∈ strat_vars)

            # Test that the operational deficit is the unused capacity and that the
            # operational surplus is fixed to 0
            # - EMB.constraints_capacity(m, n::StratPeriodDemandSink, 𝒯::TimeStructure, ::EnergyModel)
            @test all(
                isapprox(
                    var_use[t] + value(m[:sink_deficit][n, t]),
                    value(m[:cap_inst][n, t]);
                    atol = TEST_ATOL,
                )
            for t ∈ 𝒯)
            @test all(is_fixed(m[:sink_surplus][n, t]) for t ∈ 𝒯)
            @test all(value(m[:sink_surplus][n, t]) == 0 for t ∈ 𝒯)

            # Test that the demand of each demand period is within the bounds given by the
            # fractions of the strategic demand scaled to the duration of the demand period
            # - EMB.constraints_capacity(m, n::StratPeriodDemandSink, 𝒯::TimeStructure, ::EnergyModel)
            pd_demand(t_pd) = sum(var_use[t] * duration(t) for t ∈ t_pd)
            pd_scale(t_inv, t_pd) =
                EMF.strategic_demand(n, t_inv) /
                (multiple(first(t_pd)) / duration_strat(t_inv))
            @test all(
                var_deficit[t_pd] + pd_demand(t_pd) ≳
                    EMF.period_demand_min(n, t_pd) * pd_scale(t_inv, t_pd)
            for t_inv ∈ 𝒯ᴵⁿᵛ for t_pd ∈ EMF.periods(n, t_inv))
            @test all(
                pd_demand(t_pd) ≲
                    var_surplus[t_pd] +
                    EMF.period_demand_max(n, t_pd) * pd_scale(t_inv, t_pd)
            for t_inv ∈ 𝒯ᴵⁿᵛ for t_pd ∈ EMF.periods(n, t_inv))

            # Test that the demand is balanced within each strategic period
            # - EMB.constraints_capacity(m, n::StratPeriodDemandSink, 𝒯::TimeStructure, ::EnergyModel)
            @test all(
                isapprox(
                    var_deficit_strat[t_inv] +
                        sum(var_use[t] * scale_op_sp(t_inv, t) for t ∈ t_inv),
                    var_surplus_strat[t_inv] + EMF.strategic_demand(n, t_inv);
                    atol = TEST_ATOL,
                )
            for t_inv ∈ 𝒯ᴵⁿᵛ)

            # Test that the variable OPEX penalizes the strategic surplus and deficit
            # directly and the demand period surplus and deficit scaled to the strategic
            # period
            # - EMB.constraints_opex_var(m, n::StratPeriodDemandSink, 𝒯ᴵⁿᵛ, ::EnergyModel)
            pd_penalty(t_pd) =
                var_surplus[t_pd] * surplus_penalty(n, t_pd) +
                var_deficit[t_pd] * deficit_penalty(n, t_pd)
            strat_penalty(t_inv) =
                var_surplus_strat[t_inv] * surplus_penalty(n, t_inv) +
                var_deficit_strat[t_inv] * deficit_penalty(n, t_inv)
            @test all(
                isapprox(
                    value(m[:opex_var][n, t_inv]),
                    strat_penalty(t_inv) + sum(
                        pd_penalty(t_pd) * scale_op_sp(t_inv, first(t_pd)) /
                        duration(first(t_pd))
                    for t_pd ∈ EMF.periods(n, t_inv));
                    atol = TEST_ATOL,
                )
            for t_inv ∈ 𝒯ᴵⁿᵛ)
        end

        # Create, optimize, and test the model through the standard tests
        strat_per_dem_snk_optimize =
            (; kwargs...) -> element_optimize(
                strat_per_dem_snk_model,
                strat_per_dem_snk_standard_test;
                kwargs...,
            )

        @testset "Base case" begin
            # Create and optimize the model with the default time structure
            m, case, modeltype = strat_per_dem_snk_optimize()
            n = get_nodes(case)[2]
            𝒯 = get_time_struct(case)
            𝒯ᴵⁿᵛ = strategic_periods(𝒯)
            𝒯ᵖᵈ = EMF.periods(n, 𝒯)

            # Test the dispatch of the sink. The energy usage of 30 (Sp1) and 40 (Sp2) is
            # served in the cheapest operational periods within the energy bounds of the
            # demand periods, so the 2 h periods deliver twice their rate
            # Sp1: Binding maximum of 15 (period 3) and minimum of 3 (period 7)
            # Sp2: Binding maximum of 20 (period 3) and minimum of 4 (period 7), remainder
            #      of 4 in period 4
            # - EMB.constraints_capacity(m, n::StratPeriodDemandSink, 𝒯::TimeStructure, ::EnergyModel)
            @test EMF.number_of_periods(n, 𝒯) == 6
            exp_val = StrategicProfile([
                OperationalProfile([6, 6, 1.5, 0, 6, 6, 1.5, 0]),
                OperationalProfile([6, 6, 4, 2, 6, 6, 2, 0]),
            ])
            @test all(
                isapprox(value(m[:cap_use][n, t]), exp_val[t]; atol = TEST_ATOL)
            for t ∈ 𝒯)
            exp_val = StrategicProfile([
                OperationalProfile([0, 0, 4.5, 6, 0, 0, 4.5, 6]),
                OperationalProfile([0, 0, 2, 4, 0, 0, 4, 6]),
            ])
            @test all(
                isapprox(value(m[:sink_deficit][n, t]), exp_val[t]; atol = TEST_ATOL)
            for t ∈ 𝒯)
            pd_vars = [:demand_sink_surplus, :demand_sink_deficit]
            @test all(
                isapprox(value(m[var][n, t_pd]), 0; atol = TEST_ATOL)
            for t_pd ∈ 𝒯ᵖᵈ for var ∈ pd_vars)
            strat_vars = [:demand_sink_strat_surplus, :demand_sink_strat_deficit]
            @test all(
                isapprox(value(m[var][n, t_inv]), 0; atol = TEST_ATOL)
            for t_inv ∈ 𝒯ᴵⁿᵛ for var ∈ strat_vars)

            # Test that no penalty is incurred
            # - EMB.constraints_opex_var(m, n::StratPeriodDemandSink, 𝒯ᴵⁿᵛ, ::EnergyModel)
            @test all(
                isapprox(value(m[:opex_var][n, t_inv]), 0; atol = TEST_ATOL)
            for t_inv ∈ 𝒯ᴵⁿᵛ)
        end

        @testset "Period deficit" begin
            # Create and optimize the model with a minimum fraction of the first demand
            # period that exceeds its capacity, for which a warning is logged in the checks
            per_min = PartitionProfile([0.9, 0.1, 0])
            per_max = PartitionProfile([0.9, 0.6, 0.4])
            m, case, modeltype =
                @test_logs (:warn, warn_min_cap) strat_per_dem_snk_optimize(; per_min, per_max)
            n = get_nodes(case)[2]
            𝒯 = get_time_struct(case)
            𝒯ᴵⁿᵛ = strategic_periods(𝒯)
            𝒯ᵖᵈ = EMF.periods(n, 𝒯)

            # Test the dispatch of the sink. The minimum of the first demand period, 27 in
            # Sp1 and 36 in Sp2, exceeds its capacity of 24, the remaining energy usage is
            # served in the cheapest operational periods of the second demand period
            # - EMB.constraints_capacity(m, n::StratPeriodDemandSink, 𝒯::TimeStructure, ::EnergyModel)
            exp_val = StrategicProfile([
                OperationalProfile([6, 6, 6, 0, 6, 0, 0, 0]),
                OperationalProfile([6, 6, 6, 2, 6, 6, 0, 0]),
            ])
            @test all(
                isapprox(value(m[:cap_use][n, t]), exp_val[t]; atol = TEST_ATOL)
            for t ∈ 𝒯)
            exp_val = StrategicProfile([PartitionProfile([3, 0, 0]), PartitionProfile([12, 0, 0])])
            @test all(
                isapprox(value(m[:demand_sink_deficit][n, t_pd]), exp_val[t_pd]; atol = TEST_ATOL)
            for t_pd ∈ 𝒯ᵖᵈ)

            # Test that the demand period deficits are penalized with the strategic scaling
            # factor of 2
            # - EMB.constraints_opex_var(m, n::StratPeriodDemandSink, 𝒯ᴵⁿᵛ, ::EnergyModel)
            exp_val = StrategicProfile([3 * 100 * 2, 12 * 100 * 2])
            @test all(
                isapprox(value(m[:opex_var][n, t_inv]), exp_val[t_inv]; atol = TEST_ATOL)
            for t_inv ∈ 𝒯ᴵⁿᵛ)
        end

        @testset "Period surplus" begin
            # Create and optimize the model with maximum fractions summing to less than 1,
            # for which a warning is logged in the checks
            per_max = PartitionProfile([0.3, 0.3, 0.3])
            m, case, modeltype =
                @test_logs (:warn, warn_max_sum) strat_per_dem_snk_optimize(; per_max)
            n = get_nodes(case)[2]
            𝒯 = get_time_struct(case)
            𝒯ᴵⁿᵛ = strategic_periods(𝒯)
            𝒯ᵖᵈ = EMF.periods(n, 𝒯)

            # Test the dispatch of the sink. The maxima sum to 90 % of the energy usage. A
            # surplus at a price of at most 4 plus the penalty of 2 is cheaper than the
            # strategic deficit and than the third demand period above its minimum (price 7)
            # - EMB.constraints_capacity(m, n::StratPeriodDemandSink, 𝒯::TimeStructure, ::EnergyModel)
            exp_val = StrategicProfile([
                OperationalProfile([6, 6, 1.5, 0, 6, 6, 1.5, 0]),
                OperationalProfile([6, 6, 6, 0, 6, 6, 2, 0]),
            ])
            @test all(
                isapprox(value(m[:cap_use][n, t]), exp_val[t]; atol = TEST_ATOL)
            for t ∈ 𝒯)
            exp_val = StrategicProfile([PartitionProfile([6, 3, 0]), PartitionProfile([12, 0, 0])])
            @test all(
                isapprox(value(m[:demand_sink_surplus][n, t_pd]), exp_val[t_pd]; atol = TEST_ATOL)
            for t_pd ∈ 𝒯ᵖᵈ)

            # Test that the demand period surpluses are penalized with the strategic
            # scaling factor of 2
            # - EMB.constraints_opex_var(m, n::StratPeriodDemandSink, 𝒯ᴵⁿᵛ, ::EnergyModel)
            exp_val = StrategicProfile([9 * 2 * 2, 12 * 2 * 2])
            @test all(
                isapprox(value(m[:opex_var][n, t_inv]), exp_val[t_inv]; atol = TEST_ATOL)
            for t_inv ∈ 𝒯ᴵⁿᵛ)
        end

        @testset "Strategic deficit" begin
            # Create and optimize the model with a strategic demand above the scaled
            # capacity of 12 h * 6 * 2 = 144, for which a warning is logged in the checks
            strat_demand = FixedProfile(150)
            m, case, modeltype =
                @test_logs (:warn, warn_capacity) strat_per_dem_snk_optimize(; strat_demand)
            n = get_nodes(case)[2]
            𝒯 = get_time_struct(case)
            𝒯ᴵⁿᵛ = strategic_periods(𝒯)

            # Test the dispatch of the sink. The full capacity leaves a strategic deficit of
            # 150 - 144 and is within the bounds of 15-37.5, 22.5-45, and 7.5-30
            # - EMB.constraints_capacity(m, n::StratPeriodDemandSink, 𝒯::TimeStructure, ::EnergyModel)
            @test all(isapprox(value(m[:cap_use][n, t]), 6; atol = TEST_ATOL) for t ∈ 𝒯)
            @test all(
                isapprox(value(m[:demand_sink_strat_deficit][n, t_inv]), 6; atol = TEST_ATOL)
            for t_inv ∈ 𝒯ᴵⁿᵛ)

            # Test that the strategic deficit is penalized without scaling
            # - EMB.constraints_opex_var(m, n::StratPeriodDemandSink, 𝒯ᴵⁿᵛ, ::EnergyModel)
            @test all(
                isapprox(value(m[:opex_var][n, t_inv]), 6 * 100; atol = TEST_ATOL)
            for t_inv ∈ 𝒯ᴵⁿᵛ)
        end

        @testset "Operational scenarios and representative periods" begin
            # Create and optimize the model with 2 operational scenarios of probability
            # 0.25 and 0.75 and 2 representative periods of share 0.25 and 0.75, each of 8
            # operational periods, in which the last 2 operational periods are more
            # expensive in the first scenario
            ops = SimpleTimes(8, 1)
            oscs = OperationalScenarios(2, [ops, ops], [0.25, 0.75])
            reps = RepresentativePeriods(2, 16, [0.25, 0.75], [ops, ops])
            price = ScenarioProfile([
                OperationalProfile([1, 2, 4, 5, 1, 3, 8, 9]),
                OperationalProfile([1, 2, 4, 5, 1, 3, 5, 7]),
            ])
            strat_demand = FixedProfile(60)
            per_min = PartitionProfile([0.2, 0.3])
            per_max = PartitionProfile([0.5, 0.6])
            exp_val_oscs = ScenarioProfile([
                OperationalProfile([6, 6, 3, 0, 6, 6, 0, 0]),
                OperationalProfile([6, 6, 3, 0, 6, 6, 4, 0]),
            ])
            exp_val_reps = RepresentativeProfile([
                OperationalProfile([6, 6, 6, 6, 6, 6, 6, 6]),
                OperationalProfile([6, 6, 0, 0, 6, 6, 0, 0]),
            ])
            for (𝒯, kwargs, exp_val, warn_min) ∈ [
                (TwoLevel(1, 1, oscs; op_per_strat = 16.0), (; price), exp_val_oscs, false),
                (TwoLevel(1, 1, reps; op_per_strat = 16.0), NamedTuple(), exp_val_reps, true),
            ]
                optimize = () ->
                    strat_per_dem_snk_optimize(; 𝒯, kwargs..., strat_demand, per_min, per_max)
                if warn_min
                    m, case, modeltype = @test_logs (:warn, warn_min_cap) optimize()
                else
                    m, case, modeltype = @test_logs min_level = Logging.Warn optimize()
                end
                n = get_nodes(case)[2]

                # Test the dispatch of the sink. A demand period is bounded by its fraction
                # of the strategic demand, scaled to the strategic period by `multiple`
                # Osc: Each scenario represents the whole strategic period, so it satisfies
                #      the bounds of 6-15 and 9-18 on its own, independent of the
                #      probability, while the balance holds in expectation. The second
                #      scenario serves the remainder with period 7 (price 5), cheaper than
                #      period 3 above its maximum (4 plus penalty 2): 0.25 * 27 + 0.75 * 31
                # Rp:  The representative periods are parts of the strategic period, so the
                #      bounds add up: 24-60 and 36-72 in the first (`multiple` of 0.5), 8-20
                #      and 12-24 in the second (1.5), with minima that sum to the strategic
                #      demand of 60. The first uses its full capacity and has a deficit of
                #      12 in its second demand period, the second serves the remainder of 24
                #      in its cheapest periods. The check warns of this deficit as the minimum
                #      of 36 exceeds the capacity of 6 * 4 = 24 within the demand period
                # - EMB.constraints_capacity(m, n::StratPeriodDemandSink, 𝒯::TimeStructure, ::EnergyModel)
                @test all(
                    isapprox(value(m[:cap_use][n, t]), exp_val[t]; atol = TEST_ATOL)
                for t ∈ 𝒯)
            end
        end

        @testset "Investments" begin
            # Create and optimize the model with investments in the capacity of the sink
            # and a strategic demand above the scaled capacity, for which the check does not
            # warn as the capacity can be increased. One unit of capacity avoids a strategic
            # deficit of 12 h * 2 = 24 (penalty 2400 per strategic period) at a capex of
            # 400, while shifting energy from the expensive period 8 saves less than the capex
            inv_data = SingleInvData(
                FixedProfile(400),
                FixedProfile(20),
                ContinuousInvestment(FixedProfile(0), FixedProfile(20)),
            )
            data = ExtensionData[inv_data]
            strat_demand = FixedProfile(150)
            m, case, modeltype = strat_per_dem_snk_optimize(;
                strat_demand,
                data,
                modeltype = inv_modeltype,
            )
            n = get_nodes(case)[2]
            𝒯 = get_time_struct(case)
            𝒯ᴵⁿᵛ = strategic_periods(𝒯)

            # Test the investment of 6 / 24 = 0.25 units in sp1, which avoids the deficit at
            # full utilization. The objective is the scaled cost of the source (2 * 6.25 *
            # 55 per strategic period, 55 being the duration-weighted sum of the prices)
            # plus the capex of 100
            # - EMB.constraints_capacity(m, n::StratPeriodDemandSink, 𝒯::TimeStructure, ::EnergyModel)
            exp_val = StrategicProfile([0.25, 0])
            @test all(
                isapprox(value(m[:cap_add][n, t_inv]), exp_val[t_inv]; atol = TEST_ATOL)
            for t_inv ∈ 𝒯ᴵⁿᵛ)
            @test all(isapprox(value(m[:cap_inst][n, t]), 6.25; atol = TEST_ATOL) for t ∈ 𝒯)
            exp_val = StrategicProfile([400 * 0.25, 0])
            @test all(
                isapprox(value(m[:cap_capex][n, t_inv]), exp_val[t_inv]; atol = TEST_ATOL)
            for t_inv ∈ 𝒯ᴵⁿᵛ)
            @test objective_value(m) ≈ -(2 * 687.5 + 100)
        end
    end
end

# Test that the period demand sinks are read from and written to input files
@testset "Input processing" begin
    @testset "PeriodDemandSink" begin
        @testset "Reading" begin
            per_dem = PartitionProfile([12, 20, 30])
            case, modeltype = per_dem_snk_case(; per_dem)
            𝒯 = get_time_struct(case)
            case_data = EMInp.CaseData(𝒯, get_products(case), modeltype)

            # Test that the node is created from the input data with the period demand
            # given as dictionary
            # - EMInp.create_single_node(node_type::Type{PeriodDemandSink}, id, node_data::Dict, case_data::AbstractCaseData, storyline::AbstractStoryline, modeltype::EnergyModel)
            node_data = Dict(
                "type" => "PeriodDemandSink",
                "capacity" => 6,
                "period_duration" => 4,
                "period_demand" => Dict("type" => "partition", "values" => [12, 20, 30]),
                "penalty_surplus" => 2,
                "penalty_deficit" => 100,
                "input" => Dict("Power" => 1),
            )
            node_type = EMInp.NODE_MAP[node_data["type"]]
            args = (node_data, case_data, BaseStoryline(), modeltype)
            n = EMInp.create_single_node(node_type, "period demand", args...)
            n_ref = get_nodes(case)[2]
            @test typeof(n) == typeof(n_ref)
            @test all(
                getproperty(n, f) == getproperty(n_ref, f)
            for f ∈ fieldnames(typeof(n)) if f ≠ :period_demand)
            @test typeof(EMF.period_demand(n)) == typeof(per_dem)
            @test all(
                EMF.period_demand(n, t_pd) == EMF.period_demand(n_ref, t_pd)
            for t_pd ∈ EMF.periods(n_ref, 𝒯))
        end

        @testset "Writing" begin
            # Test that the node is written to input files and read again with the period
            # duration as `StrategicProfile`
            # - EMInp.add_additional_fields!(map::OrderedDict{String,Any}, ::PeriodDemandSink)
            per_dur =
                StrategicProfile([PartitionProfile([4, 4, 4]), PartitionProfile([4, 8])])
            case, modeltype = per_dem_snk_case(; per_dur)
            𝒯 = get_time_struct(case)
            dir_write = mktempdir()
            create_input_files(
                case,
                modeltype,
                dir_write;
                casename = "case_per_dem",
                profile_threshold = 3,
            )
            case_inp, _ =
                setup_case(dir_write, OperationalModel, 𝒯, BaseCase("case_per_dem"))
            n = only(filter(n -> n.id == "period demand", get_nodes(case_inp)))
            n_ref = get_nodes(case)[2]
            𝒯ᵖᵈ = EMF.periods(n_ref, 𝒯)
            @test typeof(n) == typeof(n_ref)
            @test capacity(n) == capacity(n_ref)
            @test typeof(EMF.period_duration(n)) == typeof(EMF.period_duration(n_ref))
            @test all(
                EMF.period_duration(n, t_pd) == EMF.period_duration(n_ref, t_pd)
            for t_pd ∈ 𝒯ᵖᵈ)
            @test typeof(EMF.period_demand(n)) == typeof(EMF.period_demand(n_ref))
            @test all(
                EMF.period_demand(n, t_pd) == EMF.period_demand(n_ref, t_pd)
            for t_pd ∈ 𝒯ᵖᵈ)
            @test surplus_penalty(n) == surplus_penalty(n_ref)
            @test deficit_penalty(n) == deficit_penalty(n_ref)
            @test inputs(n) == [power]
            @test inputs(n, power) == 1
            @test isempty(node_data(n))
        end
    end

    @testset "StratPeriodDemandSink" begin
        @testset "Reading" begin
            case, modeltype = strat_per_dem_snk_case()
            𝒯 = get_time_struct(case)
            case_data = EMInp.CaseData(𝒯, get_products(case), modeltype)

            # Test that the node is created from the input data with the strategic demand as
            # `StrategicProfile` and the period fields as `PartitionProfile`s
            # - EMInp.create_single_node(node_type::Type{StratPeriodDemandSink}, id, node_data::Dict, case_data::AbstractCaseData, storyline::AbstractStoryline, modeltype::EnergyModel)
            node_data = Dict(
                "type" => "StratPeriodDemandSink",
                "capacity" => 6,
                "demand_strategic" => [60, 80],
                "period_duration" => 4,
                "period_demand_minimum" =>
                    Dict("type" => "partition", "values" => [0.2, 0.3, 0.1]),
                "period_demand_maximum" =>
                    Dict("type" => "partition", "values" => [0.5, 0.6, 0.4]),
                "penalty_surplus" => 2,
                "penalty_deficit" => 100,
                "input" => Dict("Power" => 1),
            )
            node_type = EMInp.NODE_MAP[node_data["type"]]
            args = (node_data, case_data, BaseStoryline(), modeltype)
            n = EMInp.create_single_node(node_type, "strategic period demand", args...)
            n_ref = get_nodes(case)[2]
            𝒯ᵖᵈ = EMF.periods(n_ref, 𝒯)
            fields_prof = [:strat_demand, :period_min, :period_max]
            @test typeof(n) == typeof(n_ref)
            @test all(
                getproperty(n, f) == getproperty(n_ref, f)
            for f ∈ fieldnames(typeof(n)) if f ∉ fields_prof)
            @test all(
                typeof(getproperty(n, f)) == typeof(getproperty(n_ref, f))
            for f ∈ fields_prof)
            @test all(
                EMF.strategic_demand(n, t_inv) == EMF.strategic_demand(n_ref, t_inv)
            for t_inv ∈ strategic_periods(𝒯))
            @test all(
                EMF.period_demand_min(n, t_pd) == EMF.period_demand_min(n_ref, t_pd)
            for t_pd ∈ 𝒯ᵖᵈ)
            @test all(
                EMF.period_demand_max(n, t_pd) == EMF.period_demand_max(n_ref, t_pd)
            for t_pd ∈ 𝒯ᵖᵈ)
        end

        @testset "Writing" begin
            # Test that the node is written to input files and read again
            # - EMInp.add_additional_fields!(map::OrderedDict{String,Any}, ::StratPeriodDemandSink)
            case, modeltype = strat_per_dem_snk_case()
            𝒯 = get_time_struct(case)
            dir_write = mktempdir()
            create_input_files(case, modeltype, dir_write; casename = "case_strat_per_dem")
            case_inp, _ =
                setup_case(dir_write, OperationalModel, 𝒯, BaseCase("case_strat_per_dem"))
            n = only(filter(n -> n.id == "strategic period demand", get_nodes(case_inp)))
            n_ref = get_nodes(case)[2]
            𝒯ᵖᵈ = EMF.periods(n_ref, 𝒯)
            @test typeof(n) == typeof(n_ref)
            @test capacity(n) == capacity(n_ref)
            @test typeof(EMF.strategic_demand(n)) == typeof(EMF.strategic_demand(n_ref))
            @test all(
                EMF.strategic_demand(n, t_inv) == EMF.strategic_demand(n_ref, t_inv)
            for t_inv ∈ strategic_periods(𝒯))
            @test EMF.period_duration(n) == EMF.period_duration(n_ref)
            @test typeof(EMF.period_demand_min(n)) == typeof(EMF.period_demand_min(n_ref))
            @test all(
                EMF.period_demand_min(n, t_pd) == EMF.period_demand_min(n_ref, t_pd)
            for t_pd ∈ 𝒯ᵖᵈ)
            @test typeof(EMF.period_demand_max(n)) == typeof(EMF.period_demand_max(n_ref))
            @test all(
                EMF.period_demand_max(n, t_pd) == EMF.period_demand_max(n_ref, t_pd)
            for t_pd ∈ 𝒯ᵖᵈ)
            @test surplus_penalty(n) == surplus_penalty(n_ref)
            @test deficit_penalty(n) == deficit_penalty(n_ref)
            @test inputs(n) == [power]
            @test inputs(n, power) == 1
            @test isempty(node_data(n))
        end
    end
end

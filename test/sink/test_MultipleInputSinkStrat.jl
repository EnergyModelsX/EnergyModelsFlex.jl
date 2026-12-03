# Declare all resources of the case
ng = ResourceCarrier("NG", 0.2)
h2 = ResourceCarrier("H₂", 0.0)
co2 = ResourceEmit("CO₂", 1.0)

# Declare the tested types of `AbstractMultipleInputSinkStrat`
snk_types = [ContinuousMultipleInputSinkStrat, BinaryMultipleInputSinkStrat]

"""
    mul_in_strat_case(; kwargs...)

Create the `Case` and `modeltype` for the tests of the `AbstractMultipleInputSinkStrat`
nodes. The demand of the node can be satisfied by natural gas or hydrogen, where 1.25 units
of hydrogen are required for one unit of demand. Hydrogen hence costs 7.5 per unit of demand
in the first and 3.75 in the second strategic period, while natural gas costs 4 in the
operational periods 1, 2, and 5 and 10 in the operational periods 3 and 4 of the first and
11 in the second strategic period. The hydrogen source is limited to 5, that is half of
the demand, while the natural gas source can satisfy the demand. The deficit penalty of 12
exceeds all fuel prices.

A second node with natural gas as single input is included if `input_2` is specified.
"""
function mul_in_strat_case(;
    snk_type = ContinuousMultipleInputSinkStrat,
    𝒯 = TwoLevel(2, 1, SimpleTimes([1, 1, 2, 2, 2]); op_per_strat = 8.0),
    cap = FixedProfile(8),
    input = Dict(ng => 1, h2 => 1.25),
    input_2 = nothing,
    data = ExtensionData[],
    modeltype = OperationalModel(
        Dict(co2 => FixedProfile(100)),
        Dict(co2 => FixedProfile(0)),
        co2,
    ),
)
    # Define the different resources
    𝒫 = [ng, h2, co2]

    # Create the nodes
    penalty = Dict(:surplus => FixedProfile(4), :deficit => FixedProfile(12))
    𝒩 = [
        RefSource(
            "NG source",
            FixedProfile(10),
            StrategicProfile([OperationalProfile([4, 4, 10, 10, 4]), FixedProfile(11)]),
            FixedProfile(0),
            Dict(ng => 1),
        ),
        RefSource(
            "H₂ source",
            FixedProfile(5),
            StrategicProfile([6, 3]),
            FixedProfile(0),
            Dict(h2 => 1),
        ),
        snk_type("sink", cap, penalty, input, data),
    ]

    # Connect the nodes
    ℒ = [
        Direct("NG source-sink", 𝒩[1], 𝒩[3]),
        Direct("H₂ source-sink", 𝒩[2], 𝒩[3]),
    ]

    # Add the second sink, if required
    if !isnothing(input_2)
        push!(𝒩, snk_type("sink 2", cap, penalty, input_2, ExtensionData[]))
        push!(ℒ, Direct("NG source-sink 2", 𝒩[1], 𝒩[4]))
    end

    # Input data structure
    case = Case(𝒯, 𝒫, [𝒩, ℒ])

    return case, modeltype
end

function mul_in_strat_model(; kwargs...)
    case, modeltype = mul_in_strat_case(; kwargs...)
    m = create_model(case, modeltype)
    return m, case, modeltype
end

# Test that the fields of the `AbstractMultipleInputSinkStrat` nodes are correctly checked
# - EMB.check_node(n::AbstractMultipleInputSinkStrat, 𝒯::TimeStructure, modeltype::EnergyModel, check_timeprofiles::Bool)
@testset "Check functions" begin
    # Set the global to true to suppress the error message
    EMB.TEST_ENV = true

    # Create the investment data and model for testing the rejection of investment data
    inv_data = SingleInvData(
        FixedProfile(10),
        FixedProfile(20),
        ContinuousInvestment(FixedProfile(0), FixedProfile(20)),
    )
    inv_modeltype = InvestmentModel(
        Dict(co2 => FixedProfile(100)),
        Dict(co2 => FixedProfile(0)),
        co2,
        0.0,
    )

    # Test that the default checks are called through a negative capacity for both types
    for snk_type ∈ snk_types
        @test_throws AssertionError mul_in_strat_model(; snk_type, cap = FixedProfile(-8))
    end

    # Test that the conversion factors of the dictionary `input` are positive
    @test_throws AssertionError mul_in_strat_model(; input = Dict(ng => 1, h2 => 0))

    # Test that investment data is rejected
    data = ExtensionData[inv_data]
    @test_throws AssertionError mul_in_strat_model(; data, modeltype = inv_modeltype)

    # Set the global to false to allow for error messages again
    EMB.TEST_ENV = false
end

# Test that the utility functions of the `AbstractMultipleInputSinkStrat` nodes return the
# correct values
@testset "Utility functions" begin
    # Create the nodes and a time structure for the indexed extraction functions
    𝒯 = TwoLevel(2, 1, SimpleTimes(5, 1))
    nodes = [
        snk_type(
            "sink",
            FixedProfile(8),
            Dict(:surplus => FixedProfile(4), :deficit => FixedProfile(12)),
            Dict(ng => 1, h2 => 1.25),
            ExtensionData[],
        ) for snk_type ∈ snk_types
    ]

    @testset "Identification functions" begin
        # Functions of EnergyModelsBase
        @test all(has_input(n) for n ∈ nodes)
        @test all(!has_output(n) for n ∈ nodes)
        @test all(has_capacity(n) for n ∈ nodes)
        @test all(has_opex(n) for n ∈ nodes)
        @test all(!has_emissions(n) for n ∈ nodes)
    end

    @testset "Extraction functions" begin
        @testset "$(nameof(typeof(n)))" for n ∈ nodes
            # Functions of EnergyModelsBase
            @test capacity(n) == FixedProfile(8)
            @test all(capacity(n, t) == 8 for t ∈ 𝒯)
            @test issetequal(inputs(n), [ng, h2])
            @test inputs(n, ng) == 1
            @test inputs(n, h2) == 1.25
            @test outputs(n) == Resource[]
            @test surplus_penalty(n) == FixedProfile(4)
            @test all(surplus_penalty(n, t) == 4 for t ∈ 𝒯)
            @test deficit_penalty(n) == FixedProfile(12)
            @test all(deficit_penalty(n, t) == 12 for t ∈ 𝒯)
            @test node_data(n) == ExtensionData[]
        end
    end
end

# Test that all constructors of the `AbstractMultipleInputSinkStrat` nodes result in the
# same node
@testset "Constructor methods" begin
    args = (
        "sink",
        FixedProfile(8),
        Dict(:surplus => FixedProfile(4), :deficit => FixedProfile(12)),
        Dict(ng => 1, h2 => 1.25),
    )

    # Create the reference node through the inner constructor and test the constructor
    # without the field `data` for both types
    for snk_type ∈ snk_types
        fnames = fieldnames(snk_type)
        n_ref = snk_type(args..., ExtensionData[])
        n_def = snk_type(args...)
        @test all(getproperty(n_def, field) == getproperty(n_ref, field) for field ∈ fnames)
    end
end

# Test that the constraints of the `AbstractMultipleInputSinkStrat` nodes are correctly
# implemented
@testset "Constraint implementation" begin
    function mul_in_strat_standard_test(m, case)
        # Extract the individual elements
        n = get_nodes(case)[3]
        𝒯 = get_time_struct(case)
        𝒯ᴵⁿᵛ = strategic_periods(𝒯)
        𝒫ⁱⁿ = inputs(n)

        # Reassign the values of the variables
        var_frac = value.(m[:input_frac_strat][n, :, :])
        var_in = value.(m[:flow_in][n, :, :])
        var_surplus = value.(m[:sink_surplus_p][n, :, :])
        var_deficit = value.(m[:sink_deficit_p][n, :, :])

        # Test that the variables are declared for the input resources with the correct
        # bounds
        # - EMB.variables_element(m, 𝒩::Vector{<:AbstractMultipleInputSinkStrat}, 𝒯::TimeStructure, ::EnergyModel)
        @test all(
            haskey(m[:input_frac_strat], (n, t_inv, p)) &&
            lower_bound(m[:input_frac_strat][n, t_inv, p]) == 0 &&
            upper_bound(m[:input_frac_strat][n, t_inv, p]) == 1
        for t_inv ∈ 𝒯ᴵⁿᵛ, p ∈ 𝒫ⁱⁿ)
        @test all(
            haskey(m[:sink_surplus_p], (n, t, p)) &&
            lower_bound(m[:sink_surplus_p][n, t, p]) == 0
        for t ∈ 𝒯, p ∈ 𝒫ⁱⁿ)
        @test all(
            haskey(m[:sink_deficit_p], (n, t, p)) &&
            lower_bound(m[:sink_deficit_p][n, t, p]) == 0
        for t ∈ 𝒯, p ∈ 𝒫ⁱⁿ)

        # Test that the input fractions are binary only for a `BinaryMultipleInputSinkStrat`
        # - EMB.variables_element(m, 𝒩::Vector{BinaryMultipleInputSinkStrat}, 𝒯::TimeStructure, ::EnergyModel)
        is_bin = isa(n, BinaryMultipleInputSinkStrat)
        @test all(
            is_binary(m[:input_frac_strat][n, t_inv, p]) == is_bin
        for t_inv ∈ 𝒯ᴵⁿᵛ, p ∈ 𝒫ⁱⁿ)

        # Test that the converted inflows sum to the capacity usage
        # - EMB.constraints_flow_in(m, n::AbstractMultipleInputSinkStrat, 𝒯::TimeStructure, ::EnergyModel)
        @test all(
            isapprox(
                sum(var_in[t, p] / inputs(n, p) for p ∈ 𝒫ⁱⁿ),
                value(m[:cap_use][n, t]);
                atol = TEST_ATOL,
            )
        for t ∈ 𝒯)

        # Test that the converted inflow of each resource corresponds to its fraction of
        # the capacity, adjusted by the surplus and deficit of the resource
        # - EMB.constraints_flow_in(m, n::AbstractMultipleInputSinkStrat, 𝒯::TimeStructure, ::EnergyModel)
        @test all(
            isapprox(
                var_in[t, p] / inputs(n, p) + var_deficit[t, p],
                capacity(n, t) * var_frac[t_inv, p] + var_surplus[t, p];
                atol = TEST_ATOL,
            )
        for t_inv ∈ 𝒯ᴵⁿᵛ for t ∈ t_inv, p ∈ 𝒫ⁱⁿ)

        # Test that the input fractions sum to 1
        # - EMB.constraints_flow_in(m, n::AbstractMultipleInputSinkStrat, 𝒯::TimeStructure, ::EnergyModel)
        @test all(
            isapprox(sum(var_frac[t_inv, p] for p ∈ 𝒫ⁱⁿ), 1; atol = TEST_ATOL)
        for t_inv ∈ 𝒯ᴵⁿᵛ)

        # Test that the surplus and deficit of the resources sum to the surplus and deficit
        # of the node
        # - EMB.constraints_flow_in(m, n::AbstractMultipleInputSinkStrat, 𝒯::TimeStructure, ::EnergyModel)
        @test all(
            isapprox(
                sum(var_surplus[t, p] for p ∈ 𝒫ⁱⁿ),
                value(m[:sink_surplus][n, t]);
                atol = TEST_ATOL,
            )
        for t ∈ 𝒯)
        @test all(
            isapprox(
                sum(var_deficit[t, p] for p ∈ 𝒫ⁱⁿ),
                value(m[:sink_deficit][n, t]);
                atol = TEST_ATOL,
            )
        for t ∈ 𝒯)

        # Test that the installed capacity is fixed to the capacity
        # - EMB.constraints_capacity(m, n::AbstractMultipleInputSinkStrat, 𝒯::TimeStructure, modeltype::EnergyModel)
        @test all(is_fixed(m[:cap_inst][n, t]) for t ∈ 𝒯)
        @test all(value(m[:cap_inst][n, t]) == capacity(n, t) for t ∈ 𝒯)
    end

    # Create, optimize, and test the model through the standard tests
    mul_in_strat_optimize =
        (; kwargs...) ->
            element_optimize(mul_in_strat_model, mul_in_strat_standard_test; kwargs...)

    # Declare the expected values of the base case for both types
    # Continuous: Hydrogen limited to half the demand in sp2, natural gas covers the rest
    # Binary: A single fuel in each strategic period, hydrogen with a deficit in sp2
    exp_frac = Dict(
        ContinuousMultipleInputSinkStrat =>
            Dict(ng => StrategicProfile([1, 0.5]), h2 => StrategicProfile([0, 0.5])),
        BinaryMultipleInputSinkStrat =>
            Dict(ng => StrategicProfile([1, 0]), h2 => StrategicProfile([0, 1])),
    )
    exp_in = Dict(
        ContinuousMultipleInputSinkStrat =>
            Dict(ng => StrategicProfile([8, 4]), h2 => StrategicProfile([0, 5])),
        BinaryMultipleInputSinkStrat =>
            Dict(ng => StrategicProfile([8, 0]), h2 => StrategicProfile([0, 5])),
    )
    exp_deficit = Dict(
        ContinuousMultipleInputSinkStrat =>
            Dict(ng => StrategicProfile([0, 0]), h2 => StrategicProfile([0, 0])),
        BinaryMultipleInputSinkStrat =>
            Dict(ng => StrategicProfile([0, 0]), h2 => StrategicProfile([0, 4])),
    )

    @testset "Base case - $(nameof(snk_type))" for snk_type ∈ snk_types
        # Create and optimize the model
        m, case, modeltype = mul_in_strat_optimize(; snk_type)
        n = get_nodes(case)[3]
        𝒯 = get_time_struct(case)
        𝒯ᴵⁿᵛ = strategic_periods(𝒯)

        # Test that the input fractions follow the average fuel costs of a strategic
        # period and the fuel supply
        # Sp1: Natural gas (7 on average) is cheaper than hydrogen (7.5), although not
        #      in periods 3 and 4 (10)
        # Sp2: Hydrogen (3.75) is cheapest, but limited to half the demand, and natural
        #      gas (11) is cheaper than a deficit (12); a binary choice of a single fuel
        #      takes hydrogen with a deficit for half the demand
        # - EMB.constraints_flow_in(m, n::AbstractMultipleInputSinkStrat, 𝒯::TimeStructure, ::EnergyModel)
        @test all(
            isapprox(
                value(m[:input_frac_strat][n, t_inv, p]),
                exp_frac[snk_type][p][t_inv];
                atol = TEST_ATOL,
            )
        for t_inv ∈ 𝒯ᴵⁿᵛ, p ∈ inputs(n))

        # Test that the inflows correspond to the fractions in all operational periods
        # - EMB.constraints_flow_in(m, n::AbstractMultipleInputSinkStrat, 𝒯::TimeStructure, ::EnergyModel)
        @test all(
            isapprox(value(m[:flow_in][n, t, p]), exp_in[snk_type][p][t]; atol = TEST_ATOL)
        for t ∈ 𝒯, p ∈ inputs(n))

        # Test the hydrogen deficit
        # Sp2: Only for the binary choice, as the hydrogen source supplies half of the demand
        # - EMB.constraints_flow_in(m, n::AbstractMultipleInputSinkStrat, 𝒯::TimeStructure, ::EnergyModel)
        @test all(
            isapprox(
                value(m[:sink_deficit_p][n, t, p]),
                exp_deficit[snk_type][p][t];
                atol = TEST_ATOL,
            )
        for t ∈ 𝒯, p ∈ inputs(n))
    end

    @testset "Sparse variable axes - $(nameof(snk_type))" for snk_type ∈ snk_types
        # Create the model with a second sink that has natural gas as single input
        m, case, = mul_in_strat_model(; snk_type, input_2 = Dict(ng => 1))
        snk_2 = get_nodes(case)[4]
        𝒯 = get_time_struct(case)
        t_inv = first(strategic_periods(𝒯))
        t = first(𝒯)

        # Test that the variables of the second sink are only declared for its input
        # - EMB.variables_element(m, 𝒩::Vector{<:AbstractMultipleInputSinkStrat}, 𝒯::TimeStructure, ::EnergyModel)
        exp_val = Dict(ng => true, h2 => false)
        @test all(
            haskey(m[:input_frac_strat], (snk_2, t_inv, p)) == exp_val[p]
        for p ∈ [ng, h2])
        @test all(haskey(m[:sink_surplus_p], (snk_2, t, p)) == exp_val[p] for p ∈ [ng, h2])
        @test all(haskey(m[:sink_deficit_p], (snk_2, t, p)) == exp_val[p] for p ∈ [ng, h2])
    end
end

# Test that the `AbstractMultipleInputSinkStrat` nodes are read from and written to input
# files
@testset "Input processing" begin
    @testset "Reading - $(nameof(snk_type))" for snk_type ∈ snk_types
        case, modeltype = mul_in_strat_case(; snk_type)
        case_data = EMInp.CaseData(get_time_struct(case), get_products(case), modeltype)

        # Test that the node is created from the input data without a warning through the
        # method for a `Sink`
        # - EMInp.create_single_node(node_type::Type{<:Sink}, id, node_data::Dict, case_data::AbstractCaseData, storyline::AbstractStoryline, modeltype::EnergyModel)
        # - EMInp._warn_type(::Type{BinaryMultipleInputSinkStrat}, ::Type{RefSink}, ::Any)
        # - EMInp._warn_type(::Type{ContinuousMultipleInputSinkStrat}, ::Type{RefSink}, ::Any)
        node_data = Dict(
            "type" => string(nameof(snk_type)),
            "capacity" => 8,
            "penalty_surplus" => 4,
            "penalty_deficit" => 12,
            "input" => Dict("NG" => 1, "H₂" => 1.25),
        )
        node_type = EMInp.NODE_MAP[node_data["type"]]
        args = (node_data, case_data, BaseStoryline(), modeltype)
        n = @test_logs EMInp.create_single_node(node_type, "sink", args...)
        n_ref = get_nodes(case)[3]
        @test typeof(n) == typeof(n_ref)
        @test all(getproperty(n, f) == getproperty(n_ref, f) for f ∈ fieldnames(typeof(n)))
    end

    @testset "Writing - $(nameof(snk_type))" for snk_type ∈ snk_types
        # Test that the node is written to input files and read again
        # - EMInp.input_map(node::Sink)
        case, modeltype = mul_in_strat_case(; snk_type)
        𝒯 = get_time_struct(case)
        dir = mktempdir()
        create_input_files(case, modeltype, dir; casename = "case_mul_in_strat")
        case_inp, _ = setup_case(dir, OperationalModel, 𝒯, BaseCase("case_mul_in_strat"))
        n = only(filter(n -> n.id == "sink", get_nodes(case_inp)))
        n_ref = get_nodes(case)[3]
        @test typeof(n) == typeof(n_ref)
        @test capacity(n) == capacity(n_ref)
        @test surplus_penalty(n) == surplus_penalty(n_ref)
        @test deficit_penalty(n) == deficit_penalty(n_ref)
        @test issetequal(inputs(n), [ng, h2])
        @test inputs(n, ng) == 1
        @test inputs(n, h2) == 1.25
        @test isempty(node_data(n))
    end
end

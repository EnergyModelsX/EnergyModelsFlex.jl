# Declare all resources of the case
ng = ResourceCarrier("NG", 0.2)
h2 = ResourceCarrier("H₂", 0.0)
co2 = ResourceEmit("CO₂", 1.0)

"""
    mul_in_snk_case(; kwargs...)

Create the `Case` and `modeltype` for the `MultipleInputSink` tests. The demand of the node
can be satisfied by natural gas or hydrogen, where 1.25 units of hydrogen are required for
one unit of demand. Hydrogen hence costs 7.5 per unit of demand in the first and 3.75 in
the second strategic period, while natural gas costs 5 in the operational periods 1, 2,
and 5 and 10 in the operational periods 3 and 4. The natural gas source is limited to 6
and the hydrogen source to 5 (4 units of demand), so that the cheaper fuel saturates and
the other fuel serves the remaining demand. The demand of 12 in operational period 3
exceeds the combined supply, resulting in a deficit.
"""
function mul_in_snk_case(;
    𝒯 = TwoLevel(2, 1, SimpleTimes([1, 1, 2, 2, 2]); op_per_strat = 8.0),
    cap = OperationalProfile([8, 6, 12, 4, 8]),
    input = Dict(ng => 1, h2 => 1.25),
    modeltype = OperationalModel(
        Dict(co2 => FixedProfile(100)),
        Dict(co2 => FixedProfile(0)),
        co2,
    ),
)
    # Define the different resources
    𝒫 = [ng, h2, co2]

    # Create the nodes
    𝒩 = [
        RefSource(
            "NG source",
            FixedProfile(6),
            OperationalProfile([5, 5, 10, 10, 5]),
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
        MultipleInputSink(
            "sink",
            cap,
            Dict(:surplus => FixedProfile(4), :deficit => FixedProfile(100)),
            input,
            ExtensionData[],
        ),
    ]

    # Connect the nodes
    ℒ = [
        Direct("NG source-sink", 𝒩[1], 𝒩[3]),
        Direct("H₂ source-sink", 𝒩[2], 𝒩[3]),
    ]

    # Input data structure
    case = Case(𝒯, 𝒫, [𝒩, ℒ])

    return case, modeltype
end

function mul_in_snk_model(; kwargs...)
    case, modeltype = mul_in_snk_case(; kwargs...)
    m = create_model(case, modeltype)
    return m, case, modeltype
end

# Test that the fields of a `MultipleInputSink` are correctly checked
# - EMB.check_node_default(n::Sink, 𝒯::TimeStructure, modeltype::EnergyModel, check_timeprofiles::Bool)
@testset "Check functions" begin
    # Set the global to true to suppress the error message
    EMB.TEST_ENV = true

    # Test that the default checks are called through a negative capacity
    @test_throws AssertionError mul_in_snk_model(; cap = FixedProfile(-8))

    # FIXME: A conversion factor of 0 passes the default checks, as these only require
    #        non-negative values, and the model creation fails in JuMP when
    #        `constraints_flow_in` divides by the conversion factor. Replace by
    #        `@test_throws AssertionError` once the check is implemented
    @test_throws ErrorException mul_in_snk_model(; input = Dict(ng => 1, h2 => 0))

    # Set the global to false to allow for error messages again
    EMB.TEST_ENV = false
end

# Test that the utility functions of a `MultipleInputSink` return the correct values
@testset "Utility functions" begin
    # Create the node and a time structure for the indexed extraction functions
    𝒯 = TwoLevel(2, 1, SimpleTimes(5, 1))
    sink = MultipleInputSink(
        "sink",
        FixedProfile(8),
        Dict(:surplus => FixedProfile(4), :deficit => FixedProfile(100)),
        Dict(ng => 1, h2 => 1.25),
        ExtensionData[],
    )

    @testset "Identification functions" begin
        # Functions of EnergyModelsBase
        @test has_input(sink)
        @test !has_output(sink)
        @test has_capacity(sink)
        @test has_opex(sink)
        @test !has_emissions(sink)
    end

    @testset "Extraction functions" begin
        # Functions of EnergyModelsBase
        @test capacity(sink) == FixedProfile(8)
        @test all(capacity(sink, t) == 8 for t ∈ 𝒯)
        @test issetequal(inputs(sink), [ng, h2])
        @test inputs(sink, ng) == 1
        @test inputs(sink, h2) == 1.25
        @test outputs(sink) == Resource[]
        @test surplus_penalty(sink) == FixedProfile(4)
        @test all(surplus_penalty(sink, t) == 4 for t ∈ 𝒯)
        @test deficit_penalty(sink) == FixedProfile(100)
        @test all(deficit_penalty(sink, t) == 100 for t ∈ 𝒯)
        @test node_data(sink) == ExtensionData[]
    end
end

# Test that all constructors of a `MultipleInputSink` result in the same node
@testset "Constructor methods" begin
    args = (
        "sink",
        FixedProfile(8),
        Dict(:surplus => FixedProfile(4), :deficit => FixedProfile(100)),
        Dict(ng => 1, h2 => 1.25),
    )
    fnames = fieldnames(MultipleInputSink)

    # Create the reference node through the inner constructor and test the constructor
    # without the field `data`
    n_ref = MultipleInputSink(args..., ExtensionData[])
    n_def = MultipleInputSink(args...)
    @test all(getproperty(n_def, field) == getproperty(n_ref, field) for field ∈ fnames)
end

# Test that the constraints of a `MultipleInputSink` are correctly implemented
@testset "Constraint implementation" begin
    function mul_in_snk_standard_test(m, case)
        # Extract the individual elements
        n = get_nodes(case)[3]
        𝒯 = get_time_struct(case)

        # Test that the converted inflows sum to the capacity usage
        # - EMB.constraints_flow_in(m, n::MultipleInputSink, 𝒯::TimeStructure, ::EnergyModel)
        @test all(
            isapprox(
                sum(value(m[:flow_in][n, t, p]) / inputs(n, p) for p ∈ inputs(n)),
                value(m[:cap_use][n, t]);
                atol = TEST_ATOL,
            )
        for t ∈ 𝒯)
    end

    # Create, optimize, and test the model through the standard tests
    mul_in_snk_optimize =
        (; kwargs...) ->
            element_optimize(mul_in_snk_model, mul_in_snk_standard_test; kwargs...)

    @testset "Base case" begin
        # Create and optimize the model
        m, case, modeltype = mul_in_snk_optimize()
        n = get_nodes(case)[3]
        𝒯 = get_time_struct(case)

        # Test that the fuels follow the merit order of each operational period up to the
        # supply limits (natural gas 6, hydrogen 5, i.e. 4 units of demand)
        # Sp1: Natural gas (5) before hydrogen (7.5), except in periods 3 and 4 (10)
        # Sp2: Hydrogen (3.75) before natural gas (5 or 10)
        # - EMB.constraints_flow_in(m, n::MultipleInputSink, 𝒯::TimeStructure, ::EnergyModel)
        exp_val = Dict(
            ng => StrategicProfile([
                OperationalProfile([6, 6, 6, 0, 6]),
                OperationalProfile([4, 2, 6, 0, 4]),
            ]),
            h2 => StrategicProfile([
                OperationalProfile([2.5, 0, 5, 5, 2.5]),
                OperationalProfile([5, 5, 5, 5, 5]),
            ]),
        )
        @test all(
            isapprox(value(m[:flow_in][n, t, p]), exp_val[p][t]; atol = TEST_ATOL)
        for t ∈ 𝒯, p ∈ inputs(n))
    end
end

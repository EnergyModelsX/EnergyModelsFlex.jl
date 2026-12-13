# Declare all resources of the case
ng = ResourceCarrier("NG", 0.2)
prod1 = ResourceCarrier("Product 1", 0.0)
prod2 = ResourceCarrier("Product 2", 0.0)
co2 = ResourceEmit("CO₂", 1.0)

"""
    flex_out_case(; kwargs...)

Create the `Case` and `modeltype` for the `FlexibleOutput` tests. A natural gas source
supplies the node, which delivers two products to sinks with individual demands. The second
product requires twice the capacity per unit. In the first strategic period, its deficit
penalty is sufficiently high to prioritize it when the capacity is insufficient for both
demands, although less of it can be produced. In the second strategic period, its deficit
penalty is higher than the one of the first product per unit of product, but lower per
unit of capacity, so that the first product is prioritized. If CO₂ is included in the
dictionary `output`, a third sink receives the captured CO₂.
"""
function flex_out_case(;
    𝒯 = TwoLevel(2, 1, SimpleTimes([1, 1, 2, 2, 1]); op_per_strat = 7.0),
    cap = FixedProfile(10),
    output = Dict(prod1 => 1, prod2 => 0.5),
    data = ExtensionData[],
    modeltype = OperationalModel(
        Dict(co2 => FixedProfile(1e3)),
        Dict(co2 => FixedProfile(0)),
        co2,
    ),
)
    # Define the different resources
    𝒫 = [ng, prod1, prod2, co2]

    # Create the nodes
    𝒩 = [
        RefSource(
            "NG source",
            FixedProfile(100),
            FixedProfile(10),
            FixedProfile(0),
            Dict(ng => 1),
        ),
        FlexibleOutput(
            "factory",
            cap,
            FixedProfile(1),
            FixedProfile(0),
            Dict(ng => 1),
            output,
            data,
        ),
        RefSink(
            "product 1 demand",
            OperationalProfile([4, 8, 12, 0, 6]),
            Dict(:surplus => FixedProfile(1e3), :deficit => FixedProfile(1e3)),
            Dict(prod1 => 1),
        ),
        RefSink(
            "product 2 demand",
            OperationalProfile([2, 1, 0, 5, 4]),
            Dict(:surplus => FixedProfile(1e3), :deficit => StrategicProfile([2500, 1500])),
            Dict(prod2 => 1),
        ),
    ]

    # Connect the nodes
    ℒ = [
        Direct("NG source-factory", 𝒩[1], 𝒩[2]),
        Direct("factory-product 1 demand", 𝒩[2], 𝒩[3]),
        Direct("factory-product 2 demand", 𝒩[2], 𝒩[4]),
    ]

    # Add a sink for the captured CO₂, if CO₂ is an output of the node
    if co2 ∈ keys(output)
        push!(
            𝒩,
            RefSink(
                "CO₂ sink",
                FixedProfile(0),
                Dict(:surplus => FixedProfile(0), :deficit => FixedProfile(0)),
                Dict(co2 => 1),
            ),
        )
        push!(ℒ, Direct("factory-CO₂ sink", 𝒩[2], 𝒩[5]))
    end

    # Input data structure
    case = Case(𝒯, 𝒫, [𝒩, ℒ])

    return case, modeltype
end

function flex_out_model(; kwargs...)
    case, modeltype = flex_out_case(; kwargs...)
    m = create_model(case, modeltype)
    return m, case, modeltype
end

# Test that the fields of a `FlexibleOutput` node are correctly checked
# - EMB.check_node(n::FlexibleOutput, 𝒯::TimeStructure, modeltype::EnergyModel, check_timeprofiles::Bool)
@testset "Check functions" begin
    # Set the global to true to suppress the error message
    EMB.TEST_ENV = true

    # Test that the values of the dictionary `output` are positive
    @test_throws AssertionError flex_out_model(; output = Dict(prod1 => 0, prod2 => 2))

    # Test that the default checks are called through a negative capacity
    @test_throws AssertionError flex_out_model(; cap = FixedProfile(-10))

    # Test that CO₂ in the dictionary `output` can have a conversion factor of 0
    output = Dict(prod1 => 1, prod2 => 0.5, co2 => 0)
    data = ExtensionData[CaptureEnergyEmissions(0.9)]
    @test isa(flex_out_model(; output, data)[1], Model)

    # Set the global to false to allow for error messages again
    EMB.TEST_ENV = false
end

# Test that the utility functions of a `FlexibleOutput` node return the correct values
@testset "Utility functions" begin
    # Create the node and a time structure for the indexed extraction functions
    𝒯 = TwoLevel(2, 1, SimpleTimes(5, 1))
    factory = FlexibleOutput(
        "factory",
        FixedProfile(10),
        FixedProfile(1),
        FixedProfile(2),
        Dict(ng => 1),
        Dict(prod1 => 1, prod2 => 0.5),
        ExtensionData[EmissionsEnergy()],
    )

    @testset "Identification functions" begin
        # Functions of EnergyModelsBase
        @test has_input(factory)
        @test has_output(factory)
        @test has_capacity(factory)
        @test has_opex(factory)
        @test has_emissions(factory)
    end

    @testset "Extraction functions" begin
        # Functions of EnergyModelsBase
        @test capacity(factory) == FixedProfile(10)
        @test all(capacity(factory, t) == 10 for t ∈ 𝒯)
        @test opex_var(factory) == FixedProfile(1)
        @test all(opex_var(factory, t) == 1 for t ∈ 𝒯)
        @test opex_fixed(factory) == FixedProfile(2)
        @test all(opex_fixed(factory, t_inv) == 2 for t_inv ∈ strategic_periods(𝒯))
        @test inputs(factory) == [ng]
        @test inputs(factory, ng) == 1
        @test issetequal(outputs(factory), [prod1, prod2])
        @test outputs(factory, prod1) == 1
        @test outputs(factory, prod2) == 0.5
        @test node_data(factory) == ExtensionData[EmissionsEnergy()]
    end
end

# Test that all constructors of a `FlexibleOutput` node result in the same node
@testset "Constructor methods" begin
    args = (
        "factory",
        FixedProfile(10),
        FixedProfile(1),
        FixedProfile(2),
        Dict(ng => 1),
        Dict(prod1 => 1, prod2 => 0.5),
    )
    fnames = fieldnames(FlexibleOutput)

    # Create the reference node through the inner constructor and test the constructor
    # without the field `data`
    n_ref = FlexibleOutput(args..., ExtensionData[])
    n_def = FlexibleOutput(args...)
    @test all(getproperty(n_def, field) == getproperty(n_ref, field) for field ∈ fnames)
end

# Test that the constraints of a `FlexibleOutput` node are correctly implemented
@testset "Constraint implementation" begin
    function flex_out_standard_test(m, case)
        # Extract the individual elements
        n = get_nodes(case)[2]
        𝒯 = get_time_struct(case)
        𝒫ᵒᵘᵗ = EMB.res_not(outputs(n), co2)

        # Test that the capacity usage is given by the sum of the outlet flows scaled with
        # the conversion factors, excluding CO₂
        # - EMB.constraints_flow_out(m, n::FlexibleOutput, 𝒯::TimeStructure, modeltype::EnergyModel)
        @test all(
            isapprox(
                sum(value(m[:flow_out][n, t, p]) / outputs(n, p) for p ∈ 𝒫ᵒᵘᵗ),
                value(m[:cap_use][n, t]);
                atol = TEST_ATOL,
            )
        for t ∈ 𝒯)
    end

    # Create, optimize, and test the model through the standard tests
    flex_out_optimize =
        (; kwargs...) ->
            element_optimize(flex_out_model, flex_out_standard_test; kwargs...)

    @testset "Base case" begin
        # Create and optimize the model
        m, case, modeltype = flex_out_optimize()
        n = get_nodes(case)[2]
        𝒩ˢⁱⁿᵏ = get_nodes(case)[3:4]
        𝒯 = get_time_struct(case)

        # Test the outlet flows and the capacity usage. The capacity of 10 is insufficient
        # in periods 3 and 5, and period 5 prioritizes the higher deficit cost per unit of
        # capacity
        # Sp1: Product 2 (2500 × 0.5 = 1250 compared to 1000)
        # Sp2: Product 1 (1500 × 0.5 = 750 compared to 1000)
        # - EMB.constraints_flow_out(m, n::FlexibleOutput, 𝒯::TimeStructure, modeltype::EnergyModel)
        exp_val = Dict(
            prod1 => StrategicProfile([
                OperationalProfile([4, 8, 10, 0, 2]),
                OperationalProfile([4, 8, 10, 0, 6]),
            ]),
            prod2 => StrategicProfile([
                OperationalProfile([2, 1, 0, 5, 4]),
                OperationalProfile([2, 1, 0, 5, 2]),
            ]),
        )
        @test all(
            isapprox(value(m[:flow_out][n, t, p]), exp_val[p][t]; atol = TEST_ATOL)
        for t ∈ 𝒯, p ∈ [prod1, prod2])
        exp_val = OperationalProfile([8, 10, 10, 10, 10])
        @test all(
            isapprox(value(m[:cap_use][n, t]), exp_val[t]; atol = TEST_ATOL)
        for t ∈ 𝒯)

        # Test the resulting deficits of the products not prioritized in periods 3 and 5
        # - EMB.constraints_flow_out(m, n::FlexibleOutput, 𝒯::TimeStructure, modeltype::EnergyModel)
        exp_val = Dict(
            𝒩ˢⁱⁿᵏ[1] => StrategicProfile([
                OperationalProfile([0, 0, 2, 0, 4]),
                OperationalProfile([0, 0, 2, 0, 0]),
            ]),
            𝒩ˢⁱⁿᵏ[2] => StrategicProfile([
                OperationalProfile([0, 0, 0, 0, 0]),
                OperationalProfile([0, 0, 0, 0, 2]),
            ]),
        )
        @test all(
            isapprox(value(m[:sink_deficit][n_snk, t]), exp_val[n_snk][t]; atol = TEST_ATOL)
        for t ∈ 𝒯, n_snk ∈ 𝒩ˢⁱⁿᵏ)
    end
end

# Test that a `FlexibleOutput` is read from and written to input files
@testset "Input processing" begin
    @testset "Reading" begin
        case, modeltype = flex_out_case()
        𝒯 = get_time_struct(case)
        case_data = EMInp.CaseData(𝒯, get_products(case), modeltype)

        # Test that the node is created from the input data without a warning through the
        # method for a `NetworkNode`
        # - EMInp.create_single_node(node_type::Type{<:NetworkNode}, id, node_data::Dict, case_data::AbstractCaseData, storyline::AbstractStoryline, modeltype::EnergyModel)
        # - EMInp._warn_type(::Type{FlexibleOutput}, ::Type{RefNetworkNode}, ::Any)
        node_data = Dict(
            "type" => "FlexibleOutput",
            "capacity" => 10,
            "OPEX_variable" => 1,
            "OPEX_fixed" => 0,
            "input" => Dict("NG" => 1),
            "output" => Dict("Product 1" => 1, "Product 2" => 0.5),
        )
        node_type = EMInp.NODE_MAP[node_data["type"]]
        args = (node_data, case_data, BaseStoryline(), modeltype)
        n = @test_logs EMInp.create_single_node(node_type, "factory", args...)
        n_ref = get_nodes(case)[2]
        @test typeof(n) == typeof(n_ref)
        @test all(getproperty(n, f) == getproperty(n_ref, f) for f ∈ fieldnames(typeof(n)))
    end

    @testset "Writing" begin
        # Test that the node is written to input files and read again
        # - EMInp.input_map(node::EMB.Node)
        case, modeltype = flex_out_case()
        𝒯 = get_time_struct(case)
        dir = mktempdir()
        create_input_files(case, modeltype, dir; casename = "case_flex_out")
        case_inp, _ = setup_case(dir, OperationalModel, 𝒯, BaseCase("case_flex_out"))
        n = only(filter(n -> n.id == "factory", get_nodes(case_inp)))
        n_ref = get_nodes(case)[2]
        @test typeof(n) == typeof(n_ref)
        @test capacity(n) == capacity(n_ref)
        @test opex_var(n) == opex_var(n_ref)
        @test opex_fixed(n) == opex_fixed(n_ref)
        @test inputs(n) == [ng]
        @test inputs(n, ng) == 1
        @test issetequal(outputs(n), [prod1, prod2])
        @test outputs(n, prod1) == 1
        @test outputs(n, prod2) == 0.5
        @test isempty(node_data(n))
    end
end

# Declare all resources of the case
power = ResourceCarrier("Power", 0.0)
co2 = ResourceEmit("CO₂", 1.0)

"""
    inflex_src_case(; kwargs...)

Create the `Case` and `modeltype` for the `InflexibleSource` tests. The node supplies a
sink whose demand varies between the operational periods, while the capacity of the node
is both above and below the demand. As the node always produces at its installed capacity,
the sink experiences both a surplus and a deficit.
"""
function inflex_src_case(;
    𝒯 = TwoLevel(2, 1, SimpleTimes([1, 1, 2, 2, 2]); op_per_strat = 8.0),
    cap = StrategicProfile([
        OperationalProfile([8, 5, 7, 11, 6]),
        OperationalProfile([6, 3, 5, 9, 5]),
    ]),
    data = ExtensionData[],
    modeltype = OperationalModel(
        Dict(co2 => FixedProfile(100)),
        Dict(co2 => FixedProfile(0)),
        co2,
    ),
)
    # Define the different resources
    𝒫 = [power, co2]

    # Create the nodes
    𝒩 = [
        InflexibleSource(
            "source",
            cap,
            FixedProfile(2),
            FixedProfile(10),
            Dict(power => 1),
            data,
        ),
        RefSink(
            "power demand",
            OperationalProfile([6, 8, 10, 6, 8]),
            Dict(:surplus => FixedProfile(4), :deficit => FixedProfile(10)),
            Dict(power => 1),
        ),
    ]

    # Connect the nodes
    ℒ = [Direct("source-power demand", 𝒩[1], 𝒩[2])]

    # Input data structure
    case = Case(𝒯, 𝒫, [𝒩, ℒ])

    return case, modeltype
end

function inflex_src_model(; kwargs...)
    case, modeltype = inflex_src_case(; kwargs...)
    m = create_model(case, modeltype)
    return m, case, modeltype
end

# Test that the fields of an `InflexibleSource` are correctly checked
# - EMB.check_node_default(n::Source, 𝒯::TimeStructure, modeltype::EnergyModel, check_timeprofiles::Bool)
@testset "Check functions" begin
    # Set the global to true to suppress the error message
    EMB.TEST_ENV = true

    # Test that the default checks are called through a negative capacity
    @test_throws AssertionError inflex_src_model(; cap = FixedProfile(-8))

    # Set the global to false to allow for error messages again
    EMB.TEST_ENV = false
end

# Test that the utility functions of an `InflexibleSource` return the correct values
@testset "Utility functions" begin
    # Create the node and a time structure for the indexed extraction functions
    𝒯 = TwoLevel(2, 1, SimpleTimes(5, 1))
    source = InflexibleSource(
        "source",
        FixedProfile(8),
        FixedProfile(2),
        FixedProfile(10),
        Dict(power => 1),
        ExtensionData[],
    )

    @testset "Identification functions" begin
        # Functions of EnergyModelsBase
        @test !has_input(source)
        @test has_output(source)
        @test has_capacity(source)
        @test has_opex(source)
        @test !has_emissions(source)
    end

    @testset "Extraction functions" begin
        # Functions of EnergyModelsBase
        @test capacity(source) == FixedProfile(8)
        @test all(capacity(source, t) == 8 for t ∈ 𝒯)
        @test opex_var(source) == FixedProfile(2)
        @test all(opex_var(source, t) == 2 for t ∈ 𝒯)
        @test opex_fixed(source) == FixedProfile(10)
        @test all(opex_fixed(source, t_inv) == 10 for t_inv ∈ strategic_periods(𝒯))
        @test inputs(source) == Resource[]
        @test outputs(source) == [power]
        @test outputs(source, power) == 1
        @test node_data(source) == ExtensionData[]
    end
end

# Test that all constructors of an `InflexibleSource` result in the same node
@testset "Constructor methods" begin
    args = ("source", FixedProfile(8), FixedProfile(2), FixedProfile(10), Dict(power => 1))
    fnames = fieldnames(InflexibleSource)

    # Create the reference node through the inner constructor and test the constructor
    # without the field `data`
    n_ref = InflexibleSource(args..., ExtensionData[])
    n_def = InflexibleSource(args...)
    @test all(getproperty(n_def, field) == getproperty(n_ref, field) for field ∈ fnames)
end

# Test that the constraints of an `InflexibleSource` are correctly implemented
@testset "Constraint implementation" begin
    function inflex_src_standard_test(m, case)
        # Extract the individual elements
        n = get_nodes(case)[1]
        𝒯 = get_time_struct(case)

        # Test that the capacity usage equals the installed capacity
        # - EMB.constraints_capacity(m, n::InflexibleSource, 𝒯::TimeStructure, modeltype::EnergyModel)
        @test all(
            isapprox(value(m[:cap_use][n, t]), value(m[:cap_inst][n, t]); atol = TEST_ATOL)
        for t ∈ 𝒯)
    end

    # Create, optimize, and test the model through the standard tests
    inflex_src_optimize =
        (; kwargs...) ->
            element_optimize(inflex_src_model, inflex_src_standard_test; kwargs...)

    @testset "Base case" begin
        # Create and optimize the model
        m, case, modeltype = inflex_src_optimize()
        n = get_nodes(case)[1]
        sink = get_nodes(case)[2]
        𝒯 = get_time_struct(case)

        # Test that the node produces at its capacity in all operational periods
        # - EMB.constraints_capacity(m, n::InflexibleSource, 𝒯::TimeStructure, modeltype::EnergyModel)
        exp_val = StrategicProfile([
            OperationalProfile([8, 5, 7, 11, 6]),
            OperationalProfile([6, 3, 5, 9, 5]),
        ])
        @test all(
            isapprox(value(m[:cap_use][n, t]), exp_val[t]; atol = TEST_ATOL)
        for t ∈ 𝒯)

        # Test the surplus and deficit in the sink for a demand of [6, 8, 10, 6, 8]
        # Sp1: Capacity above the demand in periods 1 and 4, below in 2, 3, and 5
        # Sp2: Capacity equal to the demand in period 1, above in 4, below in 2, 3, and 5
        # - EMB.constraints_capacity(m, n::InflexibleSource, 𝒯::TimeStructure, modeltype::EnergyModel)
        exp_val = StrategicProfile([
            OperationalProfile([2, 0, 0, 5, 0]),
            OperationalProfile([0, 0, 0, 3, 0]),
        ])
        @test all(
            isapprox(value(m[:sink_surplus][sink, t]), exp_val[t]; atol = TEST_ATOL)
        for t ∈ 𝒯)
        exp_val = StrategicProfile([
            OperationalProfile([0, 3, 3, 0, 2]),
            OperationalProfile([0, 5, 5, 0, 3]),
        ])
        @test all(
            isapprox(value(m[:sink_deficit][sink, t]), exp_val[t]; atol = TEST_ATOL)
        for t ∈ 𝒯)
    end

    @testset "Investments" begin
        # Create the investment model and the base case with the invested capacity
        modeltype = InvestmentModel(
            Dict(co2 => FixedProfile(100)),
            Dict(co2 => FixedProfile(0)),
            co2,
            0.0,
        )
        m_base, = inflex_src_optimize(; cap = FixedProfile(8))

        # Create and optimize the model without an initial capacity and investment potential
        # above the peak demand
        inv_data = SingleInvData(
            FixedProfile(10),
            FixedProfile(20),
            ContinuousInvestment(FixedProfile(0), FixedProfile(20)),
        )
        data = ExtensionData[inv_data]
        m, case, modeltype =
            inflex_src_optimize(; cap = FixedProfile(0), data, modeltype)
        n = get_nodes(case)[1]
        𝒯 = get_time_struct(case)
        𝒯ᴵⁿᵛ = strategic_periods(𝒯)

        # Test the investment variables: the forced production gives a single optimum of 8
        # (total costs of both strategic periods 652, 624, and 764 for 6, 8, and 10), while
        # a `RefSource` would invest in 10
        # Sp1: Capex of 10 per unit
        # Sp2: No investment, as the capacity of sp1 remains available
        # - EMB.constraints_capacity(m, n::InflexibleSource, 𝒯::TimeStructure, modeltype::EnergyModel)
        exp_val = StrategicProfile([8, 0])
        @test all(
            isapprox(value(m[:cap_add][n, t_inv]), exp_val[t_inv]; atol = TEST_ATOL)
        for t_inv ∈ 𝒯ᴵⁿᵛ)
        @test all(isapprox(value(m[:cap_inst][n, t]), 8; atol = TEST_ATOL) for t ∈ 𝒯)
        exp_val = StrategicProfile([10 * 8, 0])
        @test all(
            isapprox(value(m[:cap_capex][n, t_inv]), exp_val[t_inv]; atol = TEST_ATOL)
        for t_inv ∈ 𝒯ᴵⁿᵛ)

        # Test the objective reduced by the capex
        @test objective_value(m) ≈ objective_value(m_base) - 10 * 8
    end
end

# Test that an `InflexibleSource` is read from and written to input files
@testset "Input processing" begin
    @testset "Reading" begin
        case, modeltype = inflex_src_case(; cap = OperationalProfile([8, 5, 7, 11, 6]))
        𝒯 = get_time_struct(case)
        case_data = EMInp.CaseData(𝒯, get_products(case), modeltype)

        # Test that the node is created from the input data without a warning through the
        # method for a `Source`
        # - EMInp.create_single_node(node_type::Type{<:Source}, id, node_data::Dict, case_data::AbstractCaseData, storyline::AbstractStoryline, modeltype::EnergyModel)
        # - EMInp._warn_type(::Type{InflexibleSource}, ::Type{RefSource}, ::Any)
        node_data = Dict(
            "type" => "InflexibleSource",
            "capacity" => Dict("type" => "operational", "values" => [8, 5, 7, 11, 6]),
            "OPEX_variable" => 2,
            "OPEX_fixed" => 10,
            "output" => Dict("Power" => 1),
        )
        node_type = EMInp.NODE_MAP[node_data["type"]]
        args = (node_data, case_data, BaseStoryline(), modeltype)
        n = @test_logs EMInp.create_single_node(node_type, "source", args...)
        n_ref = get_nodes(case)[1]
        @test typeof(n) == typeof(n_ref)
        @test all(
            getproperty(n, f) == getproperty(n_ref, f)
        for f ∈ fieldnames(typeof(n)) if f ≠ :cap)
        @test all(capacity(n, t) == capacity(n_ref, t) for t ∈ 𝒯)
    end

    @testset "Writing" begin
        # Test that the node is written to input files and read again
        # - EMInp.input_map(node::EMB.Node)
        case, modeltype = inflex_src_case()
        𝒯 = get_time_struct(case)
        dir = mktempdir()
        create_input_files(case, modeltype, dir; casename = "case_inflex_src")
        case_inp, _ = setup_case(dir, OperationalModel, 𝒯, BaseCase("case_inflex_src"))
        n = only(filter(n -> n.id == "source", get_nodes(case_inp)))
        n_ref = get_nodes(case)[1]
        @test typeof(n) == typeof(n_ref)
        @test all(capacity(n, t) == capacity(n_ref, t) for t ∈ 𝒯)
        @test opex_var(n) == opex_var(n_ref)
        @test opex_fixed(n) == opex_fixed(n_ref)
        @test outputs(n) == [power]
        @test outputs(n, power) == 1
        @test isempty(node_data(n))
    end
end

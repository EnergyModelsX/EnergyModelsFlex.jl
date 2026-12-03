# Declare all resources of the case
power = ResourceCarrier("Power", 0.0)
co2 = ResourceEmit("CO₂", 1.0)

"""
    ppa_case(; kwargs...)

Create the `Case` and `modeltype` for the `PayAsProducedPPA` tests. The node and a flexible
source supply a sink. The flexible source is cheaper than the node in the first and more
expensive in the second strategic period. The demand is below the available production of
the node in some periods of both strategic periods, so that the node curtails its
production. As the node is paid for its available production, it is dispatched before the
cheaper source.
"""
function ppa_case(;
    𝒯 = TwoLevel(2, 1, SimpleTimes([1, 1, 2, 2, 2]); op_per_strat = 16.0),
    cap = FixedProfile(5),
    profile = OperationalProfile([1, 3, 4, 5, 0] / 5),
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
        PayAsProducedPPA(
            "PPA",
            cap,
            profile,
            StrategicProfile([200, 5]),
            FixedProfile(0),
            Dict(power => 1),
        ),
        RefSource(
            "flexible source",
            FixedProfile(5),
            StrategicProfile([1, 10]),
            FixedProfile(0),
            Dict(power => 1),
        ),
        RefSink(
            "power demand",
            StrategicProfile([1, 4]),
            Dict(:surplus => FixedProfile(1), :deficit => FixedProfile(1e4)),
            Dict(power => 1),
        ),
    ]

    # Connect the nodes
    ℒ = [
        Direct("PPA-power demand", 𝒩[1], 𝒩[3]),
        Direct("flexible source-power demand", 𝒩[2], 𝒩[3]),
    ]

    # Input data structure
    case = Case(𝒯, 𝒫, [𝒩, ℒ])

    return case, modeltype
end

function ppa_model(; kwargs...)
    case, modeltype = ppa_case(; kwargs...)
    m = create_model(case, modeltype)
    return m, case, modeltype
end

# Test that the fields of a `PayAsProducedPPA` are correctly checked
# - EMB.check_node_default(n::AbstractNonDisRES, 𝒯::TimeStructure, modeltype::EnergyModel, check_timeprofiles::Bool)
@testset "Check functions" begin
    # Set the global to true to suppress the error message
    EMB.TEST_ENV = true

    # Test that the default checks are called through a negative capacity
    @test_throws AssertionError ppa_model(; cap = FixedProfile(-5))

    # Test that the profile is in the range [0, 1] through the check of
    # `EnergyModelsRenewableProducers`
    @test_throws AssertionError ppa_model(; profile = FixedProfile(1.5))
    @test_throws AssertionError ppa_model(; profile = FixedProfile(-0.2))

    # Set the global to false to allow for error messages again
    EMB.TEST_ENV = false
end

# Test that the utility functions of a `PayAsProducedPPA` return the correct values
@testset "Utility functions" begin
    # Create the node and a time structure for the indexed extraction functions
    𝒯 = TwoLevel(2, 1, SimpleTimes(5, 1))
    opex = StrategicProfile([200, 5])
    ppa = PayAsProducedPPA(
        "PPA",
        FixedProfile(5),
        FixedProfile(0.8),
        opex,
        FixedProfile(10),
        Dict(power => 1),
        ExtensionData[],
    )

    @testset "Identification functions" begin
        # Functions of EnergyModelsBase
        @test !has_input(ppa)
        @test has_output(ppa)
        @test has_capacity(ppa)
        @test has_opex(ppa)
        @test !has_emissions(ppa)
    end

    @testset "Extraction functions" begin
        # Functions of EnergyModelsBase
        @test capacity(ppa) == FixedProfile(5)
        @test all(capacity(ppa, t) == 5 for t ∈ 𝒯)
        @test opex_var(ppa) == opex
        @test all(opex_var(ppa, t) == opex[t] for t ∈ 𝒯)
        @test opex_fixed(ppa) == FixedProfile(10)
        @test all(opex_fixed(ppa, t_inv) == 10 for t_inv ∈ strategic_periods(𝒯))
        @test inputs(ppa) == Resource[]
        @test outputs(ppa) == [power]
        @test outputs(ppa, power) == 1
        @test node_data(ppa) == ExtensionData[]

        # Functions of EnergyModelsRenewableProducers
        @test EMR.profile(ppa) == FixedProfile(0.8)
        @test all(EMR.profile(ppa, t) == 0.8 for t ∈ 𝒯)
    end
end

# Test that all constructors of a `PayAsProducedPPA` result in the same node
@testset "Constructor methods" begin
    args = (
        "PPA",
        FixedProfile(5),
        FixedProfile(0.8),
        StrategicProfile([200, 5]),
        FixedProfile(10),
        Dict(power => 1),
    )
    fnames = fieldnames(PayAsProducedPPA)

    # Create the reference node through the inner constructor and test the constructor
    # without the field `data`
    n_ref = PayAsProducedPPA(args..., ExtensionData[])
    n_def = PayAsProducedPPA(args...)
    @test all(getproperty(n_def, field) == getproperty(n_ref, field) for field ∈ fnames)
end

# Test that the constraints of a `PayAsProducedPPA` are correctly implemented
@testset "Constraint implementation" begin
    function ppa_standard_test(m, case)
        # Extract the individual elements
        ppa = get_nodes(case)[1]
        𝒯ᴵⁿᵛ = strategic_periods(get_time_struct(case))

        # Test that the variable OPEX includes the curtailed production
        # - EMB.constraints_opex_var(m, n::PayAsProducedPPA, 𝒯ᴵⁿᵛ, ::EnergyModel)
        @test all(
            isapprox(
                value(m[:opex_var][ppa, t_inv]),
                sum(
                    (value(m[:cap_use][ppa, t]) + value(m[:curtailment][ppa, t])) *
                    opex_var(ppa, t) * EMB.scale_op_sp(t_inv, t)
                for t ∈ t_inv);
                atol = TEST_ATOL,
            )
        for t_inv ∈ 𝒯ᴵⁿᵛ)
    end

    # Create, optimize, and test the model through the standard tests
    ppa_optimize =
        (; kwargs...) -> element_optimize(ppa_model, ppa_standard_test; kwargs...)

    @testset "Base case" begin
        # Create and optimize the model
        m, case, modeltype = ppa_optimize()
        ppa = get_nodes(case)[1]
        src = get_nodes(case)[2]
        𝒯 = get_time_struct(case)
        𝒯ᴵⁿᵛ = strategic_periods(𝒯)

        # Test that the variable OPEX is charged on the available production (22, i.e.,
        # capacity × profile × duration), not the delivered one, scaled by 16 / 8 = 2
        # Sp1: Only 6 delivered
        # Sp2: Only 20 delivered
        # - EMB.constraints_opex_var(m, n::PayAsProducedPPA, 𝒯ᴵⁿᵛ, ::EnergyModel)
        exp_val = StrategicProfile([22 * 200 * 2, 22 * 5 * 2])
        @test all(
            isapprox(value(m[:opex_var][ppa, t_inv]), exp_val[t_inv]; atol = TEST_ATOL)
        for t_inv ∈ 𝒯ᴵⁿᵛ)

        # Test the dispatch: the node's production is paid whether used or curtailed, so it
        # is dispatched before the flexible source, even at a price of 200 against 1 in sp1
        # Sp1: Demand of 1, no available production in period 5
        # Sp2: Demand of 4, exceeded by the available production in period 4 only
        # - EMB.constraints_opex_var(m, n::PayAsProducedPPA, 𝒯ᴵⁿᵛ, ::EnergyModel)
        exp_val = StrategicProfile([
            OperationalProfile([1, 1, 1, 1, 0]),
            OperationalProfile([1, 3, 4, 4, 0]),
        ])
        @test all(
            isapprox(value(m[:cap_use][ppa, t]), exp_val[t]; atol = TEST_ATOL)
        for t ∈ 𝒯)
        exp_val = StrategicProfile([
            OperationalProfile([0, 0, 0, 0, 1]),
            OperationalProfile([3, 1, 0, 0, 4]),
        ])
        @test all(
            isapprox(value(m[:cap_use][src, t]), exp_val[t]; atol = TEST_ATOL)
        for t ∈ 𝒯)
    end
end

# Test that a `PayAsProducedPPA` is read from and written to input files
@testset "Input processing" begin
    @testset "Reading" begin
        case, modeltype = ppa_case()
        𝒯 = get_time_struct(case)
        case_data = EMInp.CaseData(𝒯, get_products(case), modeltype)

        # Test that the node is created from the input data through the method of
        # EnergyModelsRenewableProducers without a warning, as the extension suppresses the
        # warning of its reader of `AbstractNonDisRES` subtypes
        # - EMInp._warn_type(::Type{PayAsProducedPPA}, ::Type{NonDisRES}, ::Any)
        # - EMInp.create_single_node(node_type::Type{<:AbstractNonDisRES}, id, node_data::Dict, case_data::AbstractCaseData, storyline::AbstractStoryline, modeltype::EnergyModel)
        node_data = Dict(
            "type" => "PayAsProducedPPA",
            "capacity" => 5,
            "profile" => Dict("type" => "operational", "values" => [0.2, 0.6, 0.8, 1, 0]),
            "OPEX_variable" => [200, 5],
            "OPEX_fixed" => 0,
            "output" => Dict("Power" => 1),
        )
        node_type = EMInp.NODE_MAP[node_data["type"]]
        args = (node_data, case_data, BaseStoryline(), modeltype)
        n = @test_logs EMInp.create_single_node(node_type, "PPA", args...)
        n_ref = get_nodes(case)[1]
        @test typeof(n) == typeof(n_ref)
        @test all(
            getproperty(n, f) == getproperty(n_ref, f)
        for f ∈ fieldnames(typeof(n)) if f ∉ [:profile, :opex_var])
        @test all(EMR.profile(n, t) == EMR.profile(n_ref, t) for t ∈ 𝒯)
        @test all(opex_var(n, t) == opex_var(n_ref, t) for t ∈ 𝒯)
    end

    @testset "Writing" begin
        # Test that the node is written to input files and read again
        # - EMInp.add_additional_fields!(map::OrderedDict{String,Any}, ::AbstractNonDisRES)
        case, modeltype = ppa_case()
        𝒯 = get_time_struct(case)
        dir = mktempdir()
        create_input_files(case, modeltype, dir; casename = "case_ppa")
        case_inp, _ = setup_case(dir, OperationalModel, 𝒯, BaseCase("case_ppa"))
        n = only(filter(n -> n.id == "PPA", get_nodes(case_inp)))
        n_ref = get_nodes(case)[1]
        @test typeof(n) == typeof(n_ref)
        @test capacity(n) == capacity(n_ref)
        @test all(EMR.profile(n, t) == EMR.profile(n_ref, t) for t ∈ 𝒯)
        @test all(opex_var(n, t) == opex_var(n_ref, t) for t ∈ 𝒯)
        @test opex_fixed(n) == opex_fixed(n_ref)
        @test outputs(n) == [power]
        @test outputs(n, power) == 1
        @test isempty(node_data(n))
    end
end

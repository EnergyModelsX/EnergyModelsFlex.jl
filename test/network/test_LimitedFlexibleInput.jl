# Declare all resources of the case
ng = ResourceCarrier("NG", 0.2)
h2 = ResourceCarrier("H₂", 0.0)
gas_lhv = ResourceCarrier("Gas LHV", 0.0)
co2 = ResourceEmit("CO₂", 1.0)

# Declare the efficiencies of the fuels and the maximum share of hydrogen in the inflow
eff_ng = 0.901
eff_h2 = 0.845
h2_limit = 0.0701

"""
    lim_flex_in_case(; kwargs...)

Create the `Case` and `modeltype` for the `LimitedFlexibleInput` tests. A natural gas source
and a hydrogen source supply the node, which delivers gas to a sink. The fuel prices
switch between the strategic periods, so that the node uses natural gas in the first and
hydrogen, limited by its maximum share of the inflow, in the second strategic period.
"""
function lim_flex_in_case(;
    𝒯 = TwoLevel(2, 1, SimpleTimes([1, 1, 2, 2, 2]); op_per_strat = 8.0),
    cap = FixedProfile(8),
    limit = Dict(ng => 1.0, h2 => h2_limit),
    input = Dict(ng => 1 / eff_ng, h2 => 1 / eff_h2),
    modeltype = OperationalModel(
        Dict(co2 => FixedProfile(100)),
        Dict(co2 => FixedProfile(0)),
        co2,
    ),
)
    # Define the different resources
    𝒫 = [ng, h2, gas_lhv, co2]

    # Create the nodes
    𝒩 = [
        RefSource(
            "NG source",
            FixedProfile(20),
            StrategicProfile([5, 200]),
            FixedProfile(0),
            Dict(ng => 1),
        ),
        RefSource(
            "H₂ source",
            FixedProfile(20),
            StrategicProfile([200, 5]),
            FixedProfile(0),
            Dict(h2 => 1),
        ),
        LimitedFlexibleInput(
            "limited flexible input",
            cap,
            FixedProfile(0),
            FixedProfile(0),
            limit,
            input,
            Dict(gas_lhv => 1),
        ),
        RefSink(
            "gas demand",
            FixedProfile(4),
            Dict(:surplus => FixedProfile(1e3), :deficit => FixedProfile(1e4)),
            Dict(gas_lhv => 1),
        ),
    ]

    # Connect the nodes
    ℒ = [
        Direct("NG source-limited flexible input", 𝒩[1], 𝒩[3]),
        Direct("H₂ source-limited flexible input", 𝒩[2], 𝒩[3]),
        Direct("limited flexible input-gas demand", 𝒩[3], 𝒩[4]),
    ]

    # Input data structure
    case = Case(𝒯, 𝒫, [𝒩, ℒ])

    return case, modeltype
end

function lim_flex_in_model(; kwargs...)
    case, modeltype = lim_flex_in_case(; kwargs...)
    m = create_model(case, modeltype)
    return m, case, modeltype
end

# Test that the fields of a `LimitedFlexibleInput` node are correctly checked
# - EMB.check_node(n::LimitedFlexibleInput, 𝒯::TimeStructure, modeltype::EnergyModel, check_timeprofiles::Bool)
@testset "Check functions" begin
    # Set the global to true to suppress the error message
    EMB.TEST_ENV = true

    # Test that the values of the dictionary `input` are positive
    @test_throws AssertionError lim_flex_in_model(; input = Dict(ng => 0, h2 => 1 / eff_h2))

    # Test that the default checks are called through a negative capacity
    @test_throws AssertionError lim_flex_in_model(; cap = FixedProfile(-8))

    # Test that the values of the dictionary `limit` are between 0 and 1
    @test_throws AssertionError lim_flex_in_model(; limit = Dict(ng => 1.0, h2 => 1.3))
    @test_throws AssertionError lim_flex_in_model(; limit = Dict(ng => 1.0, h2 => -0.3))

    # Test that the keys of `limit` are included in the dictionary `input`
    @test_throws AssertionError lim_flex_in_model(; limit = Dict(ng => 1.0, gas_lhv => 0.5))

    # Set the global to false to allow for error messages again
    EMB.TEST_ENV = false
end

# Test that the utility functions of a `LimitedFlexibleInput` node return the correct values
@testset "Utility functions" begin
    # Create the node and a time structure for the indexed extraction functions
    𝒯 = TwoLevel(2, 1, SimpleTimes(5, 1))
    lim_flex_in = LimitedFlexibleInput(
        "limited flexible input",
        FixedProfile(8),
        FixedProfile(1),
        FixedProfile(2),
        Dict(ng => 1.0, h2 => h2_limit),
        Dict(ng => 1 / eff_ng, h2 => 1 / eff_h2),
        Dict(gas_lhv => 1),
        ExtensionData[EmissionsEnergy()],
    )

    @testset "Identification functions" begin
        # Functions of EnergyModelsBase
        @test has_input(lim_flex_in)
        @test has_output(lim_flex_in)
        @test has_capacity(lim_flex_in)
        @test has_opex(lim_flex_in)
        @test has_emissions(lim_flex_in)
    end

    @testset "Extraction functions" begin
        # Functions of EnergyModelsBase
        @test capacity(lim_flex_in) == FixedProfile(8)
        @test all(capacity(lim_flex_in, t) == 8 for t ∈ 𝒯)
        @test opex_var(lim_flex_in) == FixedProfile(1)
        @test all(opex_var(lim_flex_in, t) == 1 for t ∈ 𝒯)
        @test opex_fixed(lim_flex_in) == FixedProfile(2)
        @test all(opex_fixed(lim_flex_in, t_inv) == 2 for t_inv ∈ strategic_periods(𝒯))
        @test issetequal(inputs(lim_flex_in), [ng, h2])
        @test inputs(lim_flex_in, ng) == 1 / eff_ng
        @test inputs(lim_flex_in, h2) == 1 / eff_h2
        @test outputs(lim_flex_in) == [gas_lhv]
        @test outputs(lim_flex_in, gas_lhv) == 1
        @test node_data(lim_flex_in) == ExtensionData[EmissionsEnergy()]

        # New functions of EnergyModelsFlex
        @test issetequal(EMF.limits(lim_flex_in), [ng, h2])
        @test EMF.limits(lim_flex_in, ng) == 1.0
        @test EMF.limits(lim_flex_in, h2) == h2_limit
    end
end

# Test that all constructors of a `LimitedFlexibleInput` node result in the same node
@testset "Constructor methods" begin
    args = (
        "limited flexible input",
        FixedProfile(8),
        FixedProfile(1),
        FixedProfile(2),
        Dict(ng => 1.0, h2 => h2_limit),
        Dict(ng => 1 / eff_ng, h2 => 1 / eff_h2),
        Dict(gas_lhv => 1),
    )
    fnames = fieldnames(LimitedFlexibleInput)

    # Create the reference node through the inner constructor and test the constructor
    # without the field `data`
    n_ref = LimitedFlexibleInput(args..., ExtensionData[])
    n_def = LimitedFlexibleInput(args...)
    @test all(getproperty(n_def, field) == getproperty(n_ref, field) for field ∈ fnames)
end

# Test that the constraints of a `LimitedFlexibleInput` node are correctly implemented
@testset "Constraint implementation" begin
    function lim_flex_in_standard_test(m, case)
        # Extract the individual elements
        n = get_nodes(case)[3]
        𝒯 = get_time_struct(case)

        # Reassign the values of the variables
        var_in = value.(m[:flow_in][n, :, :])

        # Test that the capacity usage is given by the inlet flows scaled with the
        # conversion factors
        # - EMB.constraints_flow_in(m, n::LimitedFlexibleInput, 𝒯::TimeStructure, ::EnergyModel)
        @test all(
            isapprox(
                sum(var_in[t, p] / inputs(n, p) for p ∈ inputs(n)),
                value(m[:cap_use][n, t]);
                atol = TEST_ATOL,
            )
        for t ∈ 𝒯)

        # Test that the inlet flows of the limited resources do not exceed their share
        # of the total inflow
        # - EMB.constraints_flow_in(m, n::LimitedFlexibleInput, 𝒯::TimeStructure, ::EnergyModel)
        @test all(
            var_in[t, p] ≲
                sum(var_in[t, p_in] for p_in ∈ inputs(n)) * EMF.limits(n, p)
        for t ∈ 𝒯 for p ∈ EMF.limits(n))
    end

    # Create, optimize, and test the model through the standard tests
    lim_flex_in_optimize =
        (; kwargs...) ->
            element_optimize(lim_flex_in_model, lim_flex_in_standard_test; kwargs...)

    @testset "Base case" begin
        # Create and optimize the model
        m, case, modeltype = lim_flex_in_optimize()
        n = get_nodes(case)[3]
        𝒯 = get_time_struct(case)

        # Test the inlet flows of the node for a capacity usage of 4 (the demand)
        # Sp1: Only natural gas (price of 5 compared to 200)
        # Sp2: Hydrogen (price of 5) at its limit of 7.01 % of the inflow, rest natural gas
        # - EMB.constraints_flow_in(m, n::LimitedFlexibleInput, 𝒯::TimeStructure, ::EnergyModel)
        ng_sp2 = 4 / (eff_ng + eff_h2 * h2_limit / (1 - h2_limit))
        h2_sp2 = ng_sp2 * h2_limit / (1 - h2_limit)
        exp_val = Dict(
            ng => StrategicProfile([4 / eff_ng, ng_sp2]),
            h2 => StrategicProfile([0, h2_sp2]),
        )
        @test all(
            isapprox(value(m[:flow_in][n, t, p]), exp_val[p][t]; atol = TEST_ATOL)
        for t ∈ 𝒯, p ∈ inputs(n))
    end
end

# Test that a `LimitedFlexibleInput` is read from and written to input files
@testset "Input processing" begin
    @testset "Reading" begin
        case, modeltype = lim_flex_in_case()
        case_data = EMInp.CaseData(get_time_struct(case), get_products(case), modeltype)

        # Test that the node is created from the input data
        # - EMInp.create_single_node(node_type::Type{LimitedFlexibleInput}, id, node_data::Dict, case_data::AbstractCaseData, storyline::AbstractStoryline, modeltype::EnergyModel)
        node_data = Dict(
            "type" => "LimitedFlexibleInput",
            "capacity" => 8,
            "OPEX_variable" => 0,
            "OPEX_fixed" => 0,
            "resource_limits" => Dict("NG" => 1.0, "H₂" => h2_limit),
            "input" => Dict("NG" => 1 / eff_ng, "H₂" => 1 / eff_h2),
            "output" => Dict("Gas LHV" => 1),
        )
        node_type = EMInp.NODE_MAP[node_data["type"]]
        args = (node_data, case_data, BaseStoryline(), modeltype)
        n = EMInp.create_single_node(node_type, "limited flexible input", args...)
        n_ref = get_nodes(case)[3]
        @test typeof(n) == typeof(n_ref)
        @test all(getproperty(n, f) == getproperty(n_ref, f) for f ∈ fieldnames(typeof(n)))
    end

    @testset "Writing" begin
        # Test that the node is written to input files and read again
        # - EMInp.add_additional_fields!(map::OrderedDict{String,Any}, ::LimitedFlexibleInput)
        case, modeltype = lim_flex_in_case()
        𝒯 = get_time_struct(case)
        dir = mktempdir()
        create_input_files(case, modeltype, dir; casename = "case_lim_flex_in")
        case_inp, _ = setup_case(dir, OperationalModel, 𝒯, BaseCase("case_lim_flex_in"))
        n = only(filter(n -> n.id == "limited flexible input", get_nodes(case_inp)))
        n_ref = get_nodes(case)[3]
        @test typeof(n) == typeof(n_ref)
        @test capacity(n) == capacity(n_ref)
        @test opex_var(n) == opex_var(n_ref)
        @test opex_fixed(n) == opex_fixed(n_ref)
        @test issetequal(EMF.limits(n), [ng, h2])
        @test EMF.limits(n, ng) == 1.0
        @test EMF.limits(n, h2) == h2_limit
        @test issetequal(inputs(n), [ng, h2])
        @test inputs(n, ng) == 1 / eff_ng
        @test inputs(n, h2) == 1 / eff_h2
        @test outputs(n) == [gas_lhv]
        @test outputs(n, gas_lhv) == 1
        @test isempty(node_data(n))
    end
end

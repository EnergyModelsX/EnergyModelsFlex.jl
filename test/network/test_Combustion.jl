# Declare all resources of the case
ng = ResourceCarrier("NG", 0.2)
h2 = ResourceCarrier("H₂", 0.0)
power = ResourceCarrier("Power", 0.0)
heat = ResourceCarrier("Residual heat", 0.0)
co2 = ResourceEmit("CO₂", 1.0)

"""
    combustion_case(; kwargs...)

Create the `Case` and `modeltype` for the `Combustion` tests. A natural gas source and a
hydrogen source supply the node, which delivers power to a sink and the residual heat
to a second sink without demand. The fuel prices switch between the strategic periods, so
that the node uses natural gas in the first and hydrogen, limited by its maximum share of
the inflow, in the second strategic period. If CO₂ is included in the dictionary `output`,
a third sink receives the captured CO₂.
"""
function combustion_case(;
    𝒯 = TwoLevel(2, 1, SimpleTimes([1, 1, 2, 2, 2]); op_per_strat = 8.0),
    cap = FixedProfile(8),
    limit = Dict(ng => 1.0, h2 => 0.3),
    input = Dict(ng => 1 / 0.6, h2 => 1 / 0.55),
    output = Dict(power => 0.95, heat => 0.5),
    data = ExtensionData[EmissionsEnergy()],
    modeltype = OperationalModel(
        Dict(co2 => FixedProfile(100)),
        Dict(co2 => FixedProfile(0)),
        co2,
    ),
)
    # Define the different resources
    𝒫 = [ng, h2, power, heat, co2]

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
        Combustion(
            "combustion",
            cap,
            FixedProfile(0),
            FixedProfile(0),
            limit,
            heat,
            input,
            output,
            data,
        ),
        RefSink(
            "power demand",
            FixedProfile(4),
            Dict(:surplus => FixedProfile(1e3), :deficit => FixedProfile(1e4)),
            Dict(power => 1),
        ),
        RefSink(
            "heat sink",
            FixedProfile(0),
            Dict(:surplus => FixedProfile(0), :deficit => FixedProfile(1e4)),
            Dict(heat => 1),
        ),
    ]

    # Connect the nodes
    ℒ = [
        Direct("NG source-combustion", 𝒩[1], 𝒩[3]),
        Direct("H₂ source-combustion", 𝒩[2], 𝒩[3]),
        Direct("combustion-power demand", 𝒩[3], 𝒩[4]),
        Direct("combustion-heat sink", 𝒩[3], 𝒩[5]),
    ]

    # Add a sink for the captured CO₂, if CO₂ is an output of the node
    if co2 ∈ keys(output)
        push!(𝒩, RefSink(
            "CO₂ sink",
            FixedProfile(0),
            Dict(:surplus => FixedProfile(0), :deficit => FixedProfile(1e4)),
            Dict(co2 => 1),
        ))
        push!(ℒ, Direct("combustion-CO₂ sink", 𝒩[3], 𝒩[6]))
    end

    # Input data structure
    case = Case(𝒯, 𝒫, [𝒩, ℒ])

    return case, modeltype
end

function combustion_model(; kwargs...)
    case, modeltype = combustion_case(; kwargs...)
    m = create_model(case, modeltype)
    return m, case, modeltype
end

# Test that the fields of a `Combustion` node are correctly checked
# - EMB.check_node(n::Combustion, 𝒯::TimeStructure, modeltype::EnergyModel, check_timeprofiles::Bool)
@testset "Check functions" begin
    # Set the global to true to suppress the error message
    EMB.TEST_ENV = true

    # Test that the values of the dictionary `input` are positive
    @test_throws AssertionError combustion_model(; input = Dict(ng => 0, h2 => 1 / 0.55))

    # Test that the default checks are called through a negative capacity
    @test_throws AssertionError combustion_model(; cap = FixedProfile(-8))

    # Test that the values of the dictionary `limit` are between 0 and 1
    @test_throws AssertionError combustion_model(; limit = Dict(ng => 1.0, h2 => 1.3))
    @test_throws AssertionError combustion_model(; limit = Dict(ng => 1.0, h2 => -0.3))

    # Test that the keys of `limit` are included in the dictionary `input`
    @test_throws AssertionError combustion_model(; limit = Dict(ng => 1.0, power => 0.5))

    # Test that the residual heat resource is included in the dictionary `output`
    @test_throws AssertionError combustion_model(; output = Dict(power => 0.95))

    # Test that the conversion factor of the residual heat resource is positive
    @test_throws AssertionError combustion_model(; output = Dict(power => 0.95, heat => 0))

    # Set the global to false to allow for error messages again
    EMB.TEST_ENV = false
end

# Test that the utility functions of a `Combustion` node return the correct values
@testset "Utility functions" begin
    # Create the node and a time structure for the indexed extraction functions
    𝒯 = TwoLevel(2, 1, SimpleTimes(5, 1))
    combustion = Combustion(
        "combustion",
        FixedProfile(8),
        FixedProfile(1),
        FixedProfile(2),
        Dict(ng => 1.0, h2 => 0.3),
        heat,
        Dict(ng => 1 / 0.6, h2 => 1 / 0.55),
        Dict(power => 0.95, heat => 0.5),
        ExtensionData[EmissionsEnergy()],
    )

    @testset "Identification functions" begin
        # Functions of EnergyModelsBase
        @test has_input(combustion)
        @test has_output(combustion)
        @test has_capacity(combustion)
        @test has_opex(combustion)
        @test has_emissions(combustion)
    end

    @testset "Extraction functions" begin
        # Functions of EnergyModelsBase
        @test capacity(combustion) == FixedProfile(8)
        @test all(capacity(combustion, t) == 8 for t ∈ 𝒯)
        @test opex_var(combustion) == FixedProfile(1)
        @test all(opex_var(combustion, t) == 1 for t ∈ 𝒯)
        @test opex_fixed(combustion) == FixedProfile(2)
        @test all(opex_fixed(combustion, t_inv) == 2 for t_inv ∈ strategic_periods(𝒯))
        @test issetequal(inputs(combustion), [ng, h2])
        @test inputs(combustion, ng) == 1 / 0.6
        @test inputs(combustion, h2) == 1 / 0.55
        @test issetequal(outputs(combustion), [power, heat])
        @test outputs(combustion, power) == 0.95
        @test outputs(combustion, heat) == 0.5
        @test node_data(combustion) == ExtensionData[EmissionsEnergy()]

        # New functions of EnergyModelsFlex
        @test issetequal(EMF.limits(combustion), [ng, h2])
        @test EMF.limits(combustion, ng) == 1.0
        @test EMF.limits(combustion, h2) == 0.3
        @test EMF.heat_resource(combustion) == heat
    end
end

# Test that all constructors of a `Combustion` node result in the same node
@testset "Constructor methods" begin
    args = (
        "combustion",
        FixedProfile(8),
        FixedProfile(1),
        FixedProfile(2),
        Dict(ng => 1.0, h2 => 0.3),
        heat,
        Dict(ng => 1 / 0.6, h2 => 1 / 0.55),
        Dict(power => 0.95, heat => 0.5),
    )
    fnames = fieldnames(Combustion)

    # Create the reference node through the inner constructor and test the constructor
    # without the field `data`
    n_ref = Combustion(args..., ExtensionData[])
    n_def = Combustion(args...)
    @test all(getproperty(n_def, field) == getproperty(n_ref, field) for field ∈ fnames)
end

# Test that the constraints of a `Combustion` node are correctly implemented
@testset "Constraint implementation" begin
    function combustion_standard_test(m, case)
        # Extract the individual elements
        n = get_nodes(case)[3]
        𝒯 = get_time_struct(case)
        p_heat = EMF.heat_resource(n)
        𝒫ᵐⁱˣ = setdiff(outputs(n), [p_heat, co2])

        # Reassign the values of the variables
        var_use = value.(m[:cap_use][n, :])
        var_in = value.(m[:flow_in][n, :, :])
        var_out = value.(m[:flow_out][n, :, :])

        # Test that the capacity usage is given by the inlet flows scaled with the
        # conversion factors
        # - EMB.constraints_flow_in(m, n::Combustion, 𝒯::TimeStructure, ::EnergyModel)
        @test all(
            isapprox(
                sum(var_in[t, p] / inputs(n, p) for p ∈ inputs(n)),
                var_use[t];
                atol = TEST_ATOL,
            )
        for t ∈ 𝒯)

        # Test that the inlet flows of the limited resources do not exceed their share
        # of the total inflow
        # - EMB.constraints_flow_in(m, n::Combustion, 𝒯::TimeStructure, ::EnergyModel)
        @test all(
            var_in[t, p] ≲
                sum(var_in[t, p_in] for p_in ∈ inputs(n)) * EMF.limits(n, p)
        for t ∈ 𝒯 for p ∈ EMF.limits(n))

        # Test that the residual heat closes the balance between the total inflow and the
        # capacity usage
        # - EMB.constraints_flow_in(m, n::Combustion, 𝒯::TimeStructure, ::EnergyModel)
        @test all(
            isapprox(
                sum(var_in[t, p] for p ∈ inputs(n)),
                var_use[t] + var_out[t, p_heat] / outputs(n, p_heat);
                atol = TEST_ATOL,
            )
        for t ∈ 𝒯)

        # Test that the remaining outlet flows except CO₂ are given by the capacity usage
        # - EMB.constraints_flow_out(m, n::Combustion, 𝒯::TimeStructure, modeltype::EnergyModel)
        @test all(
            isapprox(var_out[t, p], var_use[t] * outputs(n, p); atol = TEST_ATOL)
        for t ∈ 𝒯 for p ∈ 𝒫ᵐⁱˣ)
    end

    # Create, optimize, and test the model through the standard tests
    combustion_optimize =
        (; kwargs...) ->
            element_optimize(combustion_model, combustion_standard_test; kwargs...)

    # Sp2 inflows for a capacity usage of 4 / 0.95: hydrogen at its limit of 30 % of the
    # inflow, efficiencies of 0.6 and 0.55
    ng_sp2 = 4 / 0.95 / (0.6 + 0.55 * 0.3 / 0.7)
    h2_sp2 = ng_sp2 * 0.3 / 0.7

    @testset "Base case" begin
        # Create and optimize the model
        m, case, modeltype = combustion_optimize()
        n = get_nodes(case)[3]
        𝒯 = get_time_struct(case)

        # Reassign the values of the variables
        var_out = value.(m[:flow_out][n, :, :])

        # Test the capacity usage and the power outflow
        # Power demand of 4 at a conversion factor of 0.95
        # - EMB.constraints_flow_out(m, n::Combustion, 𝒯::TimeStructure, modeltype::EnergyModel)
        @test all(
            isapprox(value(m[:cap_use][n, t]), 4 / 0.95; atol = TEST_ATOL)
        for t ∈ 𝒯)
        @test all(
            isapprox(var_out[t, power], 4; atol = TEST_ATOL)
        for t ∈ 𝒯)

        # Test the inlet flows of the node
        # Sp1: Only natural gas (price of 5 compared to 200), efficiency of 0.6
        # Sp2: Hydrogen (price of 5) at its limit of 30 % of the inflow, rest natural gas
        # - EMB.constraints_flow_in(m, n::Combustion, 𝒯::TimeStructure, ::EnergyModel)
        exp_val = Dict(
            ng => StrategicProfile([4 / (0.95 * 0.6), ng_sp2]),
            h2 => StrategicProfile([0, h2_sp2]),
        )
        @test all(
            isapprox(value(m[:flow_in][n, t, p]), exp_val[p][t]; atol = TEST_ATOL)
        for t ∈ 𝒯, p ∈ inputs(n))

        # Test the residual heat outflow
        # 50 % of the total inflow minus the capacity usage
        # - EMB.constraints_flow_in(m, n::Combustion, 𝒯::TimeStructure, ::EnergyModel)
        exp_val = StrategicProfile([
            (4 / (0.95 * 0.6) - 4 / 0.95) * 0.5,
            (ng_sp2 + h2_sp2 - 4 / 0.95) * 0.5,
        ])
        @test all(
            isapprox(var_out[t, heat], exp_val[t]; atol = TEST_ATOL)
        for t ∈ 𝒯)
    end

    @testset "Full heat balance" begin
        # Create and optimize the model with a heat conversion factor of 1, i.e., the total
        # inflow equals the sum of the outflows divided by their conversion factors
        m, case, modeltype = combustion_optimize(; output = Dict(power => 0.95, heat => 1))
        n = get_nodes(case)[3]
        𝒯 = get_time_struct(case)

        # Test the residual heat outflow
        # Total inflow (as in the base case) minus the capacity usage
        # - EMB.constraints_flow_in(m, n::Combustion, 𝒯::TimeStructure, ::EnergyModel)
        exp_val = StrategicProfile([
            4 / (0.95 * 0.6) - 4 / 0.95,
            ng_sp2 + h2_sp2 - 4 / 0.95,
        ])
        @test all(
            isapprox(value(m[:flow_out][n, t, heat]), exp_val[t]; atol = TEST_ATOL)
        for t ∈ 𝒯)
    end

    @testset "CO₂ capture" begin
        # Create and optimize the model with CO₂ capture, in which the captured CO₂ is an
        # outlet flow of the node that is not coupled to the capacity usage
        output = Dict(power => 0.95, heat => 0.5, co2 => 0)
        data = ExtensionData[CaptureEnergyEmissions(0.9)]
        m, case, modeltype = combustion_optimize(; output, data)
        n = get_nodes(case)[3]
        𝒯 = get_time_struct(case)

        # Test the captured CO₂ outflow
        # 90 % of the natural gas emissions (inflow as in the base case, CO₂ intensity of
        # 0.2), not the capacity usage times the conversion factor of 0
        # - EMB.constraints_flow_out(m, n::Combustion, 𝒯::TimeStructure, modeltype::EnergyModel)
        exp_val = StrategicProfile([4 / (0.95 * 0.6), ng_sp2] * 0.2 * 0.9)
        @test all(
            isapprox(value(m[:flow_out][n, t, co2]), exp_val[t]; atol = TEST_ATOL)
        for t ∈ 𝒯)
    end
end

# Test that a `Combustion` node is read from and written to input files
@testset "Input processing" begin
    @testset "Reading" begin
        case, modeltype = combustion_case()
        case_data = EMInp.CaseData(get_time_struct(case), get_products(case), modeltype)

        # Test that the node is created from the input data
        # - EMInp.create_single_node(node_type::Type{Combustion}, id, node_data::Dict, case_data::AbstractCaseData, storyline::AbstractStoryline, modeltype::EnergyModel)
        node_data = Dict(
            "type" => "Combustion",
            "capacity" => 8,
            "OPEX_variable" => 0,
            "OPEX_fixed" => 0,
            "resource_limits" => Dict("NG" => 1.0, "H₂" => 0.3),
            "resource_heat" => "Residual heat",
            "input" => Dict("NG" => 1 / 0.6, "H₂" => 1 / 0.55),
            "output" => Dict("Power" => 0.95, "Residual heat" => 0.5),
            "additional_data" => ["EmissionsData"],
            "emissions_type" => "EmissionsEnergy",
        )
        node_type = EMInp.NODE_MAP[node_data["type"]]
        args = (node_data, case_data, BaseStoryline(), modeltype)
        n = EMInp.create_single_node(node_type, "combustion", args...)
        n_ref = get_nodes(case)[3]
        @test typeof(n) == typeof(n_ref)
        @test all(getproperty(n, f) == getproperty(n_ref, f) for f ∈ fieldnames(typeof(n)))
    end

    @testset "Writing" begin
        # Test that the node is written to input files and read again
        # - EMInp.add_additional_fields!(map::OrderedDict{String,Any}, ::Combustion)
        case, modeltype = combustion_case()
        𝒯 = get_time_struct(case)
        dir = mktempdir()
        create_input_files(case, modeltype, dir; casename = "case_combustion")
        case_inp, _ = setup_case(dir, OperationalModel, 𝒯, BaseCase("case_combustion"))
        n = only(filter(n -> n.id == "combustion", get_nodes(case_inp)))
        n_ref = get_nodes(case)[3]
        @test typeof(n) == typeof(n_ref)
        @test capacity(n) == capacity(n_ref)
        @test opex_var(n) == opex_var(n_ref)
        @test opex_fixed(n) == opex_fixed(n_ref)
        @test issetequal(EMF.limits(n), [ng, h2])
        @test EMF.limits(n, ng) == 1.0
        @test EMF.limits(n, h2) == 0.3
        @test EMF.heat_resource(n) == heat
        @test issetequal(inputs(n), [ng, h2])
        @test inputs(n, ng) == 1 / 0.6
        @test inputs(n, h2) == 1 / 0.55
        @test issetequal(outputs(n), [power, heat])
        @test outputs(n, power) == 0.95
        @test outputs(n, heat) == 0.5
        @test node_data(n) == [EmissionsEnergy()]
    end
end

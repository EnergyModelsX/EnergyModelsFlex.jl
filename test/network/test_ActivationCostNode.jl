# Declare all resources of the case
power = ResourceCarrier("Power", 0.0)
h2 = ResourceCarrier("H₂", 0.0)
co2 = ResourceEmit("CO₂", 1.0)

"""
    act_cost_node_case(; kwargs...)

Create the `Case` and `modeltype` for the `ActivationCostNode` tests. A hydrogen source
and an electricity source supply the node, which delivers hydrogen to a sink. The node runs
either at full capacity or not at all, so that the model has to decide between staying on
with a surplus and switching off with an activation consumption at the next start. The
default time structure has two strategic periods with varying durations of the operational
periods, in which the demand of the second strategic period is in its middle only.
"""
function act_cost_node_case(;
    𝒯 = TwoLevel(2, 1, SimpleTimes([1, 2, 3, 1, 2, 1]); op_per_strat = 10.0),
    cap = FixedProfile(20),
    activation_consumption = Dict(power => 10),
    data = ExtensionData[],
    demand = StrategicProfile([
        OperationalProfile([10, 20, 30, 0, 30, 20]),
        OperationalProfile([0, 30, 30, 30, 0, 0]),
    ]),
    modeltype = OperationalModel(
        Dict(co2 => FixedProfile(10)),
        Dict(co2 => FixedProfile(0)),
        co2,
    ),
)
    # Define the different resources
    𝒫 = [power, h2, co2]

    # Create the nodes
    𝒩 = [
        RefSource(
            "H₂ source",
            FixedProfile(50),
            FixedProfile(9),
            FixedProfile(0),
            Dict(h2 => 1),
        ),
        RefSource(
            "El source",
            FixedProfile(15),
            FixedProfile(30),
            FixedProfile(0),
            Dict(power => 1),
        ),
        ActivationCostNode(
            "act_cost_node",
            cap,
            FixedProfile(10),
            FixedProfile(2),
            Dict(power => 0.1, h2 => 1.1),
            Dict(h2 => 1),
            1,
            activation_consumption,
            data,
        ),
        RefSink(
            "H₂ demand",
            demand,
            Dict(:surplus => FixedProfile(100), :deficit => FixedProfile(20000)),
            Dict(h2 => 1),
        ),
    ]

    # Connect the nodes
    ℒ = [
        Direct("H₂ source-act_cost_node", 𝒩[1], 𝒩[3]),
        Direct("El source-act_cost_node", 𝒩[2], 𝒩[3]),
        Direct("act_cost_node-H₂ demand", 𝒩[3], 𝒩[4]),
    ]

    # Input data structure
    case = Case(𝒯, 𝒫, [𝒩, ℒ])

    return case, modeltype
end

function act_cost_node_model(; kwargs...)
    case, modeltype = act_cost_node_case(; kwargs...)
    m = create_model(case, modeltype)
    return m, case, modeltype
end

# Test that the fields of an `ActivationCostNode` are correctly checked
# - EMB.check_node(n::ActivationCostNode, 𝒯::TimeStructure, modeltype::EnergyModel, check_timeprofiles::Bool)
@testset "Check functions" begin
    # Set the global to true to suppress the error message
    EMB.TEST_ENV = true

    # Create the investment data and model for testing the rejection of investment data
    inv_data = SingleInvData(
        FixedProfile(10),
        FixedProfile(30),
        ContinuousInvestment(FixedProfile(0), FixedProfile(20)),
    )
    inv_modeltype = InvestmentModel(
        Dict(co2 => FixedProfile(10)),
        Dict(co2 => FixedProfile(0)),
        co2,
        0.0,
    )

    # Test that the default checks are called through a negative capacity
    @test_throws AssertionError act_cost_node_model(; cap = FixedProfile(-20))

    # Test that the activation consumption is non-negative
    @test_throws AssertionError act_cost_node_model(; activation_consumption = Dict(power => -10))

    # Test that the resources of the activation consumption are inputs
    @test_throws AssertionError act_cost_node_model(; activation_consumption = Dict(co2 => 10))

    # Test that investment data is rejected
    data = ExtensionData[inv_data]
    @test_throws AssertionError act_cost_node_model(; data, modeltype = inv_modeltype)

    # Set the global to false to allow for error messages again
    EMB.TEST_ENV = false
end

# Test that the utility functions of an `ActivationCostNode` return the correct values
@testset "Utility functions" begin
    # Create the case and extract the node and the time structure
    case, = act_cost_node_case()
    act_cost_node = get_nodes(case)[3]
    𝒯 = get_time_struct(case)

    @testset "Identification functions" begin
        # Functions of EnergyModelsBase
        @test has_input(act_cost_node)
        @test has_output(act_cost_node)
        @test has_capacity(act_cost_node)
        @test has_opex(act_cost_node)
        @test !has_emissions(act_cost_node)
    end

    @testset "Extraction functions" begin
        # Functions of EnergyModelsBase
        @test capacity(act_cost_node) == FixedProfile(20)
        @test all(capacity(act_cost_node, t) == 20 for t ∈ 𝒯)
        @test opex_var(act_cost_node) == FixedProfile(10)
        @test all(opex_var(act_cost_node, t) == 10 for t ∈ 𝒯)
        @test opex_fixed(act_cost_node) == FixedProfile(2)
        @test all(opex_fixed(act_cost_node, t_inv) == 2 for t_inv ∈ strategic_periods(𝒯))
        @test issetequal(inputs(act_cost_node), [h2, power])
        @test inputs(act_cost_node, power) == 0.1
        @test inputs(act_cost_node, h2) == 1.1
        @test outputs(act_cost_node) == [h2]
        @test outputs(act_cost_node, h2) == 1
        @test node_data(act_cost_node) == ExtensionData[]

        # New functions of EnergyModelsFlex, including the fallback for a resource that is
        # not included in the activation consumption
        @test EMF.activation_consumption(act_cost_node) == Dict(power => 10)
        @test EMF.activation_consumption(act_cost_node, power) == 10
        @test EMF.activation_consumption(act_cost_node, h2) == 0
    end
end

# Test that all constructors of an `ActivationCostNode` result in the same node
@testset "Constructor methods" begin
    args = (
        "act_cost_node",
        FixedProfile(20),
        FixedProfile(10),
        FixedProfile(2),
        Dict(power => 0.1, h2 => 1.1),
        Dict(h2 => 1),
        1,
        Dict(power => 10),
    )
    fnames = fieldnames(ActivationCostNode)

    # Create the reference node through the inner constructor and test the constructor
    # without the field `data`
    n_ref = ActivationCostNode(args..., ExtensionData[])
    n_def = ActivationCostNode(args...)
    @test all(getproperty(n_def, field) == getproperty(n_ref, field) for field ∈ fnames)
end

# Test that the constraints of an `ActivationCostNode` are correctly implemented
@testset "Constraint implementation" begin
    function act_cost_node_standard_test(m, case)
        # Extract the individual elements
        n = get_nodes(case)[3]
        𝒯 = get_time_struct(case)
        𝒯ᴵⁿᵛ = strategic_periods(𝒯)

        # Reassign the values of the variables
        var_use = value.(m[:cap_use][n, :])
        var_inst = value.(m[:cap_inst][n, :])
        var_on_off = value.(m[:on_off][n, :])
        var_onswitch = value.(m[:onswitch][n, :])
        var_offswitch = value.(m[:offswitch][n, :])
        var_in = value.(m[:flow_in][n, :, :])

        # Test that the binary variables are created for all operational periods
        # - EMB.variables_element(m, 𝒩uc::Vector{UnitCommitmentNode}, 𝒯::TimeStructure, ::EnergyModel)
        bin_vars = [:on_off, :onswitch, :offswitch]
        @test all(length(m[var][n, :]) == length(𝒯) for var ∈ bin_vars)
        @test all(is_binary(m[var][n, t]) for t ∈ 𝒯 for var ∈ bin_vars)

        # Test that the installed capacity is fixed to the capacity and that the node runs
        # either at full capacity or not at all
        # - EMB.constraints_capacity(m, n::ActivationCostNode, 𝒯::TimeStructure, ::EnergyModel)
        @test all(isapprox(var_inst[t], capacity(n, t); atol = TEST_ATOL) for t ∈ 𝒯)
        @test all(
            isapprox(var_use[t], var_on_off[t] * capacity(n, t); atol = TEST_ATOL)
        for t ∈ 𝒯)
        @test all(var_use[t] ≲ var_inst[t] for t ∈ 𝒯)

        # Test that the node cannot switch on and off in the same period and that the
        # switches balance the on-off state between consecutive periods, in which the
        # previous period of the first period of a container is the last period of the
        # strategic period
        # - EMB.constraints_capacity(m, n::ActivationCostNode, 𝒯::TimeStructure, ::EnergyModel)
        @test all(var_onswitch[t] + var_offswitch[t] ≲ 1 for t ∈ 𝒯)
        @test all(
            isapprox(
                var_on_off[t],
                var_on_off[isnothing(t_prev) ? last(t_inv) : t_prev] -
                    var_offswitch[t] + var_onswitch[t];
                atol = TEST_ATOL,
            )
        for t_inv ∈ 𝒯ᴵⁿᵛ for (t_prev, t) ∈ withprev(t_inv))

        # Test that the inlet flows include the activation consumption when switching on
        # - EMB.constraints_flow_in(m, n::ActivationCostNode, 𝒯::TimeStructure, ::EnergyModel)
        @test all(
            isapprox(
                var_in[t, p],
                var_use[t] * inputs(n, p) +
                    var_onswitch[t] * EMF.activation_consumption(n, p);
                atol = TEST_ATOL,
            )
        for t ∈ 𝒯 for p ∈ inputs(n))
    end

    # Create, optimize, and test the model through the standard tests
    act_cost_node_optimize =
        (; kwargs...) ->
            element_optimize(act_cost_node_model, act_cost_node_standard_test; kwargs...)

    @testset "Base case" begin
        # Create and optimize the model
        m, case, modeltype = act_cost_node_optimize()
        n = get_nodes(case)[3]
        el_source = get_nodes(case)[2]
        sink = get_nodes(case)[4]
        𝒯 = get_time_struct(case)
        𝒯ᴵⁿᵛ = strategic_periods(𝒯)

        # Reassign the values of the variables
        var_on_off = value.(m[:on_off][n, :])
        var_onswitch = value.(m[:onswitch][n, :])
        var_offswitch = value.(m[:offswitch][n, :])
        var_in = value.(m[:flow_in][n, :, :])

        # Test the dispatch of the node. It is cyclic within each strategic period, so that
        # the start of a strategic period is independent of the end of the previous one
        # Sp1: Off in period 4 at zero demand, as a restart in period 5 (10 units of power
        #      for 2 h, 600) is cheaper than a surplus of 20 (2000); on in period 6, hence
        #      no switch-on in period 1, where a surplus is cheaper than a deficit
        # Sp2: Off in period 1 without a switch-off, although Sp1 ends on; on in periods
        #      2-4 for the demand of 30; off after the demand
        # - EMB.constraints_capacity(m, n::ActivationCostNode, 𝒯::TimeStructure, ::EnergyModel)
        exp_val = StrategicProfile([
            OperationalProfile([20, 20, 20, 0, 20, 20]),
            OperationalProfile([0, 20, 20, 20, 0, 0]),
        ])
        @test all(
            isapprox(value(m[:cap_use][n, t]), exp_val[t]; atol = TEST_ATOL)
        for t ∈ 𝒯)
        exp_val = StrategicProfile([
            OperationalProfile([1, 1, 1, 0, 1, 1]),
            OperationalProfile([0, 1, 1, 1, 0, 0]),
        ])
        @test all(isapprox(var_on_off[t], exp_val[t]; atol = TEST_ATOL) for t ∈ 𝒯)
        exp_val = StrategicProfile([
            OperationalProfile([0, 0, 0, 0, 1, 0]),
            OperationalProfile([0, 1, 0, 0, 0, 0]),
        ])
        @test all(isapprox(var_onswitch[t], exp_val[t]; atol = TEST_ATOL) for t ∈ 𝒯)
        exp_val = StrategicProfile([
            OperationalProfile([0, 0, 0, 1, 0, 0]),
            OperationalProfile([0, 0, 0, 0, 1, 0]),
        ])
        @test all(isapprox(var_offswitch[t], exp_val[t]; atol = TEST_ATOL) for t ∈ 𝒯)

        # Test the inlet flows, in which the power includes the activation consumption in
        # the switch-on periods
        # Sp1: Switch-on in period 5
        # Sp2: Switch-on in period 2
        # - EMB.constraints_flow_in(m, n::ActivationCostNode, 𝒯::TimeStructure, ::EnergyModel)
        exp_val = StrategicProfile([
            OperationalProfile([22, 22, 22, 0, 22, 22]),
            OperationalProfile([0, 22, 22, 22, 0, 0]),
        ])
        @test all(
            isapprox(var_in[t, h2], exp_val[t]; atol = TEST_ATOL)
        for t ∈ 𝒯)
        exp_val = StrategicProfile([
            OperationalProfile([2, 2, 2, 0, 12, 2]),
            OperationalProfile([0, 12, 2, 2, 0, 0]),
        ])
        @test all(
            isapprox(var_in[t, power], exp_val[t]; atol = TEST_ATOL)
        for t ∈ 𝒯)

        # Test that the activation consumption is added to the flow rate, so that its
        # energy scales with the duration of the switch-on period (2 in both strategic
        # periods) and the costs of the electricity source include it
        # - EMB.constraints_flow_in(m, n::ActivationCostNode, 𝒯::TimeStructure, ::EnergyModel)
        exp_val = StrategicProfile([
            (2 * (1 + 2 + 3 + 2 + 1) + 10 * 2) * 30,
            (2 * (2 + 3 + 1) + 10 * 2) * 30,
        ])
        @test all(
            isapprox(value(m[:opex_var][el_source, t_inv]), exp_val[t_inv]; atol = TEST_ATOL)
        for t_inv ∈ 𝒯ᴵⁿᵛ)

        # Test the surplus from full-capacity operation and the deficits from a demand
        # above the capacity
        # - EMB.constraints_capacity(m, n::ActivationCostNode, 𝒯::TimeStructure, ::EnergyModel)
        exp_val = StrategicProfile([
            OperationalProfile([10, 0, 0, 0, 0, 0]),
            OperationalProfile([0, 0, 0, 0, 0, 0]),
        ])
        @test all(
            isapprox(value(m[:sink_surplus][sink, t]), exp_val[t]; atol = TEST_ATOL)
        for t ∈ 𝒯)
        exp_val = StrategicProfile([
            OperationalProfile([0, 0, 10, 0, 10, 0]),
            OperationalProfile([0, 10, 10, 10, 0, 0]),
        ])
        @test all(
            isapprox(value(m[:sink_deficit][sink, t]), exp_val[t]; atol = TEST_ATOL)
        for t ∈ 𝒯)
    end

    @testset "Without activation consumption" begin
        # Create and optimize the model without activation consumption, in which case the
        # node corresponds to a unit commitment node with free switching
        activation_consumption = Dict{Resource,Real}()
        m, case, modeltype = act_cost_node_optimize(; activation_consumption)
        n = get_nodes(case)[3]
        𝒯 = get_time_struct(case)

        # Test that the power flow corresponds to the conversion only
        # - EMB.constraints_flow_in(m, n::ActivationCostNode, 𝒯::TimeStructure, ::EnergyModel)
        exp_val = StrategicProfile([
            OperationalProfile([2, 2, 2, 0, 2, 2]),
            OperationalProfile([0, 2, 2, 2, 0, 0]),
        ])
        @test all(
            isapprox(value(m[:flow_in][n, t, power]), exp_val[t]; atol = TEST_ATOL)
        for t ∈ 𝒯)
    end

    @testset "Operational scenarios and representative periods" begin
        # Create and optimize the model with 2 operational scenarios and 2 representative
        # periods, in which the node is on throughout the first container and off at the
        # end of the second container
        ops = SimpleTimes(3, 1)
        oscs = OperationalScenarios(2, ops)
        reps = RepresentativePeriods(2, 6, [0.5, 0.5], [ops, ops])
        for (𝒯, prof) ∈ [
            (TwoLevel(1, 1, oscs; op_per_strat = 6.0), ScenarioProfile),
            (TwoLevel(1, 1, reps; op_per_strat = 6.0), RepresentativeProfile),
        ]
            demand = prof([OperationalProfile([20, 20, 20]), OperationalProfile([20, 20, 0])])
            m, case, modeltype = act_cost_node_optimize(; 𝒯, demand)
            n = get_nodes(case)[3]

            # The first period of each container is tied to the last period of the last
            # container (off), hence a switch-on at the start of both containers. This is
            # the current behavior and planned to change
            # - EMB.constraints_capacity(m, n::ActivationCostNode, 𝒯::TimeStructure, ::EnergyModel)
            exp_val = prof([OperationalProfile([1, 1, 1]), OperationalProfile([1, 1, 0])])
            @test all(
                isapprox(value(m[:on_off][n, t]), exp_val[t]; atol = TEST_ATOL)
            for t ∈ 𝒯)
            exp_val = prof([OperationalProfile([1, 0, 0]), OperationalProfile([1, 0, 0])])
            @test all(
                isapprox(value(m[:onswitch][n, t]), exp_val[t]; atol = TEST_ATOL)
            for t ∈ 𝒯)
            exp_val = prof([OperationalProfile([0, 0, 0]), OperationalProfile([0, 0, 1])])
            @test all(
                isapprox(value(m[:offswitch][n, t]), exp_val[t]; atol = TEST_ATOL)
            for t ∈ 𝒯)
        end
    end
end

# Test that an `ActivationCostNode` is read from and written to input files
@testset "Input processing" begin
    @testset "Reading" begin
        case, modeltype = act_cost_node_case()
        case_data = EMInp.CaseData(get_time_struct(case), get_products(case), modeltype)

        # Test that the node is created from the input data
        # - EMInp.create_single_node(node_type::Type{ActivationCostNode}, id, node_data::Dict, case_data::AbstractCaseData, storyline::AbstractStoryline, modeltype::EnergyModel)
        node_data = Dict(
            "type" => "ActivationCostNode",
            "capacity" => 20,
            "OPEX_variable" => 10,
            "OPEX_fixed" => 2,
            "input" => Dict("Power" => 0.1, "H₂" => 1.1),
            "output" => Dict("H₂" => 1),
            "activation_time" => 1,
            "activation_consumption" => Dict("Power" => 10),
        )
        node_type = EMInp.NODE_MAP[node_data["type"]]
        args = (node_data, case_data, BaseStoryline(), modeltype)
        n = EMInp.create_single_node(node_type, "act_cost_node", args...)
        n_ref = get_nodes(case)[3]
        @test typeof(n) == typeof(n_ref)
        @test all(getproperty(n, f) == getproperty(n_ref, f) for f ∈ fieldnames(typeof(n)))
    end

    @testset "Writing" begin
        # Test that the node is written to input files and read again
        # - EMInp.add_additional_fields!(map::OrderedDict{String,Any}, ::ActivationCostNode)
        case, modeltype = act_cost_node_case()
        𝒯 = get_time_struct(case)
        dir = mktempdir()
        create_input_files(case, modeltype, dir; casename = "case_act_cost")
        case_inp, _ = setup_case(dir, OperationalModel, 𝒯, BaseCase("case_act_cost"))
        n = only(filter(n -> n.id == "act_cost_node", get_nodes(case_inp)))
        n_ref = get_nodes(case)[3]
        @test typeof(n) == typeof(n_ref)
        @test capacity(n) == capacity(n_ref)
        @test opex_var(n) == opex_var(n_ref)
        @test opex_fixed(n) == opex_fixed(n_ref)
        @test issetequal(inputs(n), [power, h2])
        @test inputs(n, power) == 0.1
        @test inputs(n, h2) == 1.1
        @test outputs(n) == [h2]
        @test outputs(n, h2) == 1
        @test n.activation_time == 1
        @test EMF.activation_consumption(n) == Dict(power => 10)
        @test isempty(node_data(n))
    end
end

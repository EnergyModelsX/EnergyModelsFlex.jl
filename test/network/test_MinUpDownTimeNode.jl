# Declare all resources of the case
power = ResourceCarrier("Power", 0.0)
product = ResourceCarrier("Product", 0.0)
co2 = ResourceEmit("CO₂", 1.0)

"""
    min_up_down_case(; kwargs...)

Create the `Case` and `modeltype` for the `MinUpDownTimeNode` tests. An electricity source
supplies the node, which delivers a product to a sink. The demand occurs in individual
periods only, so that the minimum up and down times force the node to run at its minimum
load in periods without demand, resulting in a surplus in the sink. The demand of the
second strategic period occurs in the first and last operational period.
"""
function min_up_down_case(;
    𝒯 = TwoLevel(2, 1, SimpleTimes(8, 1); op_per_strat = 8.0),
    cap = FixedProfile(20),
    min_time_up = 2,
    min_time_down = 2,
    load_min = 10,
    load_max = 20,
    data = ExtensionData[],
    demand = StrategicProfile([
        OperationalProfile([0, 20, 0, 0, 20, 20, 0, 0]),
        OperationalProfile([20, 0, 0, 0, 0, 0, 0, 20]),
    ]),
    modeltype = OperationalModel(
        Dict(co2 => FixedProfile(10)),
        Dict(co2 => FixedProfile(0)),
        co2,
    ),
)
    # Define the different resources
    𝒫 = [power, product, co2]

    # Create the nodes
    𝒩 = [
        RefSource(
            "El source",
            FixedProfile(50),
            FixedProfile(10),
            FixedProfile(0),
            Dict(power => 1),
        ),
        MinUpDownTimeNode(
            "production line",
            cap,
            FixedProfile(0),
            FixedProfile(0),
            Dict(power => 1),
            Dict(product => 1),
            min_time_up,
            min_time_down,
            load_min,
            load_max,
            data,
        ),
        RefSink(
            "product demand",
            demand,
            Dict(:surplus => FixedProfile(10), :deficit => FixedProfile(1e4)),
            Dict(product => 1),
        ),
    ]

    # Connect the nodes
    ℒ = [
        Direct("El source-production line", 𝒩[1], 𝒩[2]),
        Direct("production line-product demand", 𝒩[2], 𝒩[3]),
    ]

    # Input data structure
    case = Case(𝒯, 𝒫, [𝒩, ℒ])

    return case, modeltype
end

function min_up_down_model(; kwargs...)
    case, modeltype = min_up_down_case(; kwargs...)
    m = create_model(case, modeltype)
    return m, case, modeltype
end

# Test that the fields of a `MinUpDownTimeNode` are correctly checked
# - EMB.check_node(n::MinUpDownTimeNode, 𝒯::TimeStructure, modeltype::EnergyModel, check_timeprofiles::Bool)
@testset "Check functions" begin
    # Set the global to true to suppress the error message
    EMB.TEST_ENV = true

    # Test that the default checks are called through a negative capacity
    @test_throws AssertionError min_up_down_model(; cap = FixedProfile(-20))

    # Test that the minimum load is positive and not larger than the maximum load
    @test_throws AssertionError min_up_down_model(; load_min = 0)
    @test_throws AssertionError min_up_down_model(; load_min = 10, load_max = 5)

    # Test that the minimum times are positive
    @test_throws AssertionError min_up_down_model(; min_time_up = 0)
    @test_throws AssertionError min_up_down_model(; min_time_down = 0)

    # Test that the minimum times are not longer than a strategic period (8 h)
    @test_throws AssertionError min_up_down_model(; min_time_up = 10)
    @test_throws AssertionError min_up_down_model(; min_time_down = 10)

    # Set the global to false to allow for error messages again
    EMB.TEST_ENV = false
end

# Test that the utility functions of a `MinUpDownTimeNode` return the correct values
@testset "Utility functions" begin
    # Create the node and a time structure for the indexed extraction functions
    𝒯 = TwoLevel(2, 1, SimpleTimes(5, 1))
    line = MinUpDownTimeNode(
        "production line",
        FixedProfile(20),
        FixedProfile(1),
        FixedProfile(2),
        Dict(power => 1),
        Dict(product => 1),
        2,
        2,
        10,
        20,
    )

    @testset "Identification functions" begin
        # Functions of EnergyModelsBase
        @test has_input(line)
        @test has_output(line)
        @test has_capacity(line)
        @test has_opex(line)
        @test !has_emissions(line)
    end

    @testset "Extraction functions" begin
        # Functions of EnergyModelsBase
        @test capacity(line) == FixedProfile(20)
        @test all(capacity(line, t) == 20 for t ∈ 𝒯)
        @test opex_var(line) == FixedProfile(1)
        @test all(opex_var(line, t) == 1 for t ∈ 𝒯)
        @test opex_fixed(line) == FixedProfile(2)
        @test all(opex_fixed(line, t_inv) == 2 for t_inv ∈ strategic_periods(𝒯))
        @test inputs(line) == [power]
        @test inputs(line, power) == 1
        @test outputs(line) == [product]
        @test outputs(line, product) == 1
        @test node_data(line) == ExtensionData[]

        # Functions of EnergyModelsFlex
        @test EMF.min_time_up(line) == 2
        @test EMF.min_time_down(line) == 2
    end
end

# Test that all constructors of a `MinUpDownTimeNode` result in the same node
@testset "Constructor methods" begin
    args = (
        "production line",
        FixedProfile(20),
        FixedProfile(1),
        FixedProfile(2),
        Dict(power => 1),
        Dict(product => 1),
        2,
        2,
        10,
        20,
    )
    fnames = fieldnames(MinUpDownTimeNode)

    # Create the reference node through the inner constructor and test the constructor
    # without the field `data`
    n_ref = MinUpDownTimeNode(args..., ExtensionData[])
    n_def = MinUpDownTimeNode(args...)
    @test all(getproperty(n_def, field) == getproperty(n_ref, field) for field ∈ fnames)
end

# Test that the constraints of a `MinUpDownTimeNode` are correctly implemented
@testset "Constraint implementation" begin
    """
        state_duration(var_on_off, t_inv, i)

    Return the total duration of the consecutive operational periods in which the on-off
    state `var_on_off` remains in the state of the `i`-th operational period of `t_inv`,
    starting from this period and cyclic within `t_inv`.
    """
    function state_duration(var_on_off, t_inv, i)
        ops = circshift(collect(t_inv), 1 - i)
        state = var_on_off[ops[1]]
        dur = 0.0
        for t ∈ ops
            isapprox(var_on_off[t], state; atol = TEST_ATOL) || break
            dur += duration(t)
        end
        return dur
    end

    function min_up_down_standard_test(m, case)
        # Extract the individual elements
        n = get_nodes(case)[2]
        𝒯 = get_time_struct(case)
        𝒯ᴵⁿᵛ = strategic_periods(𝒯)

        # Reassign the values of the variables
        var_use = value.(m[:cap_use][n, :])
        var_on_off = value.(m[:on_off][n, :])
        var_onswitch = value.(m[:onswitch][n, :])
        var_offswitch = value.(m[:offswitch][n, :])

        # Test that the binary variables are created for all operational periods
        # - EMB.variables_element(m, 𝒩uc::Vector{UnitCommitmentNode}, 𝒯::TimeStructure, ::EnergyModel)
        bin_vars = [:on_off, :onswitch, :offswitch]
        @test all(length(m[var][n, :]) == length(𝒯) for var ∈ bin_vars)
        @test all(is_binary(m[var][n, t]) for t ∈ 𝒯 for var ∈ bin_vars)

        # Test that the capacity usage is within the load limits when the node is on, zero
        # when it is off, and limited by the installed capacity
        # - EMB.constraints_capacity(m, n::MinUpDownTimeNode, 𝒯::TimeStructure, ::EnergyModel)
        @test all(var_use[t] ≲ var_on_off[t] * n.load_max for t ∈ 𝒯)
        @test all(var_use[t] ≳ var_on_off[t] * n.load_min for t ∈ 𝒯)
        @test all(var_use[t] ≲ value(m[:cap_inst][n, t]) for t ∈ 𝒯)

        # Test that the node cannot switch on and off in the same period and that the
        # switches balance the on-off state between consecutive periods, in which the
        # operational periods of a strategic period form one cyclic sequence
        # - EMB.constraints_capacity(m, n::MinUpDownTimeNode, 𝒯::TimeStructure, ::EnergyModel)
        @test all(var_onswitch[t] + var_offswitch[t] ≲ 1 for t ∈ 𝒯)
        @test all(
            isapprox(
                var_on_off[t],
                var_on_off[circshift(collect(t_inv), 1)[i]] - var_offswitch[t] +
                    var_onswitch[t];
                atol = TEST_ATOL,
            )
        for t_inv ∈ 𝒯ᴵⁿᵛ for (i, t) ∈ enumerate(t_inv))

        # Test that the node remains on for at least the minimum up time after switching
        # on and off for at least the minimum down time after switching off
        # - EMB.constraints_capacity(m, n::MinUpDownTimeNode, 𝒯::TimeStructure, ::EnergyModel)
        @test all(
            state_duration(var_on_off, t_inv, i) ≳ EMF.min_time_up(n)
        for t_inv ∈ 𝒯ᴵⁿᵛ for (i, t) ∈ enumerate(t_inv) if var_onswitch[t] > 0.5)
        @test all(
            state_duration(var_on_off, t_inv, i) ≳ EMF.min_time_down(n)
        for t_inv ∈ 𝒯ᴵⁿᵛ for (i, t) ∈ enumerate(t_inv) if var_offswitch[t] > 0.5)
    end

    # Create, optimize, and test the model through the standard tests
    min_up_down_optimize =
        (; kwargs...) ->
            element_optimize(min_up_down_model, min_up_down_standard_test; kwargs...)

    @testset "Base case" begin
        # Create and optimize the model
        m, case, modeltype = min_up_down_optimize()
        n = get_nodes(case)[2]
        sink = get_nodes(case)[3]
        𝒯 = get_time_struct(case)
        𝒯ᴵⁿᵛ = strategic_periods(𝒯)

        # Reassign the values of the variables
        var_on_off = value.(m[:on_off][n, :])
        var_onswitch = value.(m[:onswitch][n, :])
        var_offswitch = value.(m[:offswitch][n, :])

        # Test the dispatch of the node. The minimum times are cyclic within each strategic
        # period, independent of the other one
        # Sp1: The up time for the demand in period 2 requires the minimum load in period 1
        #      (cost 200) instead of periods 3 and 4 (cost 400), as a down time of 1 h
        #      before period 5 is too short
        # Sp2: The up time for the demand in period 8 wraps to period 1, which has a demand
        # - EMB.constraints_capacity(m, n::MinUpDownTimeNode, 𝒯::TimeStructure, ::EnergyModel)
        exp_val = StrategicProfile([
            OperationalProfile([1, 1, 0, 0, 1, 1, 0, 0]),
            OperationalProfile([1, 0, 0, 0, 0, 0, 0, 1]),
        ])
        @test all(isapprox(var_on_off[t], exp_val[t]; atol = TEST_ATOL) for t ∈ 𝒯)
        exp_val = StrategicProfile([
            OperationalProfile([1, 0, 0, 0, 1, 0, 0, 0]),
            OperationalProfile([0, 0, 0, 0, 0, 0, 0, 1]),
        ])
        @test all(isapprox(var_onswitch[t], exp_val[t]; atol = TEST_ATOL) for t ∈ 𝒯)
        exp_val = StrategicProfile([
            OperationalProfile([0, 0, 1, 0, 0, 0, 1, 0]),
            OperationalProfile([0, 1, 0, 0, 0, 0, 0, 0]),
        ])
        @test all(isapprox(var_offswitch[t], exp_val[t]; atol = TEST_ATOL) for t ∈ 𝒯)
        exp_val = StrategicProfile([
            OperationalProfile([10, 20, 0, 0, 20, 20, 0, 0]),
            OperationalProfile([20, 0, 0, 0, 0, 0, 0, 20]),
        ])
        @test all(
            isapprox(value(m[:cap_use][n, t]), exp_val[t]; atol = TEST_ATOL)
        for t ∈ 𝒯)

        # Test the resulting surplus in period 1 of the first strategic period
        # - EMB.constraints_capacity(m, n::MinUpDownTimeNode, 𝒯::TimeStructure, ::EnergyModel)
        exp_val = StrategicProfile([
            OperationalProfile([10, 0, 0, 0, 0, 0, 0, 0]),
            OperationalProfile([0, 0, 0, 0, 0, 0, 0, 0]),
        ])
        @test all(
            isapprox(value(m[:sink_surplus][sink, t]), exp_val[t]; atol = TEST_ATOL)
        for t ∈ 𝒯)
    end

    @testset "Minimum times covered by a single period" begin
        # Create and optimize the model with minimum times of 1 h, which every operational
        # period covers on its own
        m, case, modeltype = min_up_down_optimize(; min_time_up = 1, min_time_down = 1)
        n = get_nodes(case)[2]
        sink = get_nodes(case)[3]
        𝒯 = get_time_struct(case)

        # Test the dispatch of the node. Without minimum times beyond the period itself, the
        # node is on only in the periods with demand (sp1) and has no surplus
        # - EMB.constraints_capacity(m, n::MinUpDownTimeNode, 𝒯::TimeStructure, ::EnergyModel)
        exp_val = StrategicProfile([
            OperationalProfile([0, 1, 0, 0, 1, 1, 0, 0]),
            OperationalProfile([1, 0, 0, 0, 0, 0, 0, 1]),
        ])
        @test all(isapprox(value(m[:on_off][n, t]), exp_val[t]; atol = TEST_ATOL) for t ∈ 𝒯)
        exp_val = StrategicProfile([
            OperationalProfile([0, 0, 0, 0, 0, 0, 0, 0]),
            OperationalProfile([0, 0, 0, 0, 0, 0, 0, 0]),
        ])
        @test all(
            isapprox(value(m[:sink_surplus][sink, t]), exp_val[t]; atol = TEST_ATOL)
        for t ∈ 𝒯)
    end

    @testset "Non-uniform durations" begin
        # Create and optimize the model with varying durations of the operational periods
        # and minimum times of 3 h
        ops = [1, 1, 2, 1, 1, 1, 2, 1]
        𝒯 = TwoLevel(1, 1, SimpleTimes(ops); op_per_strat = 10.0)
        demand = OperationalProfile([0, 20, 0, 0, 20, 20, 0, 0])
        m, case, modeltype =
            min_up_down_optimize(; 𝒯, demand, min_time_up = 3, min_time_down = 3)
        n = get_nodes(case)[2]
        sink = get_nodes(case)[3]
        𝒯 = get_time_struct(case)

        # Test the dispatch of the node. Switching off in periods 3 and 4 would require the
        # minimum load in periods 7, 8, and 1 (4 h) for the up times instead of in periods 3
        # and 4 (3 h)
        # - EMB.constraints_capacity(m, n::MinUpDownTimeNode, 𝒯::TimeStructure, ::EnergyModel)
        exp_val = OperationalProfile([0, 1, 1, 1, 1, 1, 0, 0])
        @test all(isapprox(value(m[:on_off][n, t]), exp_val[t]; atol = TEST_ATOL) for t ∈ 𝒯)
        exp_val = OperationalProfile([0, 20, 10, 10, 20, 20, 0, 0])
        @test all(
            isapprox(value(m[:cap_use][n, t]), exp_val[t]; atol = TEST_ATOL)
        for t ∈ 𝒯)
        exp_val = OperationalProfile([0, 0, 10, 10, 0, 0, 0, 0])
        @test all(
            isapprox(value(m[:sink_surplus][sink, t]), exp_val[t]; atol = TEST_ATOL)
        for t ∈ 𝒯)

        # FIXME: The number of periods in the minimum time constraints is calculated from
        #        the durations of the periods following a period, but applied to the periods
        #        preceding it. Hence, the node switches off after an up time of 2 h. Once
        #        fixed, move the case into `min_up_down_optimize` with the expected value
        #        `[0, 1, 1, 0, 0, 0]`
        # - EMB.constraints_capacity(m, n::MinUpDownTimeNode, 𝒯::TimeStructure, ::EnergyModel)
        ops = [1, 1, 2, 1, 1, 2]
        𝒯 = TwoLevel(1, 1, SimpleTimes(ops); op_per_strat = 8.0)
        demand = OperationalProfile([0, 20, 0, 0, 0, 0])
        m, case, modeltype =
            min_up_down_model(; 𝒯, demand, min_time_up = 3, min_time_down = 3)
        set_optimizer(m, OPTIMIZER)
        optimize!(m)
        @test termination_status(m) == MOI.OPTIMAL
        n = get_nodes(case)[2]
        𝒯 = get_time_struct(case)
        exp_val = OperationalProfile([1, 1, 0, 0, 0, 0])
        @test all(isapprox(value(m[:on_off][n, t]), exp_val[t]; atol = TEST_ATOL) for t ∈ 𝒯)
    end

    @testset "Operational scenarios and representative periods" begin
        # Create and optimize the model with 2 operational scenarios and 2 representative
        # periods, in which the demand is at the start of the first container and at the
        # end of the second container
        ops = SimpleTimes(4, 1)
        oscs = OperationalScenarios(2, ops)
        reps = RepresentativePeriods(2, 8, [0.5, 0.5], [ops, ops])
        for (𝒯, prof) ∈ [
            (TwoLevel(1, 1, oscs; op_per_strat = 8.0), ScenarioProfile),
            (TwoLevel(1, 1, reps; op_per_strat = 8.0), RepresentativeProfile),
        ]
            demand = prof([OperationalProfile([20, 20, 0, 0]), OperationalProfile([0, 0, 20, 20])])
            m, case, modeltype = min_up_down_optimize(; 𝒯, demand)
            n = get_nodes(case)[2]

            # Test the dispatch of the node. The containers are chained into one cyclic
            # sequence, so the up time wraps from the end of the second container to the
            # start of the first. This is the current behavior and planned to change
            # - EMB.constraints_capacity(m, n::MinUpDownTimeNode, 𝒯::TimeStructure, ::EnergyModel)
            exp_val = prof([OperationalProfile([1, 1, 0, 0]), OperationalProfile([0, 0, 1, 1])])
            @test all(
                isapprox(value(m[:on_off][n, t]), exp_val[t]; atol = TEST_ATOL)
            for t ∈ 𝒯)
            exp_val = prof([OperationalProfile([0, 0, 0, 0]), OperationalProfile([0, 0, 1, 0])])
            @test all(
                isapprox(value(m[:onswitch][n, t]), exp_val[t]; atol = TEST_ATOL)
            for t ∈ 𝒯)
            exp_val = prof([OperationalProfile([0, 0, 1, 0]), OperationalProfile([0, 0, 0, 0])])
            @test all(
                isapprox(value(m[:offswitch][n, t]), exp_val[t]; atol = TEST_ATOL)
            for t ∈ 𝒯)
        end
    end

    @testset "Investments" begin
        # Create the investment model and the base case for comparison
        modeltype = InvestmentModel(
            Dict(co2 => FixedProfile(10)),
            Dict(co2 => FixedProfile(0)),
            co2,
            0.0,
        )
        m_base, = min_up_down_optimize()

        # Create and optimize the model without an initial capacity and investment potential
        # up to the maximum load
        inv_data = SingleInvData(
            FixedProfile(1e3),
            FixedProfile(20),
            ContinuousInvestment(FixedProfile(0), FixedProfile(20)),
        )
        data = ExtensionData[inv_data]
        m, case, modeltype =
            min_up_down_optimize(; cap = FixedProfile(0), data, modeltype)
        n = get_nodes(case)[2]
        𝒯 = get_time_struct(case)
        𝒯ᴵⁿᵛ = strategic_periods(𝒯)

        # Test the investments in the capacity required for the peak demand
        # Sp1: Investment, as no capacity is installed
        # Sp2: No investment, as the capacity of sp1 remains available
        # - EMB.constraints_capacity(m, n::MinUpDownTimeNode, 𝒯::TimeStructure, ::EnergyModel)
        exp_val = StrategicProfile([20, 0])
        @test all(
            isapprox(value(m[:cap_add][n, t_inv]), exp_val[t_inv]; atol = TEST_ATOL)
        for t_inv ∈ 𝒯ᴵⁿᵛ)
        @test all(isapprox(value(m[:cap_inst][n, t]), 20; atol = TEST_ATOL) for t ∈ 𝒯)
        exp_val = StrategicProfile([1e3 * 20, 0])
        @test all(
            isapprox(value(m[:cap_capex][n, t_inv]), exp_val[t_inv]; atol = TEST_ATOL)
        for t_inv ∈ 𝒯ᴵⁿᵛ)

        # Test that the dispatch is unchanged, so that the objective is the base objective
        # minus the capex
        @test objective_value(m) ≈ objective_value(m_base) - 1e3 * 20
    end
end

# Test that a `MinUpDownTimeNode` is read from and written to input files
@testset "Input processing" begin
    @testset "Reading" begin
        case, modeltype = min_up_down_case()
        case_data = EMInp.CaseData(get_time_struct(case), get_products(case), modeltype)

        # Test that the node is created from the input data
        # - EMInp.create_single_node(node_type::Type{MinUpDownTimeNode}, id, node_data::Dict, case_data::AbstractCaseData, storyline::AbstractStoryline, modeltype::EnergyModel)
        node_data = Dict(
            "type" => "MinUpDownTimeNode",
            "capacity" => 20,
            "OPEX_variable" => 0,
            "OPEX_fixed" => 0,
            "input" => Dict("Power" => 1),
            "output" => Dict("Product" => 1),
            "minimum_time_up" => 2,
            "minimum_time_down" => 2,
            "load_minimum" => 10,
            "load_maximum" => 20,
        )
        node_type = EMInp.NODE_MAP[node_data["type"]]
        args = (node_data, case_data, BaseStoryline(), modeltype)
        n = EMInp.create_single_node(node_type, "production line", args...)
        n_ref = get_nodes(case)[2]
        @test typeof(n) == typeof(n_ref)
        @test all(getproperty(n, f) == getproperty(n_ref, f) for f ∈ fieldnames(typeof(n)))
    end

    @testset "Writing" begin
        # Test that the node is written to input files and read again
        # - EMInp.add_additional_fields!(map::OrderedDict{String,Any}, ::MinUpDownTimeNode)
        case, modeltype = min_up_down_case()
        𝒯 = get_time_struct(case)
        dir = mktempdir()
        create_input_files(case, modeltype, dir; casename = "case_min_up_down")
        case_inp, _ = setup_case(dir, OperationalModel, 𝒯, BaseCase("case_min_up_down"))
        n = only(filter(n -> n.id == "production line", get_nodes(case_inp)))
        n_ref = get_nodes(case)[2]
        @test typeof(n) == typeof(n_ref)
        @test capacity(n) == capacity(n_ref)
        @test opex_var(n) == opex_var(n_ref)
        @test opex_fixed(n) == opex_fixed(n_ref)
        @test inputs(n) == [power]
        @test inputs(n, power) == 1
        @test outputs(n) == [product]
        @test outputs(n, product) == 1
        @test EMF.min_time_up(n) == 2
        @test EMF.min_time_down(n) == 2
        @test n.load_min == 10
        @test n.load_max == 20
        @test isempty(node_data(n))
    end
end

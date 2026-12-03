# Declare all resources of the case
power = ResourceCarrier("Power", 0.0)
co2 = ResourceEmit("CO₂", 1.0)

"""
    load_shift_case(; kwargs...)

Create the `Case` and `modeltype` for the `LoadShiftingNode` tests. A power source with a
price that is low in the periods 1-3 and 16-18, high in the periods 4-6 and 13-15, and
in between otherwise supplies the node. The node has two groups of three load shift
times, `[1, 4, 7]` and `[10, 13, 16]`, in which batches of 10 units over 3 periods can be
shifted, so that the model moves batches from the expensive to the cheap periods.
"""
function load_shift_case(;
    𝒯 = TwoLevel(1, 1, SimpleTimes(18, 1); op_per_strat = 18.0),
    cap = OperationalProfile(
        [25, 25, 25, 15, 15, 15, 15, 15, 15, 15, 15, 15, 35, 35, 35, 15, 15, 15],
    ),
    penalty = Dict(:surplus => FixedProfile(100), :deficit => FixedProfile(1000)),
    input = Dict(power => 1),
    load_shift_times = [1, 4, 7, 10, 13, 16],
    load_shifts_per_period = 2,
    load_shift_duration = 3,
    load_shift_magnitude = 10,
    load_shift_times_per_period = 3,
    price = OperationalProfile([1, 1, 1, 3, 3, 3, 2, 2, 2, 2, 2, 2, 3, 3, 3, 1, 1, 1]),
    cap_src = FixedProfile(50),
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
            cap_src,
            price,
            FixedProfile(0),
            Dict(power => 1),
        ),
        LoadShiftingNode(
            "load shift",
            cap,
            penalty,
            input,
            load_shift_times,
            load_shifts_per_period,
            load_shift_duration,
            load_shift_magnitude,
            load_shift_times_per_period,
        ),
    ]

    # Connect the nodes
    ℒ = [Direct("power source-load shift", 𝒩[1], 𝒩[2])]

    # Input data structure
    case = Case(𝒯, 𝒫, [𝒩, ℒ])

    return case, modeltype
end

function load_shift_model(; kwargs...)
    case, modeltype = load_shift_case(; kwargs...)
    m = create_model(case, modeltype)
    return m, case, modeltype
end

# Test that the fields of a `LoadShiftingNode` are correctly checked
# - EMB.check_node(n::LoadShiftingNode, 𝒯::TimeStructure, ::EnergyModel, ::Bool)
@testset "Check functions" begin
    # Set the global to true to suppress the error message
    EMB.TEST_ENV = true

    # Test that a negative capacity is caught in a later period
    cap = OperationalProfile([fill(25, 17); -25])
    @test_throws AssertionError load_shift_model(; cap)

    # Test that a non-positive input value is caught
    @test_throws AssertionError load_shift_model(; input = Dict(power => 0))

    # Test that a load shift time beyond the time structure is caught
    @test_throws AssertionError load_shift_model(; load_shift_times = [1, 4, 7, 10, 13, 19])

    # Test that a negative load shift magnitude is caught
    @test_throws AssertionError load_shift_model(; load_shift_magnitude = -10)

    # Test that a non-positive load shift duration is caught
    @test_throws AssertionError load_shift_model(; load_shift_duration = 0)

    # Test that a negative number of load shifts per period is caught
    @test_throws AssertionError load_shift_model(; load_shifts_per_period = -1)

    # Test that a load shift time below 1 is caught
    @test_throws AssertionError load_shift_model(; load_shift_times = [0, 4, 7, 10, 13, 16])

    # Test that a batch extending beyond the time structure is caught
    @test_throws AssertionError load_shift_model(; load_shift_times = [1, 4, 7, 10, 13, 17])

    # Test that a non-positive number of load shift times per period is caught
    @test_throws AssertionError load_shift_model(; load_shift_times_per_period = 0)

    # Test that overlapping batches are caught
    @test_throws AssertionError load_shift_model(; load_shift_times = [1, 2, 3, 10, 13, 16])

    # Test that the default checks of a `Sink` are called through a missing penalty key
    @test_throws AssertionError load_shift_model(; penalty = Dict(:surplus => FixedProfile(100)))

    # Set the global to false to allow for error messages again
    EMB.TEST_ENV = false
end

# Test that the utility functions of a `LoadShiftingNode` return the correct values
@testset "Utility functions" begin
    # Create the node and a time structure for the indexed extraction functions
    𝒯 = TwoLevel(2, 1, SimpleTimes(5, 1))
    load_shift_node = LoadShiftingNode(
        "load shift",
        FixedProfile(25),
        Dict(:surplus => FixedProfile(100), :deficit => FixedProfile(1000)),
        Dict(power => 1),
        [1, 4, 7, 10, 13, 16],
        2,
        3,
        10,
        3,
    )

    @testset "Identification functions" begin
        # Functions of EnergyModelsBase
        @test has_input(load_shift_node)
        @test !has_output(load_shift_node)
        @test has_capacity(load_shift_node)
        @test has_opex(load_shift_node)
        @test !has_emissions(load_shift_node)
    end

    @testset "Extraction functions" begin
        # Functions of EnergyModelsBase
        @test capacity(load_shift_node) == FixedProfile(25)
        @test all(capacity(load_shift_node, t) == 25 for t ∈ 𝒯)
        @test inputs(load_shift_node) == [power]
        @test inputs(load_shift_node, power) == 1
        @test outputs(load_shift_node) == Resource[]
        @test surplus_penalty(load_shift_node) == FixedProfile(100)
        @test all(surplus_penalty(load_shift_node, t) == 100 for t ∈ 𝒯)
        @test deficit_penalty(load_shift_node) == FixedProfile(1000)
        @test all(deficit_penalty(load_shift_node, t) == 1000 for t ∈ 𝒯)
        @test node_data(load_shift_node) == ExtensionData[]
    end
end

# Test that all constructors of a `LoadShiftingNode` result in the same node
@testset "Constructor methods" begin
    args = (
        "load shift",
        FixedProfile(25),
        Dict(:surplus => FixedProfile(100), :deficit => FixedProfile(1000)),
        Dict(power => 1),
        [1, 4, 7, 10, 13, 16],
        2,
        3,
        10,
        3,
    )
    fnames = fieldnames(LoadShiftingNode)

    # Create the reference node through the inner constructor and test the constructor
    # without the field `data`
    n_ref = LoadShiftingNode(args..., ExtensionData[])
    n_def = LoadShiftingNode(args...)
    @test all(getproperty(n_def, field) == getproperty(n_ref, field) for field ∈ fnames)
end

# Test that the constraints of a `LoadShiftingNode` are correctly implemented
@testset "Constraint implementation" begin
    function load_shift_standard_test(m, case)
        # Extract the individual elements
        n = get_nodes(case)[2]
        𝒯 = get_time_struct(case)
        ops = collect(𝒯)
        ls_times = ops[n.load_shift_times]
        lstpp = n.load_shift_times_per_period
        groups = [
            ls_times[i:(i+lstpp-1)] for i ∈ 1:lstpp:(length(ls_times)-lstpp+1)
        ]

        # Reassign the values of the variables
        var_inst = value.(m[:cap_inst][n, :])
        var_shifted = value.(m[:load_shifted][n, :])
        var_from = value.(m[:load_shift_from][n, :])
        var_to = value.(m[:load_shift_to][n, :])

        # Test that the integer variables are created for the load shift times only and
        # the continuous variable for all operational periods
        # - EMB.variables_element(m, 𝒩ᴸˢ::Vector{<:LoadShiftingNode}, 𝒯::TimeStructure, ::EnergyModel)
        int_vars = [:load_shift_from, :load_shift_to]
        @test all(length(m[var][n, :]) == length(ls_times) for var ∈ int_vars)
        @test all(is_integer(m[var][n, t]) for t ∈ ls_times for var ∈ int_vars)
        @test all(lower_bound(m[var][n, t]) == 0 for t ∈ ls_times for var ∈ int_vars)
        @test length(m[:load_shifted][n, :]) == length(𝒯)

        # Test that the capacity usage is the original demand plus the shifted load
        # - EMB.constraints_capacity(m, n::LoadShiftingNode, 𝒯::TimeStructure, ::EnergyModel)
        @test all(isapprox(var_inst[t], capacity(n, t); atol = TEST_ATOL) for t ∈ 𝒯)
        @test all(
            isapprox(value(m[:cap_use][n, t]), var_inst[t] + var_shifted[t]; atol = TEST_ATOL)
        for t ∈ 𝒯)

        # Test that the number of load shifts is limited and balanced within each complete
        # group of load shift times
        # - EMB.constraints_capacity(m, n::LoadShiftingNode, 𝒯::TimeStructure, ::EnergyModel)
        @test all(
            sum(var_int[t] for t ∈ group) ≲ n.load_shifts_per_period
        for group ∈ groups for var_int ∈ [var_from, var_to])
        @test all(
            isapprox(
                sum(var_from[t] for t ∈ group),
                sum(var_to[t] for t ∈ group);
                atol = TEST_ATOL,
            )
        for group ∈ groups)

        # Test that the shifted load is given by the net number of batches at the load
        # shift time throughout the duration of the batch and fixed to 0 in all other
        # periods
        # - EMB.constraints_capacity(m, n::LoadShiftingNode, 𝒯::TimeStructure, ::EnergyModel)
        net_batches(k) = var_to[ops[k]] - var_from[ops[k]]
        shift_idx = [k + i for k ∈ n.load_shift_times for i ∈ 0:(n.load_shift_duration-1)]
        ops_fix = [t for (k, t) ∈ enumerate(ops) if k ∉ shift_idx]
        @test all(
            isapprox(
                var_shifted[ops[k+i]],
                n.load_shift_magnitude * net_batches(k);
                atol = TEST_ATOL,
            )
        for k ∈ n.load_shift_times for i ∈ 0:(n.load_shift_duration-1))
        @test all(!is_fixed(m[:load_shifted][n, ops[k]]) for k ∈ shift_idx)
        @test all(is_fixed(m[:load_shifted][n, t]) for t ∈ ops_fix)
        @test all(var_shifted[t] == 0 for t ∈ ops_fix)

        # Test that the surplus and deficit are 0, as they are only penalized and not part
        # of the capacity balance. This is the current behavior and planned to change
        # - EMB.constraints_capacity(m, n::LoadShiftingNode, 𝒯::TimeStructure, ::EnergyModel)
        @test all(isapprox(value(m[:sink_surplus][n, t]), 0; atol = TEST_ATOL) for t ∈ 𝒯)
        @test all(isapprox(value(m[:sink_deficit][n, t]), 0; atol = TEST_ATOL) for t ∈ 𝒯)
    end

    # Create, optimize, and test the model through the standard tests
    load_shift_optimize =
        (; kwargs...) ->
            element_optimize(load_shift_model, load_shift_standard_test; kwargs...)

    @testset "Base case" begin
        # Create and optimize the model with a single strategic period
        m, case, modeltype = load_shift_optimize()
        n = get_nodes(case)[2]
        𝒯 = get_time_struct(case)
        ls_times = collect(𝒯)[n.load_shift_times]

        # Both batches of a group go to its cheapest slot, from its most expensive slot
        # unless a second batch makes the usage negative (4-6: 15 - 20 < 0, hence 7-9)
        # - EMB.constraints_capacity(m, n::LoadShiftingNode, 𝒯::TimeStructure, ::EnergyModel)
        exp_val = OperationalProfile(
            [45, 45, 45, 5, 5, 5, 5, 5, 5, 15, 15, 15, 15, 15, 15, 35, 35, 35],
        )
        @test all(
            isapprox(value(m[:cap_use][n, t]), exp_val[t]; atol = TEST_ATOL)
        for t ∈ 𝒯)
        exp_val = OperationalProfile(
            [20, 20, 20, -10, -10, -10, -10, -10, -10, 0, 0, 0, -20, -20, -20, 20, 20, 20],
        )
        @test all(
            isapprox(value(m[:load_shifted][n, t]), exp_val[t]; atol = TEST_ATOL)
        for t ∈ 𝒯)
        exp_val = OperationalProfile([2, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 2, 0, 0])
        @test all(
            isapprox(value(m[:load_shift_to][n, t]), exp_val[t]; atol = TEST_ATOL)
        for t ∈ ls_times)
        exp_val = OperationalProfile([0, 0, 0, 1, 0, 0, 1, 0, 0, 0, 0, 0, 2, 0, 0, 0, 0, 0])
        @test all(
            isapprox(value(m[:load_shift_from][n, t]), exp_val[t]; atol = TEST_ATOL)
        for t ∈ ls_times)
    end

    @testset "Single load shift per group" begin
        # Create and optimize the model with a single load shift per group
        m, case, modeltype = load_shift_optimize(; load_shifts_per_period = 1)
        n = get_nodes(case)[2]
        𝒯 = get_time_struct(case)

        # One batch per group, from the most expensive to the cheapest slot
        # - EMB.constraints_capacity(m, n::LoadShiftingNode, 𝒯::TimeStructure, ::EnergyModel)
        exp_val = OperationalProfile(
            [35, 35, 35, 5, 5, 5, 15, 15, 15, 15, 15, 15, 25, 25, 25, 25, 25, 25],
        )
        @test all(
            isapprox(value(m[:cap_use][n, t]), exp_val[t]; atol = TEST_ATOL)
        for t ∈ 𝒯)
    end

    @testset "Trailing load shift times" begin
        # Create and optimize the model with a load shift time that is not part of a
        # complete group
        m, case, modeltype = load_shift_optimize(; load_shift_times = [1, 4, 7, 10])
        n = get_nodes(case)[2]
        𝒯 = get_time_struct(case)

        # FIXME: The load shift time 10 is in no complete group, so its variables are
        #        unconstrained and a batch is removed from 10-12 without being added
        #        elsewhere. This is the current behavior and planned to change
        # - EMB.constraints_capacity(m, n::LoadShiftingNode, 𝒯::TimeStructure, ::EnergyModel)
        exp_val = OperationalProfile(
            [45, 45, 45, 5, 5, 5, 5, 5, 5, 5, 5, 5, 35, 35, 35, 15, 15, 15],
        )
        @test all(
            isapprox(value(m[:cap_use][n, t]), exp_val[t]; atol = TEST_ATOL)
        for t ∈ 𝒯)
    end

    @testset "Multiple strategic periods" begin
        # Create and optimize the model with 2 strategic periods and the default load
        # shift times
        𝒯 = TwoLevel(2, 1, SimpleTimes(18, 1); op_per_strat = 18.0)
        m, case, modeltype = load_shift_optimize(; 𝒯)
        n = get_nodes(case)[2]

        # FIXME: The load shift times index `collect(𝒯)`, so the default times only reach
        #        Sp1. This is the current behavior and planned to change
        # - EMB.constraints_capacity(m, n::LoadShiftingNode, 𝒯::TimeStructure, ::EnergyModel)
        exp_val = StrategicProfile([
            OperationalProfile(
                [45, 45, 45, 5, 5, 5, 5, 5, 5, 15, 15, 15, 15, 15, 15, 35, 35, 35],
            ),
            OperationalProfile(
                [25, 25, 25, 15, 15, 15, 15, 15, 15, 15, 15, 15, 35, 35, 35, 15, 15, 15],
            ),
        ])
        @test all(
            isapprox(value(m[:cap_use][n, t]), exp_val[t]; atol = TEST_ATOL)
        for t ∈ 𝒯)

        # Create and optimize the model with a group of load shift times crossing the
        # boundary between the strategic periods and an expensive start of the second
        # strategic period
        price = StrategicProfile([
            OperationalProfile([1, 1, 1, 3, 3, 3, 2, 2, 2, 2, 2, 2, 3, 3, 3, 1, 1, 1]),
            OperationalProfile([3, 3, 3, 2, 2, 2, 2, 2, 2, 2, 2, 2, 3, 3, 3, 1, 1, 1]),
        ])
        load_shift_times = [16, 19, 22]
        m, case, modeltype = load_shift_optimize(; 𝒯, price, load_shift_times)
        n = get_nodes(case)[2]

        # FIXME: The group moves both batches between the strategic periods, from the most
        #        expensive slot (Sp2: 1-3) to the cheapest (Sp1: 16-18). This is the current
        #        behavior and planned to change
        # - EMB.constraints_capacity(m, n::LoadShiftingNode, 𝒯::TimeStructure, ::EnergyModel)
        exp_val = StrategicProfile([
            OperationalProfile(
                [25, 25, 25, 15, 15, 15, 15, 15, 15, 15, 15, 15, 35, 35, 35, 35, 35, 35],
            ),
            OperationalProfile(
                [5, 5, 5, 15, 15, 15, 15, 15, 15, 15, 15, 15, 35, 35, 35, 15, 15, 15],
            ),
        ])
        @test all(
            isapprox(value(m[:cap_use][n, t]), exp_val[t]; atol = TEST_ATOL)
        for t ∈ 𝒯)
    end

    @testset "Non-uniform durations" begin
        # Create and optimize the model with varying durations of the operational periods
        ops = [2, 2, 2, 1, 1, 1, 2, 2, 2, 2, 2, 2, 1, 1, 1, 2, 2, 2]
        𝒯 = TwoLevel(1, 1, SimpleTimes(ops); op_per_strat = 30.0)
        m, case, modeltype = load_shift_optimize(; 𝒯)
        n = get_nodes(case)[2]

        # FIXME: The magnitude is a rate, so a batch from 10-12 (duration 2, price 2) saves
        #        more than one from 13-15 (duration 1, price 3), but 10-12 can only give one
        #        batch (15 < 20). This is the current behavior and planned to change
        # - EMB.constraints_capacity(m, n::LoadShiftingNode, 𝒯::TimeStructure, ::EnergyModel)
        exp_val = OperationalProfile(
            [45, 45, 45, 5, 5, 5, 5, 5, 5, 5, 5, 5, 25, 25, 25, 35, 35, 35],
        )
        @test all(
            isapprox(value(m[:cap_use][n, t]), exp_val[t]; atol = TEST_ATOL)
        for t ∈ 𝒯)

        # FIXME: The shifted energy is not conserved, as only 4-6 and 13-15 have a duration
        #        of 1, giving 3 * (20 * 2 - 10 - 10 * 2 - 10 * 2 - 10 + 20 * 2). This is the
        #        current behavior and planned to change
        # - EMB.constraints_capacity(m, n::LoadShiftingNode, 𝒯::TimeStructure, ::EnergyModel)
        @test sum(value(m[:load_shifted][n, t]) * duration(t) for t ∈ 𝒯) ≈ 60
    end

    @testset "Operational scenarios and representative periods" begin
        # Create and optimize the model with 2 operational scenarios and 2 representative
        # periods, in which the demand and the price of the base case are split between
        # the two containers
        ops = SimpleTimes(9, 1)
        oscs = OperationalScenarios(2, ops)
        reps = RepresentativePeriods(2, 18, [0.5, 0.5], [ops, ops])
        for (𝒯, prof) ∈ [
            (TwoLevel(1, 1, oscs; op_per_strat = 18.0), ScenarioProfile),
            (TwoLevel(1, 1, reps; op_per_strat = 18.0), RepresentativeProfile),
        ]
            cap = prof([
                OperationalProfile([25, 25, 25, 15, 15, 15, 15, 15, 15]),
                OperationalProfile([15, 15, 15, 35, 35, 35, 15, 15, 15]),
            ])
            price = prof([
                OperationalProfile([1, 1, 1, 3, 3, 3, 2, 2, 2]),
                OperationalProfile([2, 2, 2, 3, 3, 3, 1, 1, 1]),
            ])
            m, case, modeltype = load_shift_optimize(; 𝒯, cap, price)
            n = get_nodes(case)[2]

            # FIXME: The load shift times index both containers consecutively, so the group
            #        [10, 13, 16] acts in the second one. This is the current behavior and
            #        planned to change
            # - EMB.constraints_capacity(m, n::LoadShiftingNode, 𝒯::TimeStructure, ::EnergyModel)
            exp_val = prof([
                OperationalProfile([45, 45, 45, 5, 5, 5, 5, 5, 5]),
                OperationalProfile([15, 15, 15, 15, 15, 15, 35, 35, 35]),
            ])
            @test all(
                isapprox(value(m[:cap_use][n, t]), exp_val[t]; atol = TEST_ATOL)
            for t ∈ 𝒯)
        end
    end

    @testset "Insufficient supply" begin
        # Create and optimize the model with a source capacity below the demand in the
        # periods 1-3 and 13-15 without the standard tests, as the model is infeasible. Load
        # shifting cannot help, as an added batch exceeds the source capacity in every
        # destination (15 + 10 > 20)
        m, = load_shift_model(; cap_src = FixedProfile(20))
        set_optimizer(m, OPTIMIZER)
        optimize!(m)

        # FIXME: The deficit is not part of the capacity balance, so the shortage makes the
        #        model infeasible. This is the current behavior and planned to change
        # - EMB.constraints_capacity(m, n::LoadShiftingNode, 𝒯::TimeStructure, ::EnergyModel)
        @test termination_status(m) == MOI.INFEASIBLE
    end
end

# Test that a `LoadShiftingNode` is read from and written to input files
@testset "Input processing" begin
    @testset "Reading" begin
        case, modeltype = load_shift_case()
        𝒯 = get_time_struct(case)
        case_data = EMInp.CaseData(𝒯, get_products(case), modeltype)

        # Test that the node is created from the input data
        # - EMInp.create_single_node(node_type::Type{LoadShiftingNode}, id, node_data::Dict, case_data::AbstractCaseData, storyline::AbstractStoryline, modeltype::EnergyModel)
        node_data = Dict(
            "type" => "LoadShiftingNode",
            "capacity" => Dict(
                "type" => "operational",
                "values" => [
                    25, 25, 25, 15, 15, 15, 15, 15, 15, 15, 15, 15, 35, 35, 35, 15, 15, 15,
                ],
            ),
            "penalty_surplus" => 100,
            "penalty_deficit" => 1000,
            "input" => Dict("Power" => 1),
            "load_shift_times" => [1, 4, 7, 10, 13, 16],
            "load_shifts_per_period" => 2,
            "load_shift_duration" => 3,
            "load_shift_magnitude" => 10,
            "load_shift_times_per_period" => 3,
        )
        node_type = EMInp.NODE_MAP[node_data["type"]]
        args = (node_data, case_data, BaseStoryline(), modeltype)
        n = EMInp.create_single_node(node_type, "load shift", args...)
        n_ref = get_nodes(case)[2]
        @test typeof(n) == typeof(n_ref)
        @test all(
            getproperty(n, f) == getproperty(n_ref, f)
        for f ∈ fieldnames(typeof(n)) if f ≠ :cap)
        @test all(capacity(n, t) == capacity(n_ref, t) for t ∈ 𝒯)
    end

    @testset "Writing" begin
        # Test that the node is written to input files and read again
        # - EMInp.add_additional_fields!(map::OrderedDict{String,Any}, ::LoadShiftingNode)
        case, modeltype = load_shift_case()
        𝒯 = get_time_struct(case)
        dir = mktempdir()
        create_input_files(case, modeltype, dir; casename = "case_load_shift")
        case_inp, _ = setup_case(dir, OperationalModel, 𝒯, BaseCase("case_load_shift"))
        n = only(filter(n -> n.id == "load shift", get_nodes(case_inp)))
        n_ref = get_nodes(case)[2]
        @test typeof(n) == typeof(n_ref)
        @test all(capacity(n, t) == capacity(n_ref, t) for t ∈ 𝒯)
        @test surplus_penalty(n) == surplus_penalty(n_ref)
        @test deficit_penalty(n) == deficit_penalty(n_ref)
        @test inputs(n) == [power]
        @test inputs(n, power) == 1
        @test n.load_shift_times == [1, 4, 7, 10, 13, 16]
        @test n.load_shifts_per_period == 2
        @test n.load_shift_duration == 3
        @test n.load_shift_magnitude == 10
        @test n.load_shift_times_per_period == 3
        @test isempty(node_data(n))
    end
end

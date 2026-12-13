# Declare all resources of the case
power = ResourceCarrier("Power", 0.0)
aux = ResourceCarrier("Auxiliary", 0.0)
co2 = ResourceEmit("CO₂", 1.0)

"""
    stor_eff_case(; kwargs...)

Create the `Case` and `modeltype` for the `StorageEfficiency` tests. A power source that is
only available in the first two operational periods supplies a sink directly and charges
the storage, which requires an auxiliary resource for charging and covers the demand of the
remaining periods. The charge and discharge efficiencies differ to distinguish them. In the
second strategic period, the level capacity limits the stored energy to the demand, so that
the sink has a deficit caused by the discharge efficiency.
"""
function stor_eff_case(;
    𝒯 = TwoLevel(2, 1, SimpleTimes([2, 1, 1, 2, 1]); op_per_strat = 7.0),
    level = StorCapOpex(FixedProfile(5), FixedProfile(0), FixedProfile(0)),
    input = Dict(power => 0.94, aux => 0.05),
    output = Dict(power => 0.96),
    modeltype = OperationalModel(
        Dict(co2 => FixedProfile(100)),
        Dict(co2 => FixedProfile(0)),
        co2,
    ),
)
    # Define the different resources
    𝒫 = [power, aux, co2]

    # Create the nodes
    𝒩 = [
        RefSource(
            "power source",
            OperationalProfile([5, 5, 0, 0, 0]),
            OperationalProfile([5, 10, 0, 0, 0]),
            FixedProfile(0),
            Dict(power => 1),
        ),
        RefSource(
            "auxiliary source",
            FixedProfile(100),
            FixedProfile(0),
            FixedProfile(0),
            Dict(aux => 1),
        ),
        StorageEfficiency{CyclicStrategic}(
            "storage",
            StorCapOpex(FixedProfile(2), FixedProfile(0), FixedProfile(0)),
            level,
            power,
            input,
            output,
        ),
        RefSink(
            "power demand",
            StrategicProfile([FixedProfile(1), OperationalProfile([2, 2, 0, 0, 5])]),
            Dict(:surplus => FixedProfile(1), :deficit => FixedProfile(1e4)),
            Dict(power => 1),
        ),
    ]

    # Connect the nodes
    ℒ = [
        Direct("power source-storage", 𝒩[1], 𝒩[3]),
        Direct("auxiliary source-storage", 𝒩[2], 𝒩[3]),
        Direct("power source-power demand", 𝒩[1], 𝒩[4]),
        Direct("storage-power demand", 𝒩[3], 𝒩[4]),
    ]

    # Input data structure
    case = Case(𝒯, 𝒫, [𝒩, ℒ])

    return case, modeltype
end

function stor_eff_model(; kwargs...)
    case, modeltype = stor_eff_case(; kwargs...)
    m = create_model(case, modeltype)
    return m, case, modeltype
end

# Test that the fields of a `StorageEfficiency` are correctly checked
# - EMB.check_node(n::StorageEfficiency, 𝒯::TimeStructure, modeltype::EnergyModel, check_timeprofiles::Bool)
@testset "Check functions" begin
    # Set the global to true to suppress the error message
    EMB.TEST_ENV = true

    # Test that the default checks are called through a negative level capacity
    level = StorCapOpex(FixedProfile(-5), FixedProfile(0), FixedProfile(0))
    @test_throws AssertionError stor_eff_model(; level)

    # Test that the dictionary `output` can only include the stored resource
    @test_throws AssertionError stor_eff_model(; output = Dict(power => 0.96, aux => 0.02))

    # Test that the charge efficiency is positive and not larger than 1
    @test_throws AssertionError stor_eff_model(; input = Dict(power => 0, aux => 0.05))
    @test_throws AssertionError stor_eff_model(; input = Dict(power => 1.1, aux => 0.05))

    # Test that the discharge efficiency is positive and not larger than 1
    @test_throws AssertionError stor_eff_model(; output = Dict(power => 0))
    @test_throws AssertionError stor_eff_model(; output = Dict(power => 1.1))

    # Set the global to false to allow for error messages again
    EMB.TEST_ENV = false
end

# Test that the utility functions of a `StorageEfficiency` return the correct values
@testset "Utility functions" begin
    # Create the node
    stor = StorageEfficiency{CyclicStrategic}(
        "storage",
        StorCapOpex(FixedProfile(2), FixedProfile(1), FixedProfile(1e3)),
        StorCapOpex(FixedProfile(5), FixedProfile(2), FixedProfile(4e3)),
        power,
        Dict(power => 0.94, aux => 0.05),
        Dict(power => 0.96),
        ExtensionData[],
    )

    @testset "Identification functions" begin
        # Functions of EnergyModelsBase
        @test has_input(stor)
        @test has_output(stor)
        @test !has_capacity(stor)
        @test has_opex(stor)
        @test !has_emissions(stor)
        @test has_charge(stor)
        @test EMB.has_charge_cap(stor)
        @test EMB.has_charge_OPEX_fixed(stor)
        @test EMB.has_charge_OPEX_var(stor)
        @test !has_discharge(stor)
        @test !EMB.has_discharge_cap(stor)
        @test !EMB.has_discharge_OPEX_fixed(stor)
        @test !EMB.has_discharge_OPEX_var(stor)
        @test EMB.has_level_OPEX_fixed(stor)
        @test EMB.has_level_OPEX_var(stor)
    end

    @testset "Extraction functions" begin
        # Functions of EnergyModelsBase
        @test charge(stor) == StorCapOpex(FixedProfile(2), FixedProfile(1), FixedProfile(1e3))
        @test level(stor) == StorCapOpex(FixedProfile(5), FixedProfile(2), FixedProfile(4e3))
        @test storage_resource(stor) == power
        @test issetequal(inputs(stor), [power, aux])
        @test inputs(stor, power) == 0.94
        @test inputs(stor, aux) == 0.05
        @test outputs(stor) == [power]
        @test outputs(stor, power) == 0.96
        @test node_data(stor) == ExtensionData[]
    end
end

# Test that all constructors of a `StorageEfficiency` result in the same node
@testset "Constructor methods" begin
    args = (
        "storage",
        StorCapOpex(FixedProfile(2), FixedProfile(1), FixedProfile(1e3)),
        StorCapOpex(FixedProfile(5), FixedProfile(2), FixedProfile(4e3)),
        power,
        Dict(power => 0.94, aux => 0.05),
        Dict(power => 0.96),
    )
    fnames = fieldnames(StorageEfficiency)

    # Create the reference node through the inner constructor and test the constructor
    # without the field `data`
    n_ref = StorageEfficiency{CyclicStrategic}(args..., ExtensionData[])
    n_def = StorageEfficiency{CyclicStrategic}(args...)
    @test all(getproperty(n_def, field) == getproperty(n_ref, field) for field ∈ fnames)
end

# Test that the constraints of a `StorageEfficiency` are correctly implemented
@testset "Constraint implementation" begin
    function stor_eff_standard_test(m, case)
        # Extract the individual elements
        n = get_nodes(case)[3]
        𝒯 = get_time_struct(case)
        p_stor = storage_resource(n)
        𝒫ᵃᵈᵈ = setdiff(inputs(n), [p_stor])

        # Reassign the values of the variables
        var_in = value.(m[:flow_in][n, :, :])

        # Test that the charge usage is the inlet flow of the stored resource scaled with
        # its conversion factor and that the additional inlet flows are proportional to it
        # - EMB.constraints_flow_in(m, n::StorageEfficiency, 𝒯::TimeStructure, ::EnergyModel)
        @test all(
            isapprox(
                value(m[:stor_charge_use][n, t]),
                var_in[t, p_stor] * inputs(n, p_stor);
                atol = TEST_ATOL,
            )
        for t ∈ 𝒯)
        @test all(
            isapprox(var_in[t, p], var_in[t, p_stor] * inputs(n, p); atol = TEST_ATOL)
        for t ∈ 𝒯, p ∈ 𝒫ᵃᵈᵈ)

        # Test that the outlet flow of the stored resource is the discharge usage scaled
        # with its conversion factor
        # - EMB.constraints_flow_out(m, n::StorageEfficiency, 𝒯::TimeStructure, ::EnergyModel)
        @test all(
            isapprox(
                value(m[:flow_out][n, t, p_stor]),
                value(m[:stor_discharge_use][n, t]) * outputs(n, p_stor);
                atol = TEST_ATOL,
            )
        for t ∈ 𝒯)
    end

    # Create, optimize, and test the model through the standard tests
    stor_eff_optimize =
        (; kwargs...) ->
            element_optimize(stor_eff_model, stor_eff_standard_test; kwargs...)

    @testset "Base case" begin
        # Create and optimize the model
        m, case, modeltype = stor_eff_optimize()
        n = get_nodes(case)[3]
        sink = get_nodes(case)[4]
        𝒯 = get_time_struct(case)

        # Test the charging of the storage. The charge capacity of 2 is used fully in
        # period 1 (2 h, price of 5 compared to 10 in period 2)
        # Sp1: Energy of 4 / 0.96 for the demand of 1 in periods 3 to 5 (4 h)
        # Sp2: Level capacity of 5 binding (the demand of 5 in period 5 requires 5 / 0.96)
        # - EMB.constraints_flow_in(m, n::StorageEfficiency, 𝒯::TimeStructure, ::EnergyModel)
        exp_charge = StrategicProfile([
            OperationalProfile([2, 4 / 0.96 - 4, 0, 0, 0]),
            OperationalProfile([2, 1, 0, 0, 0]),
        ])
        @test all(
            isapprox(value(m[:stor_charge_use][n, t]), exp_charge[t]; atol = TEST_ATOL)
        for t ∈ 𝒯)
        exp_val = Dict(
            power => t -> exp_charge[t] / 0.94,
            aux => t -> exp_charge[t] / 0.94 * 0.05,
        )
        @test all(
            isapprox(value(m[:flow_in][n, t, p]), exp_val[p](t); atol = TEST_ATOL)
        for t ∈ 𝒯, p ∈ inputs(n))

        # Test the discharging of the storage
        # Sp1: Demand of 1 in periods 3 to 5
        # Sp2: Full level of 5 discharged for the demand in period 5
        # - EMB.constraints_flow_out(m, n::StorageEfficiency, 𝒯::TimeStructure, ::EnergyModel)
        exp_discharge = StrategicProfile([
            OperationalProfile([0, 0, 1, 1, 1] / 0.96),
            OperationalProfile([0, 0, 0, 0, 5]),
        ])
        @test all(
            isapprox(
                value(m[:stor_discharge_use][n, t]),
                exp_discharge[t];
                atol = TEST_ATOL,
            )
        for t ∈ 𝒯)
        @test all(
            isapprox(
                value(m[:flow_out][n, t, power]),
                exp_discharge[t] * 0.96;
                atol = TEST_ATOL,
            )
        for t ∈ 𝒯)

        # Test the resulting deficit in the sink
        # Sp1: Demand covered by the storage
        # Sp2: Discharge efficiency applied to the full level in period 5
        # - EMB.constraints_flow_out(m, n::StorageEfficiency, 𝒯::TimeStructure, ::EnergyModel)
        exp_val = StrategicProfile([
            OperationalProfile([0, 0, 0, 0, 0]),
            OperationalProfile([0, 0, 0, 0, 5 - 5 * 0.96]),
        ])
        @test all(
            isapprox(value(m[:sink_deficit][sink, t]), exp_val[t]; atol = TEST_ATOL)
        for t ∈ 𝒯)
    end
end

# Test that a `StorageEfficiency` is read from and written to input files
@testset "Input processing" begin
    @testset "Reading" begin
        case, modeltype = stor_eff_case()
        case_data = EMInp.CaseData(get_time_struct(case), get_products(case), modeltype)

        # Test that the node is created from the input data without a warning through the
        # method for a `Storage`
        # - EMInp.create_single_node(node_type::Type{<:Storage{T} where T}, id, node_data::Dict, case_data::AbstractCaseData, storyline::AbstractStoryline, modeltype::EnergyModel)
        # - EMInp._warn_type(::Type{StorageEfficiency}, ::Type{RefStorage}, ::Any)
        node_data = Dict(
            "type" => "StorageEfficiency",
            "storage_behavior" => "CyclicStrategic",
            "charge_parameters_type" => "StorCapOpex",
            "charge_capacity" => 2,
            "charge_OPEX_variable" => 0,
            "charge_OPEX_fixed" => 0,
            "level_parameters_type" => "StorCapOpex",
            "level_capacity" => 5,
            "level_OPEX_variable" => 0,
            "level_OPEX_fixed" => 0,
            "resource_stored" => "Power",
            "input" => Dict("Power" => 0.94, "Auxiliary" => 0.05),
            "output" => Dict("Power" => 0.96),
        )
        node_type = EMInp.NODE_MAP[node_data["type"]]
        args = (node_data, case_data, BaseStoryline(), modeltype)
        n = @test_logs EMInp.create_single_node(node_type, "storage", args...)
        n_ref = get_nodes(case)[3]
        @test typeof(n) == typeof(n_ref)
        @test all(getproperty(n, f) == getproperty(n_ref, f) for f ∈ fieldnames(typeof(n)))
    end

    @testset "Writing" begin
        # Test that the node is written to input files through the method for a `Storage`
        # and read again
        # - EMInp.input_map(node::Storage)
        case, modeltype = stor_eff_case()
        𝒯 = get_time_struct(case)
        dir = mktempdir()
        create_input_files(case, modeltype, dir; casename = "case_stor_eff")
        case_inp, _ = setup_case(dir, OperationalModel, 𝒯, BaseCase("case_stor_eff"))
        n = only(filter(n -> n.id == "storage", get_nodes(case_inp)))
        n_ref = get_nodes(case)[3]
        @test typeof(n) == typeof(n_ref)
        @test charge(n) == charge(n_ref)
        @test level(n) == level(n_ref)
        @test storage_resource(n) == power
        @test issetequal(inputs(n), [power, aux])
        @test inputs(n, power) == 0.94
        @test inputs(n, aux) == 0.05
        @test outputs(n) == [power]
        @test outputs(n, power) == 0.96
        @test isempty(node_data(n))
    end
end

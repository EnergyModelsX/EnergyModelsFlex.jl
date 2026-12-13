function EMInp.create_single_node(
    node_type::Type{MinUpDownTimeNode},
    id,
    node_data::Dict,
    case_data::AbstractCaseData,
    storyline::AbstractStoryline,
    modeltype::EnergyModel,
)
    # Extract the time structure and the resources
    𝒯 = get_time_struct(case_data)
    𝒫 = get_products(case_data)
    dir_data = data_path(case_data)

    # Create the node
    return MinUpDownTimeNode(
        id,
        time_profile(node_data["capacity"], 𝒯, dir_data),
        time_profile(node_data["OPEX_variable"], 𝒯, dir_data),
        time_profile(node_data["OPEX_fixed"], 𝒯, dir_data),
        resource_dict(Dict(node_data["input"]), 𝒫),
        resource_dict(Dict(node_data["output"]), 𝒫),
        node_data["minimum_time_up"],
        node_data["minimum_time_down"],
        node_data["load_minimum"],
        node_data["load_maximum"],
        create_data(node_type, node_data, case_data, modeltype),
    )
end
function EMInp.create_single_node(
    node_type::Type{ActivationCostNode},
    id,
    node_data::Dict,
    case_data::AbstractCaseData,
    storyline::AbstractStoryline,
    modeltype::EnergyModel,
)
    # Extract the time structure and the resources
    𝒯 = get_time_struct(case_data)
    𝒫 = get_products(case_data)
    dir_data = data_path(case_data)

    # Create the node
    return ActivationCostNode(
        id,
        time_profile(node_data["capacity"], 𝒯, dir_data),
        time_profile(node_data["OPEX_variable"], 𝒯, dir_data),
        time_profile(node_data["OPEX_fixed"], 𝒯, dir_data),
        resource_dict(Dict(node_data["input"]), 𝒫),
        resource_dict(Dict(node_data["output"]), 𝒫),
        node_data["activation_time"],
        resource_dict(Dict(node_data["activation_consumption"]), 𝒫),
        create_data(node_type, node_data, case_data, modeltype),
    )
end
function EMInp.create_single_node(
    node_type::Type{LimitedFlexibleInput},
    id,
    node_data::Dict,
    case_data::AbstractCaseData,
    storyline::AbstractStoryline,
    modeltype::EnergyModel,
)
    # Extract the time structure and the resources
    𝒯 = get_time_struct(case_data)
    𝒫 = get_products(case_data)
    dir_data = data_path(case_data)

    # Create the node
    return LimitedFlexibleInput(
        id,
        time_profile(node_data["capacity"], 𝒯, dir_data),
        time_profile(node_data["OPEX_variable"], 𝒯, dir_data),
        time_profile(node_data["OPEX_fixed"], 𝒯, dir_data),
        resource_dict(Dict(node_data["resource_limits"]), 𝒫),
        resource_dict(Dict(node_data["input"]), 𝒫),
        resource_dict(Dict(node_data["output"]), 𝒫),
        create_data(node_type, node_data, case_data, modeltype),
    )
end
function EMInp.create_single_node(
    node_type::Type{Combustion},
    id,
    node_data::Dict,
    case_data::AbstractCaseData,
    storyline::AbstractStoryline,
    modeltype::EnergyModel,
)
    # Extract the time structure and the resources
    𝒯 = get_time_struct(case_data)
    𝒫 = get_products(case_data)
    dir_data = data_path(case_data)

    # Create the node
    return Combustion(
        id,
        time_profile(node_data["capacity"], 𝒯, dir_data),
        time_profile(node_data["OPEX_variable"], 𝒯, dir_data),
        time_profile(node_data["OPEX_fixed"], 𝒯, dir_data),
        resource_dict(Dict(node_data["resource_limits"]), 𝒫),
        match_resource(node_data["resource_heat"], 𝒫),
        resource_dict(Dict(node_data["input"]), 𝒫),
        resource_dict(Dict(node_data["output"]), 𝒫),
        create_data(node_type, node_data, case_data, modeltype),
    )
end
function EMInp.create_single_node(
    node_type::Type{PeriodDemandSink},
    id,
    node_data::Dict,
    case_data::AbstractCaseData,
    storyline::AbstractStoryline,
    modeltype::EnergyModel,
)
    # Extract the time structure and the resources
    𝒯 = get_time_struct(case_data)
    𝒫 = get_products(case_data)
    dir_data = data_path(case_data)

    # Create the node
    return PeriodDemandSink(
        id,
        time_profile(node_data["capacity"], 𝒯, dir_data),
        time_profile(node_data["period_duration"], 𝒯, dir_data),
        time_profile(node_data["period_demand"], 𝒯, dir_data),
        Dict(
            :surplus => time_profile(node_data["penalty_surplus"], 𝒯, dir_data),
            :deficit => time_profile(node_data["penalty_deficit"], 𝒯, dir_data),
        ),
        resource_dict(Dict(node_data["input"]), 𝒫),
        create_data(node_type, node_data, case_data, modeltype),
    )
end
function EMInp.create_single_node(
    node_type::Type{StratPeriodDemandSink},
    id,
    node_data::Dict,
    case_data::AbstractCaseData,
    storyline::AbstractStoryline,
    modeltype::EnergyModel,
)
    # Extract the time structure and the resources
    𝒯 = get_time_struct(case_data)
    𝒫 = get_products(case_data)
    dir_data = data_path(case_data)

    # Create the node
    return StratPeriodDemandSink(
        id,
        time_profile(node_data["capacity"], 𝒯, dir_data),
        time_profile(node_data["demand_strategic"], 𝒯, dir_data),
        time_profile(node_data["period_duration"], 𝒯, dir_data),
        time_profile(node_data["period_demand_minimum"], 𝒯, dir_data),
        time_profile(node_data["period_demand_maximum"], 𝒯, dir_data),
        Dict(
            :surplus => time_profile(node_data["penalty_surplus"], 𝒯, dir_data),
            :deficit => time_profile(node_data["penalty_deficit"], 𝒯, dir_data),
        ),
        resource_dict(Dict(node_data["input"]), 𝒫),
        create_data(node_type, node_data, case_data, modeltype),
    )
end
function EMInp.create_single_node(
    node_type::Type{LoadShiftingNode},
    id,
    node_data::Dict,
    case_data::AbstractCaseData,
    storyline::AbstractStoryline,
    modeltype::EnergyModel,
)
    # Extract the time structure and the resources
    𝒯 = get_time_struct(case_data)
    𝒫 = get_products(case_data)
    dir_data = data_path(case_data)

    # Create the node
    return LoadShiftingNode(
        id,
        time_profile(node_data["capacity"], 𝒯, dir_data),
        Dict(
            :surplus => time_profile(node_data["penalty_surplus"], 𝒯, dir_data),
            :deficit => time_profile(node_data["penalty_deficit"], 𝒯, dir_data),
        ),
        resource_dict(Dict(node_data["input"]), 𝒫),
        Vector{Int}(node_data["load_shift_times"]),
        node_data["load_shifts_per_period"],
        node_data["load_shift_duration"],
        node_data["load_shift_magnitude"],
        node_data["load_shift_times_per_period"],
        create_data(node_type, node_data, case_data, modeltype),
    )
end

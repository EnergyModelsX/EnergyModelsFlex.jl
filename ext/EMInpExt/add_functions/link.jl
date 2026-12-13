function EMInp.create_single_link(
    link_type::Type{CapacityCostLink},
    from::EMB.Node,
    to::EMB.Node,
    link_data::Dict,
    case_data::AbstractCaseData,
    storyline::AbstractStoryline,
    modeltype::EnergyModel,
)
    # Extract the time structure and the resources
    𝒯 = get_time_struct(case_data)
    𝒫 = get_products(case_data)
    dir_data = data_path(case_data)

    # Create the link
    return CapacityCostLink(
        string(from.id, "-", to.id),
        from,
        to,
        time_profile(link_data["capacity"], 𝒯, dir_data),
        time_profile(link_data["capacity_price"], 𝒯, dir_data),
        time_profile(link_data["capacity_price_periods"], 𝒯, dir_data),
        match_resource(link_data["resource"], 𝒫),
        map_type(LINK_MAP, link_data, "formulation")(),
        create_data(link_type, link_data, case_data, modeltype),
    )
end

"""
    EMB.check_node(n::MinUpDownTimeNode, 𝒯, modeltype::EnergyModel, check_timeprofiles::Bool)

This method checks that a [`MinUpDownTimeNode`](@ref) node is valid.

It reuses the standard checks of a `NetworkNode` node through calling the function
[`EMB.check_node_default`](@extref EnergyModelsBase.check_node_default), but adds
additional checks on the fields `load_min`, `load_max`, `min_time_up`, and `min_time_down`.

## Checks
- The field `cap` is required to be non-negative.
- The value of the field `opex_fixed` is required to be non-negative and
  accessible through a `StrategicPeriod` as outlined in the function
  [`EMB.check_fixed_opex()`](@extref EnergyModelsBase.check_fixed_opex).
- The values of the dictionary `input` are required to be non-negative.
- The values of the dictionary `output` are required to be non-negative.
- The field `load_min` is required to be greater than zero.
- The field `load_min` is required to be not larger than the field `load_max`.
- The field `min_time_up` is required to be greater than zero and not larger than the
  total duration of the operational periods of every strategic period.
- The field `min_time_down` is required to be greater than zero and not larger than the
  total duration of the operational periods of every strategic period.
"""
function EMB.check_node(
    n::MinUpDownTimeNode,
    𝒯,
    modeltype::EnergyModel,
    check_timeprofiles::Bool,
)
    EMB.check_node_default(n, 𝒯, modeltype, check_timeprofiles)

    # We need the minimum capacity to be greater than zero.
    @assert_or_log(
        n.load_min > 0,
        "The minimum capacity must be greater than zero."
    )

    @assert_or_log(
        n.load_min ≤ n.load_max,
        "The minimum capacity must not be larger than maximum capacity."
    )

    # The minimum times must be positive and fit into every strategic period
    @assert_or_log(
        all(
            0 < min_time_up(n) ≤ sum(duration(t) for t ∈ t_inv)
        for t_inv ∈ strategic_periods(𝒯)),
        "The field `min_time_up` must be greater than zero and not larger than the " *
        "total duration of the operational periods of a strategic period."
    )

    @assert_or_log(
        all(
            0 < min_time_down(n) ≤ sum(duration(t) for t ∈ t_inv)
        for t_inv ∈ strategic_periods(𝒯)),
        "The field `min_time_down` must be greater than zero and not larger than the " *
        "total duration of the operational periods of a strategic period."
    )
end

"""
    EMB.check_node(n::ActivationCostNode, 𝒯, modeltype::EnergyModel, check_timeprofiles::Bool)

This method checks that an [`ActivationCostNode`](@ref) node is valid.

It reuses the standard checks of a `NetworkNode` node through calling the function
[`EMB.check_node_default`](@extref EnergyModelsBase.check_node_default), but adds
additional checks on the fields `activation_consumption` and `data`.

## Checks
- The field `cap` is required to be non-negative.
- The value of the field `opex_fixed` is required to be non-negative and
  accessible through a `StrategicPeriod` as outlined in the function
  [`EMB.check_fixed_opex()`](@extref EnergyModelsBase.check_fixed_opex).
- The values of the dictionary `input` are required to be non-negative.
- The values of the dictionary `output` are required to be non-negative.
- The values of the dictionary `activation_consumption` are required to be non-negative.
- The keys of the dictionary `activation_consumption` are required to be included in the
  dictionary `input`.
- The field `data` is required to contain no investment data, as the node does not allow
  for investments.
"""
function EMB.check_node(
    n::ActivationCostNode,
    𝒯,
    modeltype::EnergyModel,
    check_timeprofiles::Bool,
)
    EMB.check_node_default(n, 𝒯, modeltype, check_timeprofiles)

    @assert_or_log(
        all(activation_consumption(n, p) ≥ 0 for p ∈ keys(activation_consumption(n))),
        "The values for the Dictionary `activation_consumption` must be non-negative."
    )
    @assert_or_log(
        all(p ∈ inputs(n) for p ∈ keys(activation_consumption(n))),
        "The keys of the Dictionary `activation_consumption` must be included in the " *
        "Dictionary `input`."
    )
    @assert_or_log(
        !any(isa(data, EMB.InvestmentData) for data ∈ node_data(n)),
        "The node does not allow for investments, so the field `data` must not contain " *
        "investment data."
    )
end

"""
    EMB.check_node(
        n::LimitedFlexibleInput,
        𝒯,
        modeltype::EnergyModel,
        check_timeprofiles::Bool,
    )

This method checks that a `LimitedFlexibleInput` node is valid.

## Checks
 - The field `cap` is required to be non-negative.
 - The values of the dictionary `input` are required to be positive.
 - The values of the dictionary `output` are required to be non-negative.
 - The value of the field `opex_fixed` is required to be non-negative and
   accessible through a `StrategicPeriod` as outlined in the function
   `check_fixed_opex(n, 𝒯ᴵⁿᵛ, check_timeprofiles)`.
 - The values of the dictionary `limit` are required to be non-negative.
 - The values of the dictionary `limit` are required to not be larger than 1.
 - The keys of the dictionary `limit` are required to be included in the dictionary `input`.
"""
function EMB.check_node(
    n::LimitedFlexibleInput,
    𝒯,
    modeltype::EnergyModel,
    check_timeprofiles::Bool,
)
    check_input(n)
    EMB.check_node_default(n, 𝒯, modeltype, check_timeprofiles)
    check_limits_default(n)
end

"""
    EMB.check_node(n::Combustion, 𝒯, modeltype::EnergyModel, check_timeprofiles::Bool)

This method checks that a `Combustion` node is valid.

## Checks
 - The field `cap` is required to be non-negative.
 - The values of the dictionary `input` are required to be positive.
 - The values of the dictionary `output` are required to be non-negative.
 - The value of the field `opex_fixed` is required to be non-negative and
   accessible through a `StrategicPeriod` as outlined in the function
   `check_fixed_opex(n, 𝒯ᴵⁿᵛ, check_timeprofiles)`.
 - The values of the dictionary `limit` are required to be non-negative.
 - The values of the dictionary `limit` are required to not be larger than 1.
 - The keys of the dictionary `limit` are required to be included in the dictionary `input`.
 - The resource in the `heat_res` field must be in the dictionary `output`.
 - The value of the resource in the `heat_res` field in the dictionary `output` is required
   to be positive.
"""
function EMB.check_node(n::Combustion, 𝒯, modeltype::EnergyModel, check_timeprofiles::Bool)
    check_input(n)
    EMB.check_node_default(n, 𝒯, modeltype, check_timeprofiles)
    check_limits_default(n)

    @assert_or_log(
        heat_resource(n) ∈ outputs(n),
        "The resource in the `heat_res` field must be in the dictionary `output`.",
    )

    # The conversion factor of the residual heat appears in a denominator
    if heat_resource(n) ∈ outputs(n)
        @assert_or_log(
            outputs(n, heat_resource(n)) > 0,
            "The value for the resource in the `heat_res` field in the Dictionary " *
            "`output` must be positive (as it appears in a denominator)."
        )
    end
end

"""
    EMB.check_node(n::FlexibleOutput, 𝒯, modeltype::EnergyModel, check_timeprofiles::Bool)

This method checks that a `FlexibleOutput` node is valid.

## Checks
 - The field `cap` is required to be non-negative.
 - The values of the dictionary `input` are required to be non-negative.
 - The values of the dictionary `output` are required to be positive, except for CO₂.
 - The value of the field `opex_fixed` is required to be non-negative and
   accessible through a `StrategicPeriod` as outlined in the function
   `check_fixed_opex(n, 𝒯ᴵⁿᵛ, check_timeprofiles)`.
"""
function EMB.check_node(
    n::FlexibleOutput,
    𝒯,
    modeltype::EnergyModel,
    check_timeprofiles::Bool,
)
    # CO₂ is excluded as its conversion factor never appears in a denominator
    @assert_or_log(
        all(outputs(n, p) > 0 for p ∈ EMB.res_not(outputs(n), co2_instance(modeltype))),
        "The values for the Dictionary `output` must be positive (as they appear in a " *
        "denominator), except for CO₂."
    )
    EMB.check_node_default(n, 𝒯, modeltype, check_timeprofiles)
end

"""
    check_limits_default(n::Union{LimitedFlexibleInput, Combustion})

This function checks that the limits of a `LimitedFlexibleInput` or `Combustion` node are valid.
"""
function check_limits_default(n::Union{LimitedFlexibleInput,Combustion})
    @assert_or_log(
        all(p ∈ inputs(n) for p ∈ limits(n)),
        "The keys of the Dictionary `limit` must be included in the Dictionary `input`."
    )
    @assert_or_log(
        all(limits(n, p) ≤ 1 for p ∈ limits(n)),
        "The values for the Dictionary `limit` must not be larger than 1."
    )
    @assert_or_log(
        all(limits(n, p) ≥ 0 for p ∈ limits(n)),
        "The values for the Dictionary `limit` must be non-negative."
    )
end

"""
    check_input(n::Union{LimitedFlexibleInput, Combustion})

This function checks that the input of a `LimitedFlexibleInput` or `Combustion` node are valid.
"""
function check_input(n::Union{LimitedFlexibleInput,Combustion})
    @assert_or_log(
        all(inputs(n, p) > 0 for p ∈ inputs(n)),
        "The values for the Dictionary `input` must be positive (as they appear in a denominator)."
    )
end

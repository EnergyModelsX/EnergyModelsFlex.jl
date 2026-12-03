"""
    abstract type UnitCommitmentNode{} <: EMB.NetworkNode

Abstract type for unit commitment nodes.
"""
abstract type UnitCommitmentNode{} <: EMB.NetworkNode end

"""
    struct MinUpDownTimeNode <: UnitCommitmentNode

`MinUpDownTimeNode` is a specialized [`NetworkNode`](@extref EnergyModelsBase
nodes-network_node) type that introduces unit commitment logic including minimum
up and down time constraints. It is useful for modeling dispatchable power
plants or technologies where operation must adhere to minimum runtime
constraints.

# Fields
- **`id`**: Identifier or name for the node.
- **`cap::TimeProfile`** is the installed capacity.
- **`opex_var::TimeProfile`** is the variable operating expense per capacity usage
  through the variable `:cap_use`.
- **`opex_fixed::TimeProfile`** is the fixed operating expense per installed capacity
  through the variable `:cap_inst`.
- **`input::Dict{<:Resource,<:Real}`** are the input [`Resource`](@extref EnergyModelsBase.Resource)s
  with conversion value `Real`.
- **`output::Dict{<:Resource,<:Real}`** are the generated [`Resource`](@extref EnergyModelsBase.Resource)s
  with conversion value `Real`.
- **`min_time_up::Real`** is the minimum duration the unit must remain on after being
  started, given in the time unit of the operational periods.
- **`min_time_down::Real`** is the minimum duration the unit must remain off after being
  stopped, given in the time unit of the operational periods.
- **`load_min::Real`** is the minimum capacity output when the unit is on.
- **`load_max::Real`** is the maximum capacity output when the unit is on
  (usually aligned with `cap`).
- **`data::Vector{<:ExtensionData}`** is the additional data (*e.g.*, for investments).
  The field `data` is conditional through usage of a constructor.
"""
struct MinUpDownTimeNode <: UnitCommitmentNode
    id::Any
    cap::TimeProfile
    opex_var::TimeProfile
    opex_fixed::TimeProfile
    input::Dict{Resource,Real}
    output::Dict{Resource,Real}
    min_time_up::Real
    min_time_down::Real
    load_min::Real
    load_max::Real
    data::Vector{<:ExtensionData}
end
function MinUpDownTimeNode(
    id,
    cap::TimeProfile,
    opex_var::TimeProfile,
    opex_fixed::TimeProfile,
    input::Dict{<:Resource,<:Real},
    output::Dict{<:Resource,<:Real},
    min_time_up::Real,
    min_time_down::Real,
    load_min::Real,
    load_max::Real,
)
    return MinUpDownTimeNode(
        id,
        cap,
        opex_var,
        opex_fixed,
        input,
        output,
        min_time_up,
        min_time_down,
        load_min,
        load_max,
        ExtensionData[],
    )
end

"""
    min_time_up(n::MinUpDownTimeNode)

Returns the minimum up time of `MinUpDownTimeNode` `n`, given in the time unit of the
operational periods.
"""
min_time_up(n::MinUpDownTimeNode) = n.min_time_up

"""
    min_time_down(n::MinUpDownTimeNode)

Returns the minimum down time of `MinUpDownTimeNode` `n`, given in the time unit of the
operational periods.
"""
min_time_down(n::MinUpDownTimeNode) = n.min_time_down

"""
    struct ActivationCostNode <: UnitCommitmentNode

`ActivationCostNode` is a specialized [`NetworkNode`](@extref EnergyModelsBase
nodes-network_node) that introduces unit commitment logic with additional fuel
or resource costs incurred upon startup. It models technologies that consume
extra input when switching on, such as combustion turbines or thermal boilers.

# Fields
- **`id`** is the name/identifier of the node.
- **`cap::TimeProfile`** is the installed capacity.
- **`opex_var::TimeProfile`** is the variable operating expense per capacity usage
  through the variable `:cap_use`.
- **`opex_fixed::TimeProfile`** is the fixed operating expense per installed capacity
  through the variable `:cap_inst`.
- **`input::Dict{<:Resource,<:Real}`** are the input [`Resource`](@extref EnergyModelsBase.Resource)s
  with conversion value `Real`.
- **`output::Dict{<:Resource,<:Real}`** are the generated [`Resource`](@extref EnergyModelsBase.Resource)s
  with conversion value `Real`.
- **`activation_time::Real`** is the duration of the activation effect. The field is
  currently not utilized in the constraints.
- **`activation_consumption::Dict{<:Resource,<:Real}`** are the additional input resources
  required when the unit switches on with their absolute demand.
- **`data::Vector{<:ExtensionData}`** is the additional data (*e.g.*, for emissions).
  Investment data is not allowed.
  The field `data` is conditional through usage of a constructor.
"""
struct ActivationCostNode <: UnitCommitmentNode
    id::Any
    cap::TimeProfile
    opex_var::TimeProfile
    opex_fixed::TimeProfile
    input::Dict{Resource,Real}
    output::Dict{Resource,Real}
    activation_time::Real
    activation_consumption::Dict{Resource,Real}
    data::Vector{<:ExtensionData}
end
function ActivationCostNode(
    id,
    cap::TimeProfile,
    opex_var::TimeProfile,
    opex_fixed::TimeProfile,
    input::Dict{<:Resource,<:Real},
    output::Dict{<:Resource,<:Real},
    activation_time::Real,
    activation_consumption::Dict{<:Resource,<:Real},
)
    return ActivationCostNode(
        id,
        cap,
        opex_var,
        opex_fixed,
        input,
        output,
        activation_time,
        activation_consumption,
        ExtensionData[],
    )
end

"""
    activation_consumption(n::ActivationCostNode)
    activation_consumption(n::ActivationCostNode, p::Resource)

Returns the demand during activation of `ActivationCostNode` `n` as dictionary or for
input `Resource` `p`. If `p` is not included in the dictionary, it returns a value of 0.
"""
activation_consumption(n::ActivationCostNode) = n.activation_consumption
function activation_consumption(n::ActivationCostNode, p::Resource)
    con_dict = activation_consumption(n)
    return haskey(con_dict, p) ? con_dict[p] : 0
end

"""
    struct LimitedFlexibleInput <: NetworkNode

A `LimitedFlexibleInput` node.
The `LimitedFlexibleInput` utilizes a linear, time independent conversion rate of the `input`
[`Resource`](@extref EnergyModelsBase.Resource)s to the output
[`Resource`](@extref EnergyModelsBase.Resource)s, subject to the available capacity and
limitation of the [`Resource`](@extref EnergyModelsBase.Resource)s given by the limit field.

As opposed to the `RefNetworkNode` in `EnergyModelsBase`, the `LimitedFlexibleInput` node
introduces a `limit` on the fraction a given resource can contribute to the total inflow.

# Fields
- **`id`** is the name/identifier of the node.
- **`cap::TimeProfile`** is the installed capacity.
- **`opex_var::TimeProfile`** is the variable operating expense per capacity usage
  through the variable `:cap_use`.
- **`opex_fixed::TimeProfile`** is the fixed operating expense per installed capacity
  through the variable `:cap_inst`.
- **`limit::Dict{<:Resource, <:Real}`** are the limits for each
  [`Resource`](@extref EnergyModelsBase.Resource) relative to the total input.
- **`input::Dict{<:Resource,<:Real}`** are the input [`Resource`](@extref EnergyModelsBase.Resource)s
  with conversion value `Real`.
- **`output::Dict{<:Resource,<:Real}`** are the generated [`Resource`](@extref EnergyModelsBase.Resource)s
  with conversion value `Real`.
- **`data::Vector{<:ExtensionData}`** is the additional data (*e.g.*, for investments).
  The field `data` is conditional through usage of a constructor.
"""
struct LimitedFlexibleInput <: NetworkNode
    id::Any
    cap::TimeProfile
    opex_var::TimeProfile
    opex_fixed::TimeProfile
    limit::Dict{<:Resource,<:Real}
    input::Dict{<:Resource,<:Real}
    output::Dict{<:Resource,<:Real}
    data::Vector{<:ExtensionData}
end
function LimitedFlexibleInput(
    id,
    cap::TimeProfile,
    opex_var::TimeProfile,
    opex_fixed::TimeProfile,
    limit::Dict{<:Resource,<:Real},
    input::Dict{<:Resource,<:Real},
    output::Dict{<:Resource,<:Real},
)
    return LimitedFlexibleInput(id, cap, opex_var, opex_fixed, limit, input, output, ExtensionData[])
end
limits(n::LimitedFlexibleInput, p::Resource) = n.limit[p]
limits(n::LimitedFlexibleInput) = collect(keys(n.limit))

"""
    struct Combustion <: NetworkNode

A `Combustion` node.
The `Combustion` is similar to [`LimitedFlexibleInput`](@ref)s but requires energy balances
in the sense that the output `heat_res` captures the lost energy.

# Fields
- **`id`** is the name/identifier of the node.
- **`cap::TimeProfile`** is the installed capacity.
- **`opex_var::TimeProfile`** is the variable operating expense per capacity usage
  through the variable `:cap_use`.
- **`opex_fixed::TimeProfile`** is the fixed operating expense per installed capacity
  through the variable `:cap_inst`.
- **`limit::Dict{<:Resource, <:Real}`** are the limits for each
  [`Resource`](@extref EnergyModelsBase.Resource) relative to the total input.
- **`heat_res::Resource`** the residual heat resource.
- **`input::Dict{<:Resource,<:Real}`** are the input [`Resource`](@extref EnergyModelsBase.Resource)s
  with conversion value `Real`.
- **`output::Dict{<:Resource,<:Real}`** are the generated [`Resource`](@extref EnergyModelsBase.Resource)s
  with conversion value `Real`.
- **`data::Vector{<:ExtensionData}`** is the additional data (*e.g.*, for investments).
  The field `data` is conditional through usage of a constructor.
"""
struct Combustion <: NetworkNode
    id::Any
    cap::TimeProfile
    opex_var::TimeProfile
    opex_fixed::TimeProfile
    limit::Dict{<:Resource,<:Real}
    heat_res::Resource
    input::Dict{<:Resource,<:Real}
    output::Dict{<:Resource,<:Real}
    data::Vector{<:ExtensionData}
end
function Combustion(
    id,
    cap::TimeProfile,
    opex_var::TimeProfile,
    opex_fixed::TimeProfile,
    limit::Dict{<:Resource,<:Real},
    heat_res::Resource,
    input::Dict{<:Resource,<:Real},
    output::Dict{<:Resource,<:Real},
)
    return Combustion(id, cap, opex_var, opex_fixed, limit, heat_res, input, output, ExtensionData[])
end

"""
    limits(n::Combustion, p::Resource)

Returns the limit of a resource `p` for a [`Combustion`](@ref) node `n`.
"""
limits(n::Combustion, p::Resource) = n.limit[p]

"""
    limits(n::Combustion)

Returns all resources with defined limits for a [`Combustion`](@ref) node `n`.
"""
limits(n::Combustion) = collect(keys(n.limit))

"""
    heat_resource(n::Combustion)

Returns the heat residual resource of a [`Combustion`](@ref) node `n`.
"""
heat_resource(n::Combustion) = n.heat_res

"""
    struct FlexibleOutput <: NetworkNode

A `FlexibleOutput` node.

The `FlexibleOutput` is similar to [`NetworkNode`](@extref EnergyModelsBase
nodes-network_node)s but introduces flexibility in the output as the capacity use is given
by the sum of these.

# Fields
- **`id`** is the name/identifier of the node.
- **`cap::TimeProfile`** is the installed capacity.
- **`opex_var::TimeProfile`** is the variable operating expense per capacity usage
  through the variable `:cap_use`.
- **`opex_fixed::TimeProfile`** is the fixed operating expense per installed capacity
  through the variable `:cap_inst`.
- **`input::Dict{<:Resource,<:Real}`** are the input [`Resource`](@extref EnergyModelsBase.Resource)s
  with conversion value `Real`.
- **`output::Dict{<:Resource,<:Real}`** are the generated [`Resource`](@extref EnergyModelsBase.Resource)s
  with conversion value `Real`.
- **`data::Vector{<:ExtensionData}`** is the additional data (*e.g.*, for investments).
  The field `data` is conditional through usage of a constructor.
"""
struct FlexibleOutput <: EMB.NetworkNode
    id::Any
    cap::TimeProfile
    opex_var::TimeProfile
    opex_fixed::TimeProfile
    input::Dict{<:Resource,<:Real}
    output::Dict{<:Resource,<:Real}
    data::Vector{<:ExtensionData}
end
function FlexibleOutput(
    id::Any,
    cap::TimeProfile,
    opex_var::TimeProfile,
    opex_fixed::TimeProfile,
    input::Dict{<:Resource,<:Real},
    output::Dict{<:Resource,<:Real},
)
    return FlexibleOutput(id, cap, opex_var, opex_fixed, input, output, ExtensionData[])
end

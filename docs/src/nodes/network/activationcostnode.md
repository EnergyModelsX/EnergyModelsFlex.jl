# [ActivationCostNode](@id nodes-activationcostnode)

[`ActivationCostNode`](@ref) is a specialized [`NetworkNode`](@extref EnergyModelsBase nodes-network_node) that introduces unit commitment logic with additional fuel or resource costs incurred upon startup.
It models technologies that consume extra input when switching on, such as combustion turbines or thermal boilers.

!!! warning "Limitations in its current version"
    - The node does not allow for part-load operation.
    - The node does not allow for investments.

!!! tip "Use cases"
    This node is useful when modeling generation or conversion units that consume startup fuel, such as gas turbines, diesel generators, or heating systems with preheat requirements.

## [Introduced type and its fields](@id nodes-activationcostnode-fields)

The [`ActivationCostNode`](@ref) extends the standard [`NetworkNode`](@extref EnergyModelsBase nodes-network_node) by incorporating binary unit commitment variables and explicit **activation costs** in the form of additional input resource usage during startup.

### [Standard fields](@id nodes-activationcostnode-fields-stand)

The standard fields are given as:

- **`id`**:\
  The field `id` is only used for providing a name to the node.
- **`cap::TimeProfile`**:\
  The installed capacity corresponds to the nominal capacity of the node.\
  As the node does not allow for investments, the installed capacity is fixed to the specified capacity, so that all types of `TimeProfile` can be used.
  In addition, all values have to be non-negative.
- **`opex_var::TimeProfile`**:\
  The variable operating expenses are based on the capacity utilization through the variable [`:cap_use`](@extref EnergyModelsBase man-opt_var-cap).
  Hence, it is directly related to the specified `input` and `output` ratios.
  The variable operating expenses can be provided as `OperationalProfile` as well.
- **`opex_fixed::TimeProfile`**:\
  The fixed operating expenses are relative to the installed capacity (through the field `cap`) and the chosen duration of an investment period as outlined on *[Utilize `TimeStruct`](@extref EnergyModelsBase how_to-utilize_TS)*.\
  It is important to note that you can only use `FixedProfile` or `StrategicProfile` for the fixed OPEX, but not `RepresentativeProfile` or `OperationalProfile`.
  In addition, all values have to be non-negative.
- **`input::Dict{<:Resource,<:Real}`** and **`output::Dict{<:Resource,<:Real}`**:\
  Both fields describe the `input` and `output` [`Resource`](@extref EnergyModelsBase.Resource)s with their corresponding conversion factors as dictionaries.\
  CO₂ cannot be directly specified, *i.e.*, you cannot specify a ratio.
  If you use [`CaptureData`](@extref EnergyModelsBase.CaptureData), it is however necessary to specify CO₂ as output, although the ratio is not important.\
  All values have to be non-negative.
- **`data::Vector{<:ExtensionData}`**:\
  An entry for providing additional data to the model.
  In the current version, it is used for providing `EmissionsData`.
  Investment data (`InvestmentData`) is not allowed and is rejected by the checks.

  !!! note "Constructor for `ActivationCostNode`"
      The field `data` is not required as we include a constructor when the value is excluded.

  !!! warning "Using `CaptureData`"
      If you plan to use [`CaptureData`](@extref EnergyModelsBase.CaptureData) for an [`ActivationCostNode`](@ref) node, it is crucial that you specify your CO₂ resource in the `output` dictionary.
      The chosen value is however **not** important as the CO₂ flow is automatically calculated based on the process utilization and the provided process emission value.
      The reason for this necessity is that flow variables are declared through the keys of the `output` dictionary.
      Hence, not specifying CO₂ as `output` resource results in not creating the corresponding flow variable and subsequent problems in the design.

      We plan to remove this necessity in the future.
      As it would most likely correspond to breaking changes, we have to be careful to avoid requiring major changes in other packages.

!!! warning "Compatible time structure"
    Note that this node cannot be used with `OperationalScenarios` or `RepresentativePeriods`.

### [Additional fields](@id nodes-activationcostnode-fields-new)

[`ActivationCostNode`](@ref) nodes add two additional fields compared to a [`NetworkNode`](@extref EnergyModelsBase nodes-network_node):

- **`activation_time::Real`**:\
  Duration of activation effect (currently used to inform activation logic in customized formulations).
  This field is not used in the constraints.
- **`activation_consumption::Dict{<:Resource,<:Real}`**:\
  Required consumption rate of the input resources in the operational period in which the node switches on.
  The consumed energy at a switch-on is hence `activation_consumption * duration(t)`.
  The resource **must** be included in the `input` dictionary.
  All values have to be non-negative.

The fields in input files are described in the Section *[`ActivationCostNode`](@ref how_to-inp-activationcostnode)* of the page on input files.

## [Mathematical description](@id nodes-activationcostnode-math)

[`ActivationCostNode`](@ref) introduces startup-aware constraints and binary control variables, alongside the standard flow and cost formulations of [`NetworkNode`](@extref EnergyModelsBase nodes-network_node)s.

### [Variables](@id nodes-activationcostnode-math-var)

In addition to common variables:

- [``\texttt{opex\_var}``](@extref EnergyModelsBase man-opt_var-opex)
- [``\texttt{opex\_fixed}``](@extref EnergyModelsBase man-opt_var-opex)
- [``\texttt{cap\_use}``](@extref EnergyModelsBase man-opt_var-cap)
- [``\texttt{cap\_inst}``](@extref EnergyModelsBase man-opt_var-cap)
- [``\texttt{flow\_in}``](@extref EnergyModelsBase man-opt_var-flow)
- [``\texttt{flow\_out}``](@extref EnergyModelsBase man-opt_var-flow)
- [``\texttt{emissions\_node}``](@extref EnergyModelsBase man-opt_var-emissions) if `EmissionsData` is added to the field `data`

the following **binary variables** are defined for unit commitment logic:

- ``\texttt{on\_off}[n, t] \in \{0,1\}``:\
  Binary status indicator for whether the unit is active in time period $t$.
- ``\texttt{onswitch}[n, t] \in \{0,1\}``:\
  Indicates that the unit is being turned on in time period $t$.
- ``\texttt{offswitch}[n, t] \in \{0,1\}``:\
  Indicates that the unit is being turned off in time period $t$.

### [Constraints](@id nodes-activationcostnode-math-con)

The following sections omit the direct inclusion of the vector of [`ActivationCostNode`](@ref) nodes.
Instead, it is implicitly assumed that the constraints are valid ``\forall n ∈ N`` for all [`ActivationCostNode`](@ref) types if not stated differently.
In addition, all constraints are valid ``\forall t \in T`` (that is in all operational periods) or ``\forall t_{inv} \in T^{Inv}`` (that is in all investment periods).

#### [Standard constraints](@id nodes-activationcostnode-math-con-stand)

[`ActivationCostNode`](@ref)s utilize in general the standard constraints that are implemented for a [`NetworkNode`](@extref EnergyModelsBase nodes-network_node) node as described in the *[documentation of `EnergyModelsBase`](@extref EnergyModelsBase nodes-network_node-math-con)*.
These standard constraints are:

- `constraints_flow_out`:

  ```math
  \texttt{flow\_out}[n, t, p] =
  outputs(n, p) \times \texttt{cap\_use}[n, t]
  \qquad \forall p \in outputs(n) \setminus \{\text{CO}_2\}
  ```

- `constraints_opex_fixed`:

  ```math
  \texttt{opex\_fixed}[n, t_{inv}] = opex\_fixed(n, t_{inv}) \times \texttt{cap\_inst}[n, first(t_{inv})]
  ```

  !!! tip "Why do we use `first()`"
      The variable ``\texttt{cap\_inst}`` is declared over all operational periods (see the section on *[Capacity variables](@extref EnergyModelsBase man-opt_var-cap)* for further explanations).
      Hence, we use the function ``first(t_{inv})`` to retrieve the installed capacity in the first operational period of a given investment period ``t_{inv}`` in the function `constraints_opex_fixed`.

- `constraints_opex_var`:

  ```math
  \texttt{opex\_var}[n, t_{inv}] = \sum_{t \in t_{inv}} opex\_var(n, t) \times \texttt{cap\_use}[n, t] \times scale\_op\_sp(t_{inv}, t)
  ```

  !!! tip "The function `scale_op_sp`"
      The function [``scale\_op\_sp(t_{inv}, t)``](@extref EnergyModelsBase.scale_op_sp) calculates the scaling factor between operational and investment periods.
      It also takes into account potential operational scenarios and their probability as well as representative periods.

- `constraints_ext_data`:\
  This function is only called for specified data of the nodes, see above.

The functions `constraints_capacity` is extended with  a new method to calculate the on-off switching.
The consistency across time is provided by the following constraint

```math
\texttt{on\_off}[n, t] =
\texttt{on\_off}[n, t_{prev}] - \texttt{offswitch}[n, t] + \texttt{onswitch}[n, t]
```

  For the first operational period of each strategic period, the last operational period of the same strategic period is used as $t_{prev}$, resulting in a cyclic constraint.

```math
\texttt{offswitch}[n, t] + \texttt{onswitch}[n, t] \leq 1
```

The operational usage of the node is limited by the variable ``\texttt{on\_off}[n, t]``

```math
\texttt{cap\_use}[n, t] = \texttt{on\_off}[n, t] \times capacity(n, t)
```

and the installed capacity through the variable ``\texttt{cap\_inst}[n, t]``

```math
\texttt{cap\_use}[n, t] \leq \texttt{cap\_inst}[n, t]
```

As we want to avoid bilinearities and have not implemented the linear reformulation, we furthermore constrain the function installed capacity to the provided capacity in this function.

```math
\texttt{cap\_inst}[n, t] = capacity(n, t)
```

!!! warning "Investments"
    As we do not call the function `constraints_capacity_installed`, we do not allow for investments in this node type.

The function `constraints_flow_in` is extended with a new method to account for the additional consumption:

```math
\texttt{flow\_in}[n, t, p] =
inputs(n, p) \times \texttt{cap\_use}[n, t] +
activation\_consumption(n, p) \times \texttt{onswitch}[n, t]
```

This models additional startup consumption, *e.g.*, diesel or gas during ignition or ramp-up.

!!! note "Activation logic"
    The field `activation_time` is currently not used in the constraints, but it can be used in more advanced formulations where startup effects extend beyond a single time step.

!!! warning "Binary complexity"
    Similar to [`MinUpDownTimeNode`](@ref), this node is a **mixed-integer** formulation and increases the complexity of the optimization model.

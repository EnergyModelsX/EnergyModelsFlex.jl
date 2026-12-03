# [Use input files](@id how_to-inp)

The nodes and links of `EnergyModelsFlex` can be read from and written to the YAML and CSV input files of [`EnergyModelsInputs`](https://energymodelsx.github.io/EnergyModelsInputs.jl/stable/).
This is implemented in the package extension `EMInpExt`, which is loaded if both `EnergyModelsFlex` and `EnergyModelsInputs` are loaded.
The extension adds support for all introduced types.
The fields are described in tables with the columns and kinds explained in the *[introduction to the field reference](@extref EnergyModelsInputs fields-intro)* of `EnergyModelsInputs`.
The YAML snippets on this page show the entries of individual elements within the keys `techs` and `links` of a case file.

## Index

```@contents
Pages = [
    "use_input_files.md",
]
Depth = 2:2
```

## [`InflexibleSource`](@id how_to-inp-inflexiblesource)

The individual fields of an [`InflexibleSource`](@ref) node are described in more detail on its *[nodal page](@ref nodes-inflexiblesource)*.
An `InflexibleSource` node has the same fields as a *[`RefSource`](@extref EnergyModelsInputs fields-emb-node-RefSource)* node.
The difference is that its capacity is always fully used.

| Field | Parameter | Description |
| :--- | :--- | :--- |
| `type` | `-` | Type of the node given as the name of the composite type, here `InflexibleSource`. **Kind:** `enum(NODE_MAP)` |
| `capacity` | `cap` | Installed capacity of the node in each operational period, which is always fully used. **Kind:** `profile` **Restrictions:** non-negative in all operational periods. |
| `OPEX_variable` | `opex_var` | Variable operating expense per unit of capacity utilization. **Kind:** `profile` |
| `OPEX_fixed` | `opex_fixed` | Fixed operating expense per unit of installed capacity in each strategic period. **Kind:** `profile` **Restrictions:** non-negative in all strategic periods and without variations within a strategic period, that is, no operational, scenario, or representative variations. |
| `output` | `output` | Output resources of the node with their conversion values relative to the capacity utilization. **Kind:** `{id: number}` **Restrictions:** non-negative values. |
| `additional_data` | `data` | Extension data of the node as keys of `EXTDATA_MAP`. The implemented strings are `EmissionsData` and `InvestmentData` (if `EnergyModelsInvestments` is loaded). **Kind:** `[string]` **Restrictions:** at most one emission data type. **Optional:** an empty array or a missing field results in no extension data. |

```yaml
solar:
  type: InflexibleSource
  capacity: 10
  OPEX_variable: 0
  OPEX_fixed: 0
  output: {Power: 1}
```

## [`PayAsProducedPPA`](@id how_to-inp-payasproducedppa)

The individual fields of a [`PayAsProducedPPA`](@ref) node are described in more detail on its *[nodal page](@ref nodes-payasproducedppa)*.
A `PayAsProducedPPA` node is a non-dispatchable renewable energy source.
It is created and written through the extension of `EnergyModelsRenewableProducers` for `EnergyModelsInputs`, which requires `EnergyModelsRenewableProducers` to be loaded as well.

| Field | Parameter | Description |
| :--- | :--- | :--- |
| `type` | `-` | Type of the node given as the name of the composite type, here `PayAsProducedPPA`. **Kind:** `enum(NODE_MAP)` |
| `capacity` | `cap` | Installed capacity of the node in each operational period. **Kind:** `profile` **Restrictions:** non-negative in all operational periods. |
| `profile` | `profile` | Capacity factor, that is, the production in each operational period as fraction of the installed capacity. The production is paid for, even if it is curtailed. **Kind:** `profile` **Restrictions:** in the range [0, 1] in all operational periods. |
| `OPEX_variable` | `opex_var` | Variable operating expense per unit of production, including the curtailed production. **Kind:** `profile` |
| `OPEX_fixed` | `opex_fixed` | Fixed operating expense per unit of installed capacity in each strategic period. **Kind:** `profile` **Restrictions:** non-negative in all strategic periods and without variations within a strategic period, that is, no operational, scenario, or representative variations. |
| `output` | `output` | Output resources of the node with their conversion values relative to the capacity utilization. **Kind:** `{id: number}` **Restrictions:** non-negative values. |
| `additional_data` | `data` | Extension data of the node as keys of `EXTDATA_MAP`. The implemented strings are `EmissionsData` and `InvestmentData` (if `EnergyModelsInvestments` is loaded). **Kind:** `[string]` **Restrictions:** at most one emission data type. **Optional:** an empty array or a missing field results in no extension data. |

```yaml
wind_ppa:
  type: PayAsProducedPPA
  capacity: 10
  profile: 0.4
  OPEX_variable: 0
  OPEX_fixed: 0
  output: {Power: 1}
```

## [`PeriodDemandSink`](@id how_to-inp-perioddemandsink)

The individual fields of a [`PeriodDemandSink`](@ref) node are described in more detail on its *[nodal page](@ref nodes-perioddemandsink)*.
A `PeriodDemandSink` node has the fields of a *[`RefSink`](@extref EnergyModelsInputs fields-emb-node-RefSink)* node and in addition the duration and the demand of the demand periods.
The values of the demand periods can be given as described in the Section *[Profile dictionaries](@extref EnergyModelsInputs man-format-dict)* of `EnergyModelsInputs`.

| Field | Parameter | Description |
| :--- | :--- | :--- |
| `type` | `-` | Type of the node given as the name of the composite type, here `PeriodDemandSink`. **Kind:** `enum(NODE_MAP)` |
| `capacity` | `cap` | Maximum delivery to the node in each operational period. **Kind:** `profile` **Restrictions:** non-negative in all operational periods. |
| `period_duration` | `period_duration` | Duration of each demand period as sum of the durations of its operational periods. **Kind:** `profile` **Restrictions:** positive values and consistent with the durations of the operational periods. |
| `period_demand` | `period_demand` | Demand within each demand period. **Kind:** `profile` **Restrictions:** non-negative in all demand periods. |
| `penalty_surplus` | `penalty[:surplus]` | Penalty per unit of surplus in a demand period, that is, a delivery above the period demand. **Kind:** `profile` **Restrictions:** without operational variations, and the sum of `penalty_surplus` and `penalty_deficit` is non-negative in all demand periods. |
| `penalty_deficit` | `penalty[:deficit]` | Penalty per unit of deficit in a demand period, that is, a delivery below the period demand. **Kind:** `profile` **Restrictions:** without operational variations, and the sum of `penalty_surplus` and `penalty_deficit` is non-negative in all demand periods. |
| `input` | `input` | Input resources of the node with their conversion values relative to the delivery. **Kind:** `{id: number}` **Restrictions:** non-negative values. |
| `additional_data` | `data` | Extension data of the node as keys of `EXTDATA_MAP`. The implemented string is `InvestmentData` (if `EnergyModelsInvestments` is loaded). **Kind:** `[string]` **Optional:** an empty array or a missing field results in no extension data. |

```yaml
demand:
  type: PeriodDemandSink
  capacity: 6
  period_duration: 24
  period_demand: 100
  penalty_surplus: 2
  penalty_deficit: 100
  input: {Power: 1}
```

## [`StratPeriodDemandSink`](@id how_to-inp-stratperioddemandsink)

The individual fields of a [`StratPeriodDemandSink`](@ref) node are described in more detail on its *[nodal page](@ref nodes-stratperioddemandsink)*.
A `StratPeriodDemandSink` node has a demand in each strategic period and bounds on the fraction of this demand delivered within each demand period.

| Field | Parameter | Description |
| :--- | :--- | :--- |
| `type` | `-` | Type of the node given as the name of the composite type, here `StratPeriodDemandSink`. **Kind:** `enum(NODE_MAP)` |
| `capacity` | `cap` | Maximum delivery to the node in each operational period. **Kind:** `profile` **Restrictions:** non-negative in all operational periods. |
| `demand_strategic` | `strat_demand` | Demand within each strategic period relative to a duration of 1 of a strategic period. **Kind:** `profile` **Restrictions:** non-negative and without variations within a strategic period. |
| `period_duration` | `period_duration` | Duration of each demand period as sum of the durations of its operational periods. **Kind:** `profile` **Restrictions:** positive values and consistent with the durations of the operational periods. |
| `period_demand_minimum` | `period_min` | Fraction of the strategic demand that must at least be delivered within each demand period. **Kind:** `profile` **Restrictions:** in the range [0, 1] in all demand periods. |
| `period_demand_maximum` | `period_max` | Fraction of the strategic demand that can at most be delivered within each demand period. **Kind:** `profile` **Restrictions:** in the range [0, 1] in all demand periods. |
| `penalty_surplus` | `penalty[:surplus]` | Penalty per unit of surplus, that is, a delivery above the strategic demand or `period_demand_maximum`. **Kind:** `profile` **Restrictions:** without operational variations, and the sum of `penalty_surplus` and `penalty_deficit` is non-negative. |
| `penalty_deficit` | `penalty[:deficit]` | Penalty per unit of deficit, that is, a delivery below the strategic demand or `period_demand_minimum`. **Kind:** `profile` **Restrictions:** without operational variations, and the sum of `penalty_surplus` and `penalty_deficit` is non-negative. |
| `input` | `input` | Input resources of the node with their conversion values relative to the delivery. **Kind:** `{id: number}` **Restrictions:** non-negative values. |
| `additional_data` | `data` | Extension data of the node as keys of `EXTDATA_MAP`. The implemented string is `InvestmentData` (if `EnergyModelsInvestments` is loaded). **Kind:** `[string]` **Optional:** an empty array or a missing field results in no extension data. |

```yaml
demand:
  type: StratPeriodDemandSink
  capacity: 6
  demand_strategic: 3000
  period_duration: 48
  period_demand_minimum: 0.002
  period_demand_maximum: 0.004
  penalty_surplus: 2
  penalty_deficit: 100
  input: {Power: 1}
```

## [`LoadShiftingNode`](@id how_to-inp-loadshiftingnode)

The individual fields of a [`LoadShiftingNode`](@ref) node are described in more detail on its *[nodal page](@ref nodes-loadshiftingnode)*.
A `LoadShiftingNode` node has the fields of a *[`RefSink`](@extref EnergyModelsInputs fields-emb-node-RefSink)* node and in addition the fields of the load shifts.
The load shift fields are not converted to `TimeProfile`s.

| Field | Parameter | Description |
| :--- | :--- | :--- |
| `type` | `-` | Type of the node given as the name of the composite type, here `LoadShiftingNode`. **Kind:** `enum(NODE_MAP)` |
| `capacity` | `cap` | Demand of the node in each operational period before load shifting. **Kind:** `profile` **Restrictions:** non-negative in all operational periods. |
| `penalty_surplus` | `penalty[:surplus]` | Penalty per unit of surplus. It is not used in the constraints of the node. **Kind:** `profile` **Restrictions:** the sum of `penalty_surplus` and `penalty_deficit` is non-negative in all operational periods. |
| `penalty_deficit` | `penalty[:deficit]` | Penalty per unit of deficit. It is not used in the constraints of the node. **Kind:** `profile` **Restrictions:** the sum of `penalty_surplus` and `penalty_deficit` is non-negative in all operational periods. |
| `input` | `input` | Input resources of the node with their conversion values relative to the demand. **Kind:** `{id: number}` **Restrictions:** positive values. |
| `load_shift_times` | `load_shift_times` | Indices of the operational periods from and to which batches of load can be shifted. **Kind:** `[integer]` (an array of integers) **Restrictions:** at least 1, and the batches lie within the time structure and do not overlap. |
| `load_shifts_per_period` | `load_shifts_per_period` | Maximum number of load shifts within each group of `load_shift_times_per_period` load shift times. **Kind:** `integer` **Restrictions:** non-negative. |
| `load_shift_duration` | `load_shift_duration` | Number of operational periods of each load shift. **Kind:** `integer` **Restrictions:** positive. |
| `load_shift_magnitude` | `load_shift_magnitude` | Shifted load in each operational period of a load shift. **Kind:** `number` **Restrictions:** non-negative. |
| `load_shift_times_per_period` | `load_shift_times_per_period` | Number of load shift times in each group, within which loads can be shifted. **Kind:** `integer` **Restrictions:** positive. |
| `additional_data` | `data` | Extension data of the node as keys of `EXTDATA_MAP`. The implemented string is `InvestmentData` (if `EnergyModelsInvestments` is loaded). **Kind:** `[string]` **Optional:** an empty array or a missing field results in no extension data. |

```yaml
load_shift:
  type: LoadShiftingNode
  capacity: 25
  penalty_surplus: 100
  penalty_deficit: 1000
  input: {Power: 1}
  load_shift_times: [1, 4, 7, 10, 13, 16]
  load_shifts_per_period: 2
  load_shift_duration: 3
  load_shift_magnitude: 10
  load_shift_times_per_period: 3
```

## [Multiple input sinks](@id how_to-inp-mul_in_sink)

The individual fields of a [`MultipleInputSink`](@ref) node are described in more detail on its *[nodal page](@ref nodes-mul_in_sink)* and those of a [`BinaryMultipleInputSinkStrat`](@ref) and [`ContinuousMultipleInputSinkStrat`](@ref) node on their *[nodal page](@ref nodes-mul_in_sink_strat)*.
The three node types have the same fields as a *[`RefSink`](@extref EnergyModelsInputs fields-emb-node-RefSink)* node.
The difference is that the demand can be satisfied by several input resources.

| Field | Parameter | Description |
| :--- | :--- | :--- |
| `type` | `-` | Type of the node given as the name of the composite type, here `MultipleInputSink`, `BinaryMultipleInputSinkStrat`, or `ContinuousMultipleInputSinkStrat`. **Kind:** `enum(NODE_MAP)` |
| `capacity` | `cap` | Demand of the node in each operational period. **Kind:** `profile` **Restrictions:** non-negative in all operational periods. |
| `penalty_surplus` | `penalty[:surplus]` | Penalty per unit of surplus, that is, a delivery above the demand. **Kind:** `profile` **Restrictions:** the sum of `penalty_surplus` and `penalty_deficit` is non-negative in all operational periods. |
| `penalty_deficit` | `penalty[:deficit]` | Penalty per unit of deficit, that is, a delivery below the demand. **Kind:** `profile` **Restrictions:** the sum of `penalty_surplus` and `penalty_deficit` is non-negative in all operational periods. |
| `input` | `input` | Input resources of the node with their conversion values relative to the demand. **Kind:** `{id: number}` **Restrictions:** positive values. |
| `additional_data` | `data` | Extension data of the node as keys of `EXTDATA_MAP`. The implemented string is `InvestmentData` (if `EnergyModelsInvestments` is loaded). **Kind:** `[string]` **Restrictions:** no investment data for `BinaryMultipleInputSinkStrat` and `ContinuousMultipleInputSinkStrat`. **Optional:** an empty array or a missing field results in no extension data. |

```yaml
demand:
  type: MultipleInputSink
  capacity: 20
  penalty_surplus: 2
  penalty_deficit: 100
  input: {Power: 1, Heat: 1}
demand_binary:
  type: BinaryMultipleInputSinkStrat
  capacity: 20
  penalty_surplus: 2
  penalty_deficit: 100
  input: {Power: 1, Heat: 1}
demand_continuous:
  type: ContinuousMultipleInputSinkStrat
  capacity: 20
  penalty_surplus: 2
  penalty_deficit: 100
  input: {Power: 1, Heat: 1}
```

## [`MinUpDownTimeNode`](@id how_to-inp-minupdowntimenode)

The individual fields of a [`MinUpDownTimeNode`](@ref) node are described in more detail on its *[nodal page](@ref nodes-minupdowntimenode)*.
A `MinUpDownTimeNode` node has the fields of a *[`RefNetworkNode`](@extref EnergyModelsInputs fields-emb-node-RefNetworkNode)* node and in addition the minimum up and down times and the load range.

| Field | Parameter | Description |
| :--- | :--- | :--- |
| `type` | `-` | Type of the node given as the name of the composite type, here `MinUpDownTimeNode`. **Kind:** `enum(NODE_MAP)` |
| `capacity` | `cap` | Installed capacity of the node in each operational period. **Kind:** `profile` **Restrictions:** non-negative in all operational periods. |
| `OPEX_variable` | `opex_var` | Variable operating expense per unit of capacity utilization. **Kind:** `profile` |
| `OPEX_fixed` | `opex_fixed` | Fixed operating expense per unit of installed capacity in each strategic period. **Kind:** `profile` **Restrictions:** non-negative in all strategic periods and without variations within a strategic period, that is, no operational, scenario, or representative variations. |
| `input` | `input` | Input resources of the node with their conversion values relative to the capacity utilization. **Kind:** `{id: number}` **Restrictions:** non-negative values. |
| `output` | `output` | Output resources of the node with their conversion values relative to the capacity utilization. **Kind:** `{id: number}` **Restrictions:** non-negative values. |
| `minimum_time_up` | `min_time_up` | Minimum duration the node must remain on after being started, given in the time unit of the operational periods. **Kind:** `number` **Restrictions:** positive and not larger than the total duration of the operational periods of a strategic period. |
| `minimum_time_down` | `min_time_down` | Minimum duration the node must remain off after being stopped, given in the time unit of the operational periods. **Kind:** `number` **Restrictions:** positive and not larger than the total duration of the operational periods of a strategic period. |
| `load_minimum` | `load_min` | Minimum capacity utilization when the node is on. **Kind:** `number` **Restrictions:** positive. |
| `load_maximum` | `load_max` | Maximum capacity utilization when the node is on. **Kind:** `number` **Restrictions:** not smaller than `load_minimum`. |
| `additional_data` | `data` | Extension data of the node as keys of `EXTDATA_MAP`. The implemented strings are `EmissionsData` and `InvestmentData` (if `EnergyModelsInvestments` is loaded). **Kind:** `[string]` **Restrictions:** at most one emission data type. **Optional:** an empty array or a missing field results in no extension data. |

```yaml
plant:
  type: MinUpDownTimeNode
  capacity: 10
  OPEX_variable: 1
  OPEX_fixed: 0
  input: {NG: 1}
  output: {Power: 0.5}
  minimum_time_up: 4
  minimum_time_down: 2
  load_minimum: 0.2
  load_maximum: 1
```

## [`ActivationCostNode`](@id how_to-inp-activationcostnode)

The individual fields of an [`ActivationCostNode`](@ref) node are described in more detail on its *[nodal page](@ref nodes-activationcostnode)*.
An `ActivationCostNode` node has the fields of a *[`RefNetworkNode`](@extref EnergyModelsInputs fields-emb-node-RefNetworkNode)* node and in addition the consumption when the node is switched on.

| Field | Parameter | Description |
| :--- | :--- | :--- |
| `type` | `-` | Type of the node given as the name of the composite type, here `ActivationCostNode`. **Kind:** `enum(NODE_MAP)` |
| `capacity` | `cap` | Installed capacity of the node in each operational period. **Kind:** `profile` **Restrictions:** non-negative in all operational periods. |
| `OPEX_variable` | `opex_var` | Variable operating expense per unit of capacity utilization. **Kind:** `profile` |
| `OPEX_fixed` | `opex_fixed` | Fixed operating expense per unit of installed capacity in each strategic period. **Kind:** `profile` **Restrictions:** non-negative in all strategic periods and without variations within a strategic period, that is, no operational, scenario, or representative variations. |
| `input` | `input` | Input resources of the node with their conversion values relative to the capacity utilization. **Kind:** `{id: number}` **Restrictions:** non-negative values. |
| `output` | `output` | Output resources of the node with their conversion values relative to the capacity utilization. **Kind:** `{id: number}` **Restrictions:** non-negative values. |
| `activation_time` | `activation_time` | Duration of the activation effect. It is not used in the constraints of the node. **Kind:** `number` |
| `activation_consumption` | `activation_consumption` | Consumption rate of the input resources in the operational period in which the node is switched on. **Kind:** `{id: number}` **Restrictions:** non-negative values, and the resources are included in `input`. |
| `additional_data` | `data` | Extension data of the node as keys of `EXTDATA_MAP`. The implemented string is `EmissionsData`. **Kind:** `[string]` **Restrictions:** at most one emission data type and no investment data. **Optional:** an empty array or a missing field results in no extension data. |

```yaml
plant:
  type: ActivationCostNode
  capacity: 10
  OPEX_variable: 1
  OPEX_fixed: 0
  input: {NG: 1}
  output: {Power: 0.5}
  activation_time: 2
  activation_consumption: {NG: 0.5}
```

## [`LimitedFlexibleInput`](@id how_to-inp-limitedflexibleinput)

The individual fields of a [`LimitedFlexibleInput`](@ref) node are described in more detail on its *[nodal page](@ref nodes-limitedflexibleinput)*.
A `LimitedFlexibleInput` node has the fields of a *[`RefNetworkNode`](@extref EnergyModelsInputs fields-emb-node-RefNetworkNode)* node and in addition limits on the share of the input resources in the total inflow.

| Field | Parameter | Description |
| :--- | :--- | :--- |
| `type` | `-` | Type of the node given as the name of the composite type, here `LimitedFlexibleInput`. **Kind:** `enum(NODE_MAP)` |
| `capacity` | `cap` | Installed capacity of the node in each operational period. **Kind:** `profile` **Restrictions:** non-negative in all operational periods. |
| `OPEX_variable` | `opex_var` | Variable operating expense per unit of capacity utilization. **Kind:** `profile` |
| `OPEX_fixed` | `opex_fixed` | Fixed operating expense per unit of installed capacity in each strategic period. **Kind:** `profile` **Restrictions:** non-negative in all strategic periods and without variations within a strategic period, that is, no operational, scenario, or representative variations. |
| `resource_limits` | `limit` | Maximum share of the input resources in the total inflow. Input resources without a limit are not constrained. **Kind:** `{id: number}` **Restrictions:** values in the range [0, 1], and the resources are included in `input`. |
| `input` | `input` | Input resources of the node with the inverse of their conversion values relative to the capacity utilization. **Kind:** `{id: number}` **Restrictions:** positive values. |
| `output` | `output` | Output resources of the node with their conversion values relative to the capacity utilization. **Kind:** `{id: number}` **Restrictions:** non-negative values. |
| `additional_data` | `data` | Extension data of the node as keys of `EXTDATA_MAP`. The implemented strings are `EmissionsData` and `InvestmentData` (if `EnergyModelsInvestments` is loaded). **Kind:** `[string]` **Restrictions:** at most one emission data type. **Optional:** an empty array or a missing field results in no extension data. |

```yaml
boiler:
  type: LimitedFlexibleInput
  capacity: 10
  OPEX_variable: 1
  OPEX_fixed: 0
  resource_limits: {H₂: 0.3}
  input: {NG: 1.7, H₂: 1.8}
  output: {Power: 0.9}
```

## [`Combustion`](@id how_to-inp-combustion)

The individual fields of a [`Combustion`](@ref) node are described in more detail on its *[nodal page](@ref nodes-combustion)*.
A `Combustion` node has the fields of a `LimitedFlexibleInput` node and in addition the residual heat resource, which closes the energy balance.

| Field | Parameter | Description |
| :--- | :--- | :--- |
| `type` | `-` | Type of the node given as the name of the composite type, here `Combustion`. **Kind:** `enum(NODE_MAP)` |
| `capacity` | `cap` | Installed capacity of the node in each operational period. **Kind:** `profile` **Restrictions:** non-negative in all operational periods. |
| `OPEX_variable` | `opex_var` | Variable operating expense per unit of capacity utilization. **Kind:** `profile` |
| `OPEX_fixed` | `opex_fixed` | Fixed operating expense per unit of installed capacity in each strategic period. **Kind:** `profile` **Restrictions:** non-negative in all strategic periods and without variations within a strategic period, that is, no operational, scenario, or representative variations. |
| `resource_limits` | `limit` | Maximum share of the input resources in the total inflow. Input resources without a limit are not constrained. **Kind:** `{id: number}` **Restrictions:** values in the range [0, 1], and the resources are included in `input`. |
| `resource_heat` | `heat_res` | Id of the residual heat resource, which accounts for the energy losses. **Kind:** `id(resource)` **Restrictions:** included in `output` with a positive value. |
| `input` | `input` | Input resources of the node with the inverse of their conversion values relative to the capacity utilization. **Kind:** `{id: number}` **Restrictions:** positive values. |
| `output` | `output` | Output resources of the node with their conversion values relative to the capacity utilization. **Kind:** `{id: number}` **Restrictions:** non-negative values. |
| `additional_data` | `data` | Extension data of the node as keys of `EXTDATA_MAP`. The implemented strings are `EmissionsData` and `InvestmentData` (if `EnergyModelsInvestments` is loaded). **Kind:** `[string]` **Restrictions:** at most one emission data type. **Optional:** an empty array or a missing field results in no extension data. |

```yaml
boiler:
  type: Combustion
  capacity: 10
  OPEX_variable: 1
  OPEX_fixed: 0
  resource_limits: {H₂: 0.3}
  resource_heat: Heat
  input: {NG: 1.7, H₂: 1.8}
  output: {Power: 0.9, Heat: 0.5}
```

## [`FlexibleOutput`](@id how_to-inp-flexibleoutput)

The individual fields of a [`FlexibleOutput`](@ref) node are described in more detail on its *[nodal page](@ref nodes-FlexibleOutput)*.
A `FlexibleOutput` node has the same fields as a *[`RefNetworkNode`](@extref EnergyModelsInputs fields-emb-node-RefNetworkNode)* node.
The difference is that the capacity utilization is given by the sum of the outputs.

| Field | Parameter | Description |
| :--- | :--- | :--- |
| `type` | `-` | Type of the node given as the name of the composite type, here `FlexibleOutput`. **Kind:** `enum(NODE_MAP)` |
| `capacity` | `cap` | Installed capacity of the node in each operational period. **Kind:** `profile` **Restrictions:** non-negative in all operational periods. |
| `OPEX_variable` | `opex_var` | Variable operating expense per unit of capacity utilization. **Kind:** `profile` |
| `OPEX_fixed` | `opex_fixed` | Fixed operating expense per unit of installed capacity in each strategic period. **Kind:** `profile` **Restrictions:** non-negative in all strategic periods and without variations within a strategic period, that is, no operational, scenario, or representative variations. |
| `input` | `input` | Input resources of the node with their conversion values relative to the capacity utilization. **Kind:** `{id: number}` **Restrictions:** non-negative values. |
| `output` | `output` | Output resources of the node with their conversion values relative to the capacity utilization. **Kind:** `{id: number}` **Restrictions:** positive values, except for CO₂. |
| `additional_data` | `data` | Extension data of the node as keys of `EXTDATA_MAP`. The implemented strings are `EmissionsData` and `InvestmentData` (if `EnergyModelsInvestments` is loaded). **Kind:** `[string]` **Restrictions:** at most one emission data type. **Optional:** an empty array or a missing field results in no extension data. |

```yaml
plant:
  type: FlexibleOutput
  capacity: 10
  OPEX_variable: 1
  OPEX_fixed: 0
  input: {NG: 1}
  output: {Power: 0.5}
```

## [`StorageEfficiency`](@id how_to-inp-stor_eff)

The individual fields of a [`StorageEfficiency`](@ref) node are described in more detail on its *[nodal page](@ref nodes-stor_eff)*.
A `StorageEfficiency` node has the fields of a *[`RefStorage`](@extref EnergyModelsInputs fields-emb-node-RefStorage)* node without a discharge capacity.
The difference is that the values of the stored resource in `input` and `output` are the charge and discharge efficiencies.

The storage behavior and the storage capacities are described in the Section *[Storage element fields](@extref EnergyModelsInputs fields-shared-stor)* of `EnergyModelsInputs`.

| Field | Parameter | Description |
| :--- | :--- | :--- |
| `type` | `-` | Type of the node given as the name of the composite type, here `StorageEfficiency`. **Kind:** `enum(NODE_MAP)` |
| `storage_behavior` | `-` | Storage behavior of the node given as the name of the composite type. The implemented strings are `CyclicRepresentative` and `CyclicStrategic`. **Kind:** `enum(STORAGEBEHAVIOR_MAP)` |
| `charge_parameters_type` | `-` | Storage parameter type of the `charge` capacity given as the name of the composite type. The implemented strings are `StorCap`, `StorCapOpex`, `StorCapOpexVar`, and `StorCapOpexFixed`. **Kind:** `enum(STORAGEPARAMETERS_MAP)` |
| `charge_capacity` | `capacity` | Installed charge capacity. **Kind:** `profile` **Restrictions:** non-negative in all operational periods. |
| `charge_OPEX_variable` | `opex_var` | Variable operating expense per unit charged into the storage. **Kind:** `profile` **Required for:** `StorCapOpex` and `StorCapOpexVar` as `charge_parameters_type`. |
| `charge_OPEX_fixed` | `opex_fixed` | Fixed operating expense per unit of installed charge capacity in each strategic period. **Kind:** `profile` **Restrictions:** non-negative in all strategic periods and without variations within a strategic period, that is, no operational, scenario, or representative variations. **Required for:** `StorCapOpex` and `StorCapOpexFixed` as `charge_parameters_type`. |
| `level_parameters_type` | `-` | Storage parameter type of the `level` capacity given as the name of the composite type. The implemented strings are `StorCap`, `StorCapOpex`, `StorCapOpexVar`, and `StorCapOpexFixed`. **Kind:** `enum(STORAGEPARAMETERS_MAP)` |
| `level_capacity` | `capacity` | Installed storage capacity. **Kind:** `profile` **Restrictions:** non-negative in all operational periods. |
| `level_OPEX_variable` | `opex_var` | Variable operating expense per unit stored in the storage. **Kind:** `profile` **Required for:** `StorCapOpex` and `StorCapOpexVar` as `level_parameters_type`. |
| `level_OPEX_fixed` | `opex_fixed` | Fixed operating expense per unit of installed storage capacity in each strategic period. **Kind:** `profile` **Restrictions:** non-negative in all strategic periods and without variations within a strategic period, that is, no operational, scenario, or representative variations. **Required for:** `StorCapOpex` and `StorCapOpexFixed` as `level_parameters_type`. |
| `resource_stored` | `stor_res` | Id of the stored resource. **Kind:** `id(resource)` **Restrictions:** included in both `input` and `output`. |
| `input` | `input` | Input resources of the node. The value of the stored resource is the charge efficiency, while the values of the other resources are relative to the inflow of the stored resource. **Kind:** `{id: number}` **Restrictions:** non-negative values, and the value of the stored resource is in the range (0, 1]. |
| `output` | `output` | Output resource of the node with the discharge efficiency as value. **Kind:** `{id: number}` **Restrictions:** only the stored resource with a value in the range (0, 1]. |
| `additional_data` | `data` | Extension data of the node as keys of `EXTDATA_MAP`. The implemented string is `StorageInvestmentData` (if `EnergyModelsInvestments` is loaded). **Kind:** `[string]` **Optional:** an empty array or a missing field results in no extension data. |

```yaml
storage:
  type: StorageEfficiency
  storage_behavior: CyclicStrategic
  charge_parameters_type: StorCap
  charge_capacity: 20
  level_parameters_type: StorCap
  level_capacity: 80
  resource_stored: Power
  input: {Power: 0.95}
  output: {Power: 0.9}
```

## [`CapacityCostLink`](@id how_to-inp-capacitycostlink)

The individual fields of a [`CapacityCostLink`](@ref) are described in more detail on its *[link page](@ref links-CapacityCostLink)*.
A `CapacityCostLink` has the fields of a *[`Direct`](@extref EnergyModelsInputs fields-emb-link)* link and in addition a capacity and a price on the maximum capacity usage within each capacity price period.

The link is created with the id `<from>-<to>`, that is, `grid-factory` in the example, independent of the key of the link in the case file.

| Field | Parameter | Description |
| :--- | :--- | :--- |
| `type` | `-` | Type of the link given as the name of the composite type, here `CapacityCostLink`. **Kind:** `enum(LINK_MAP)` |
| `from` | `from` | Id of the node from which the resource flows into the link. **Kind:** `id(node)` **Restrictions:** the node has the resource `resource` as output. |
| `to` | `to` | Id of the node to which the resource flows out of the link. **Kind:** `id(node)` **Restrictions:** the node has the resource `resource` as input. |
| `formulation` | `formulation` | Formulation of the link given as the name of the composite type. The implemented string is `Linear`. **Kind:** `enum(LINK_MAP)` |
| `capacity` | `cap` | Capacity of the link for the resource `resource` in each operational period. **Kind:** `profile` **Restrictions:** non-negative in all operational periods. |
| `capacity_price` | `cap_price` | Price of the maximum capacity usage within a capacity price period. The values of the operational periods are averaged over the price period. **Kind:** `profile` **Restrictions:** non-negative in all operational periods. |
| `capacity_price_periods` | `cap_period_duration` | Duration of each capacity price period as sum of the durations of its operational periods. **Kind:** `profile` **Restrictions:** positive values and consistent with the durations of the operational periods. |
| `resource` | `cap_resource` | Id of the resource transported by the link. **Kind:** `id(resource)` |
| `additional_data` | `data` | Extension data of the link as keys of `EXTDATA_MAP`. The implemented string is `InvestmentData` (if `EnergyModelsInvestments` is loaded). **Kind:** `[string]` **Optional:** an empty array or a missing field results in no extension data. |

```yaml
grid-factory:
  type: CapacityCostLink
  from: grid
  to: factory
  formulation: Linear
  capacity: 50
  capacity_price: 10
  capacity_price_periods: 720
  resource: Power
```

## [Use input files for new types](@id how_to-inp-ext)

The extension registers its types in the mappings `NODE_MAP` and `LINK_MAP` of `EnergyModelsInputs` in its function `__init__`.
It declares no mappings of its own.
New types of other packages based on the types of `EnergyModelsFlex` require their own extension of `EnergyModelsInputs`, as described in *[Extend to work with other packages](https://energymodelsx.github.io/EnergyModelsInputs.jl/stable/extensions/general/)*:

- A new node or link type requires its registration in `NODE_MAP` or `LINK_MAP` and a method for the function `create_single_node` or `create_single_link`, as the methods of the extension are only implemented for the concrete types of `EnergyModelsFlex`.
- Fields that are not written by the methods for the supertype require a method for the function `add_additional_fields!`.

The module of the extension is accessible through `Base.get_extension(EnergyModelsFlex, :EMInpExt)` if both packages are loaded.

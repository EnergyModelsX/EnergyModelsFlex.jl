# Release notes

## Unversioned

### `EnergyModelsInputs` extension

* Added the extension `EMInpExt` for reading all types except `ElectricBattery` from input files of `EnergyModelsInputs` and writing them (requires `EnergyModelsInputs` v0.9).
* The period fields of the sinks and `capacity_price_periods` of `CapacityCostLink` with a value for each period are given as a profile of the type `partition`, *e.g.*, `{type: partition, values: [24, 24, 48]}`, or as a CSV file.

## Version 0.4.2 (2026-12-03)

### Tests

* Restructured the test set with one file per element or abstract supertype.
* Each file has the testsets *Check functions*, *Utility functions*, *Constructor methods*, and *Constraint implementation* with a case builder and expected values derived by hand.
* Added `element_optimize` to the shared helper file `test/utils.jl`.
* Added a test that runs the examples in a separate process.
* Bugs and missing checks found by the new tests are tested in their current behavior and marked with `FIXME`.

### Minor updates

* Added the accessors `min_time_up` and `min_time_down` of `MinUpDownTimeNode`.
* Clean-up of the package.

### Bug fixes

* New `check_node` methods for `ActivationCostNode`, `MultipleInputSink`, `BinaryMultipleInputSinkStrat`, and `ContinuousMultipleInputSinkStrat`.
* Added or adjusted checks in the existing methods of `MinUpDownTimeNode`, `PeriodDemandSink`, `StratPeriodDemandSink`, `CapacityCostLink`, `LimitedFlexibleInput`, `Combustion`, `FlexibleOutput`, `StorageEfficiency`, and `LoadShiftingNode`.
* Added a method of `link_data` for `CapacityCostLink`, so that its field `data` is used, *e.g.*, for investments.
* Fixed the model creation of `MinUpDownTimeNode` for minimum times covered by a single operational period.

### Documentation

* Corrected typos and stale descriptions in all docstrings and comments.
* Fixed typos and logical errors in the documentation pages and added the missing elements `InflexibleSource`, `FlexibleOutput`, and `CapacityCostLink` to the overview.
* Restructured the examples with a common subsection structure and comments for all fields.
* Adjusted the duration of the capacity price periods in the `CapacityCostLink` example to illustrate the link usage.
* Corrected the documentation pages of `ActivationCostNode`, `Combustion`, `LimitedFlexibleInput`, `LoadShiftingNode`, `MinUpDownTimeNode`, and `StratPeriodDemandSink`.

## Version 0.4.1 (2026-09-29)

* Improved the documentation for `StorageEfficiency` to highlight that the dictionary `output` can only include the stored resource, as the other resources are not included.
* Incorporated a check for this, as it is considered a model bug.
* Improved the test set for `StorageEfficiency`.

## Version 0.4.0 (2026-07-06)

### Breaking changes

#### Rework of `PeriodDemandSink`

* Rewrote `PeriodDemandSink` with `PeriodPartition` (introduced in *[`TimeStruct` 0.9.12](https://github.com/sintefore/TimeStruct.jl/releases/tag/v0.9.12)*) to increase flexibility of the node with respect to the time structure.
* Rewriting changed input arguments as well as behavior of the node.

#### Rework of `CapacityCostLink`

* Rewrote `CapacityCostLink` with `PeriodPartition` (introduced in *[`TimeStruct` 0.9.12](https://github.com/sintefore/TimeStruct.jl/releases/tag/v0.9.12)*) to increase flexibility of the link with respect to the time structure.
* Rewriting requires adjustment of the parameters due to changed meaning of some of the values.

### New node `StratPeriodDemandSink`

* Introduced new node type `StratPeriodDemandSink` as subtype of `AbstractPeriodDemandSink`.
* Node to be used for strategic demands and lower and upper bounds for satisfying the demand within a demand period.

## Version 0.3.0 (2026-04-16)

### Breaking changes

* Adjusted to [`EnergyModelsBase` v0.10.0](https://github.com/EnergyModelsX/EnergyModelsBase.jl/releases/tag/v0.10.0) and [`EnergyModelsRenewableProducers` v0.7.0](https://github.com/EnergyModelsX/EnergyModelsRenewableProducers.jl/releases/tag/v0.7.0):
  * Breaking change required as early retirement is now allowed.
  * Early retirement changes the model behavior.
  * Model worked without adjustments except for compatibility updates.
  * Breaking change still included to maintain the possibility to do bug fixes in version 0.1.x for existing models with `EnergyModelsBase` v0.9.x.
  * Moved from `Data` to `ExtensionData` in fields and tests.
* Improved `MinUpDownTimeNode`:
  * Rewrote the function `constraints_capacity` based on core functionality.
  * Updated the test set to identify all potential problems with the node.
  * Renamed field names of the type.

### Additional changes

* Updated CI versions.
* Fixed errors in the documentation.

## Version 0.2.11 (2026-02-16)

### Enhancements

* Extended the link `CapacityCostLink` to also accept a vector of durations for the individual sub periods.

## Version 0.2.10 (2026-01-05)

### Enhancements

* Added the new link `CapacityCostLink`.
* Added the nodes `InflexibleSource` and `FlexibleOutput`.

### Adjustments

* Removed `ext/EMGUIExt/descriptive_names.yml` as this will now be provided directly in `EnergyModelsGUI`.
* Removed `docs/src/example/flexible_demand.md` as the markdown versions of the example files are now generated automatically (and these are thus added to the `.gitignore`-file).

## Version 0.2.9 (2025-07-08)

* Adjusted to [`EnergyModelsBase` v0.9.0](https://github.com/EnergyModelsX/EnergyModelsBase.jl/releases/tag/v0.9.0):
  * Increased version number for EMB.
  * Replaced `variables_node` with `variables_element`.

### Bugfix

* Fixed a bug in `MultipleInputStrat` nodes:
  * The variables were declared over all input resources of a nodes of this type.
  * As a consequence, unconstrained variables were declared when multiple nodes with differing inputs were included.
  * In the worst case, this could lead to an unbound problem if the surplus penalty was negative.

## Version 0.2.8 (2025-07-04)

### Public release on GitHub

* Released the existing version so that case studies in the project [FLEX4FACT](https://flex4fact.eu/) are running without any problems.
* Release depends on old versions of `EnergyModelsBase`.
* It is planned to update the model to the latest version within a short period of time.

## Version 0.2.7 (2025-02-17)

### Enhancement

* Add a Combustion node

## Version 0.2.6 (2025-02-14)

### Enhancement

* Added more checks, documentation and tests.
* Replaced `Combustion` with `LimitedFlexibleInput` where the inverse convention of the conversion ratio is used for the input resources.
* Renamed `AbstractMachineryDemand` to `AbstractMultipleInputSinkStrat` with `AbstractMultipleInputSink` as supertype.
* Renamed `BinaryMachineryDemand` and `ContinuousMachineryDemand` to `BinaryMultipleInputSinkStrat` and `ContinuousMultipleInputSinkStrat`, respectively.
  Also generalized the `electrification` variable to the variable `input_frac_strat` which enables more input resources.
* Add documentation, NEWS and README.
* Adjusted code to comply with Aqua requirements and to comply with EMX standards.
* Added descriptive names for variables introduced in `EnergyModelsFlex` to be used in `EnergyModelsGUI`.
* Added new nodes for SPS, remove redundant constraint for `PayAsProducedPPA` and dispatch on `AbstractNonDisRES` (instead of `Source`).
* Improve documentation of `LoadShiftingNode`, use Int-type where appropriate and fix minor bug in load shift constraints.

## Version 0.2.5 (2024-11-12)

### Enhancement

* Add SPS nodes.

## Version 0.2.4 (2024-11-01)

### Enhancement

* Add `PayAsProducedPPA` node.

## Version 0.2.3 (2024-10-29)

### Enhancement

* Version update.

## Version 0.2.2 (2024-10-10)

### Enhancement

* Create an abstract base type for `PeriodDemandSink`.

## Version 0.2.1 (2024-10-09)

### Enhancement

* Add `demand_sink_surplus` slack variable.

## Version 0.2.0 (2024-10-08)

### Enhancement

* `BatteryStorage` cannot be included before it is updated to `EnergyModelsBase` v0.8.0.

## Version 0.1.1 (2024-06-18)

### Enhancement

* Make `BatteryStorage` work when included in investment models, note that investments in `BatteryStorage` needs further development.

## Version 0.1.0 (2024-04-16)

### Initial (skeleton) version

* Make it into a package.

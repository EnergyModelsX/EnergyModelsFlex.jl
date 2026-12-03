# Running the examples

You have to add the package `EnergyModelsFlex` to your current project in order to run the examples.
The examples use in addition the packages listed in `examples/Project.toml` (*e.g.*, `HiGHS` and `PrettyTables`), which have to be added as well.

How to add packages is explained in the *[Quick start](https://energymodelsx.github.io/EnergyModelsFlex.jl/stable/manual/quick-start/)* of the documentation.

You can run from the Julia REPL the following code:

```julia
# Import EnergyModelsFlex
using EnergyModelsFlex

# Get the path of the examples directory
exdir = joinpath(pkgdir(EnergyModelsFlex), "examples")

# Include the code into the Julia REPL to run the examples
include(joinpath(exdir, "flexible_demand.jl"))
include(joinpath(exdir, "capacity_cost_link.jl"))
```

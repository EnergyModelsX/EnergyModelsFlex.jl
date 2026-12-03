module EMInpExt

using EnergyModelsBase
using EnergyModelsFlex
using EnergyModelsInputs
using EnergyModelsInputs: NODE_MAP
using EnergyModelsInputs.OrderedCollections: OrderedDict
using EnergyModelsRenewableProducers: NonDisRES
using TimeStruct

const EMB = EnergyModelsBase
const EMF = EnergyModelsFlex
const EMInp = EnergyModelsInputs

include(joinpath("add_functions", "node.jl"))
include("utils.jl")

function __init__()
    NODE_MAP["PayAsProducedPPA"] = PayAsProducedPPA
    NODE_MAP["InflexibleSource"] = InflexibleSource

    NODE_MAP["MultipleInputSink"] = MultipleInputSink
    NODE_MAP["BinaryMultipleInputSinkStrat"] = BinaryMultipleInputSinkStrat
    NODE_MAP["ContinuousMultipleInputSinkStrat"] = ContinuousMultipleInputSinkStrat

    NODE_MAP["FlexibleOutput"] = FlexibleOutput
end

end

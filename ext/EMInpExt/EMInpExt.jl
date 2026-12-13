module EMInpExt

using EnergyModelsBase
using EnergyModelsFlex
using EnergyModelsInputs
using EnergyModelsInputs: AbstractCaseData, map_type, LINK_MAP, NODE_MAP
using EnergyModelsInputs.OrderedCollections: OrderedDict
using EnergyModelsRenewableProducers: NonDisRES
using TimeStruct

const EMB = EnergyModelsBase
const EMF = EnergyModelsFlex
const EMInp = EnergyModelsInputs

include(joinpath("add_functions", "link.jl"))
include(joinpath("add_functions", "node.jl"))
include(joinpath("create_input_functions", "link.jl"))
include(joinpath("create_input_functions", "node.jl"))
include("utils.jl")

function __init__()
    NODE_MAP["PayAsProducedPPA"] = PayAsProducedPPA
    NODE_MAP["InflexibleSource"] = InflexibleSource

    NODE_MAP["PeriodDemandSink"] = PeriodDemandSink
    NODE_MAP["StratPeriodDemandSink"] = StratPeriodDemandSink
    NODE_MAP["LoadShiftingNode"] = LoadShiftingNode
    NODE_MAP["MultipleInputSink"] = MultipleInputSink
    NODE_MAP["BinaryMultipleInputSinkStrat"] = BinaryMultipleInputSinkStrat
    NODE_MAP["ContinuousMultipleInputSinkStrat"] = ContinuousMultipleInputSinkStrat

    NODE_MAP["MinUpDownTimeNode"] = MinUpDownTimeNode
    NODE_MAP["ActivationCostNode"] = ActivationCostNode
    NODE_MAP["LimitedFlexibleInput"] = LimitedFlexibleInput
    NODE_MAP["Combustion"] = Combustion
    NODE_MAP["FlexibleOutput"] = FlexibleOutput

    NODE_MAP["StorageEfficiency"] = StorageEfficiency

    LINK_MAP["CapacityCostLink"] = CapacityCostLink
end

end

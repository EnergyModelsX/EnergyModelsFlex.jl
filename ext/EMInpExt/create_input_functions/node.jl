function EMInp.add_additional_fields!(map::OrderedDict{String,Any}, ::MinUpDownTimeNode)
    map["minimum_time_up"] = EMF.min_time_up
    map["minimum_time_down"] = EMF.min_time_down
    map["load_minimum"] = x -> x.load_min
    map["load_maximum"] = x -> x.load_max
end
function EMInp.add_additional_fields!(map::OrderedDict{String,Any}, ::ActivationCostNode)
    map["activation_time"] = x -> x.activation_time
    map["activation_consumption"] = EMF.activation_consumption
end
function EMInp.add_additional_fields!(map::OrderedDict{String,Any}, ::LimitedFlexibleInput)
    map["resource_limits"] = x -> x.limit
end
function EMInp.add_additional_fields!(map::OrderedDict{String,Any}, ::Combustion)
    map["resource_limits"] = x -> x.limit
    map["resource_heat"] = EMF.heat_resource
end

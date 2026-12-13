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
function EMInp.add_additional_fields!(map::OrderedDict{String,Any}, ::PeriodDemandSink)
    map["period_duration"] = EMF.period_duration
    map["period_demand"] = EMF.period_demand
end
function EMInp.add_additional_fields!(map::OrderedDict{String,Any}, ::StratPeriodDemandSink)
    map["demand_strategic"] = EMF.strategic_demand
    map["period_duration"] = EMF.period_duration
    map["period_demand_minimum"] = EMF.period_demand_min
    map["period_demand_maximum"] = EMF.period_demand_max
end
function EMInp.add_additional_fields!(map::OrderedDict{String,Any}, ::LoadShiftingNode)
    map["load_shift_times"] = x -> x.load_shift_times
    map["load_shifts_per_period"] = x -> x.load_shifts_per_period
    map["load_shift_duration"] = x -> x.load_shift_duration
    map["load_shift_magnitude"] = x -> x.load_shift_magnitude
    map["load_shift_times_per_period"] = x -> x.load_shift_times_per_period
end

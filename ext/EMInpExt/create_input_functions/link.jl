function EMInp.add_additional_fields!(map::OrderedDict{String,Any}, ::CapacityCostLink)
    map["formulation"] = x -> nameof(typeof(formulation(x)))
    map["capacity"] = capacity
    map["capacity_price"] = EMF.cap_price
    map["capacity_price_periods"] = EMF.period_duration
    map["resource"] = EMF.cap_resource
end

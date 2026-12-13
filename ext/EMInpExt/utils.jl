EMInp._warn_type(::Type{PayAsProducedPPA}, ::Type{NonDisRES}, ::Any) = nothing
EMInp._warn_type(::Type{InflexibleSource}, ::Type{RefSource}, ::Any) = nothing
EMInp._warn_type(::Type{MultipleInputSink}, ::Type{RefSink}, ::Any) = nothing
EMInp._warn_type(::Type{BinaryMultipleInputSinkStrat}, ::Type{RefSink}, ::Any) = nothing
EMInp._warn_type(::Type{ContinuousMultipleInputSinkStrat}, ::Type{RefSink}, ::Any) = nothing
EMInp._warn_type(::Type{FlexibleOutput}, ::Type{RefNetworkNode}, ::Any) = nothing
EMInp._warn_type(::Type{StorageEfficiency}, ::Type{RefStorage}, ::Any) = nothing

"""
    EMB.check_node(n::PeriodDemandSink, 𝒯, modeltype::EnergyModel, check_timeprofiles::Bool)

This method checks that a [`PeriodDemandSink`](@ref) node is valid.

## Checks
- The field `cap` is required to be non-negative.
- The values of the dictionary `input` are required to be non-negative.
- The dictionary `penalty` is required to have the keys `:deficit` and `:surplus`.
- The values `:deficit` and `:surplus` of the dictionary `penalty` are required to be
  indexable by a `PeriodPartition`.
- The sum of the values `:deficit` and `:surplus` in the dictionary `penalty` has to be
  non-negative to avoid an infeasible model.
- The field `period_duration` is required to be indexable by a `PeriodPartition` and the
  individual periods must all satisfy the specified duration(s).
- The field `period_demand` is required to be non-negative and indexable by a
  `PeriodPartition`.
"""
function EMB.check_node(
    n::PeriodDemandSink,
    𝒯,
    modeltype::EnergyModel,
    check_timeprofiles::Bool,
)
    per_dur = period_duration(n)
    bool = true

    # The demand periods can only be calculated if the profile is indexable by a
    # `PeriodPartition`
    message = "are not allowed for the field `:period_duration`."
    bool_dur = EMB.check_partition_profile(per_dur, message)
    𝒯ᵖᵈ = bool_dur ? periods(n, 𝒯) : nothing

    @assert_or_log(
        all(capacity(n, t) ≥ 0 for t ∈ 𝒯),
        "The capacity must be non-negative."
    )
    @assert_or_log(
        all(inputs(n, p) ≥ 0 for p ∈ inputs(n)),
        "The values for the Dictionary `input` must be non-negative."
    )
    @assert_or_log(
        :surplus ∈ keys(n.penalty) && :deficit ∈ keys(n.penalty),
        "The entries `:surplus` and `:deficit` are required in the dictionary `penalty`."
    )
    if :surplus ∈ keys(n.penalty)
        message = "are not allowed for the key `:surplus` in the dictionary `penalty`."
        bool *= EMB.check_partition_profile(surplus_penalty(n), message)
    else
        bool = false
    end
    if :deficit ∈ keys(n.penalty)
        message = "are not allowed for the key `:deficit` in the dictionary `penalty`."
        bool *= EMB.check_partition_profile(deficit_penalty(n), message)
    else
        bool = false
    end

    if bool && bool_dur
        @assert_or_log(
            all(surplus_penalty(n, t_pd) + deficit_penalty(n, t_pd) ≥ 0 for t_pd ∈ 𝒯ᵖᵈ),
            "An inconsistent combination of `:surplus` and `:deficit` leads to an infeasible model."
        )
    end

    if bool_dur
        @assert_or_log(
            all(sum(duration(t) for t ∈ t_pd) ≥ per_dur[t_pd] for t_pd ∈ 𝒯ᵖᵈ),
            "The duration of the last period on the `SimpleTimes` level is shorter than " *
            "specified. This is caused by inconsistently specified `period_duration` and " *
            "time structure."
        )
    end

    message = "are not allowed for the field `:period_demand`."
    bool = EMB.check_partition_profile(period_demand(n), message)
    if bool && bool_dur
        @assert_or_log(
            all(period_demand(n, t_pd) ≥ 0 for t_pd ∈ 𝒯ᵖᵈ),
            "The period demand must be non-negative."
        )
    end
end
"""
    EMB.check_node(n::StratPeriodDemandSink, 𝒯, modeltype::EnergyModel, check_timeprofiles::Bool)

This method checks that a [`StratPeriodDemandSink`](@ref) node is valid.

## Checks
- The field `cap` is required to be non-negative.
- The values of the dictionary `input` are required to be non-negative.
- The dictionary `penalty` is required to have the keys `:deficit` and `:surplus`.
- The values `:deficit` and `:surplus` of the dictionary `penalty` are required to be
  indexable by a `StrategicPeriod`.
- The sum of the values `:deficit` and `:surplus` in the dictionary `penalty` has to be
  non-negative to avoid an infeasible model.
- The strategic demand must be non-negative and indexable by a strategic period.
- The maximum capacity per operational period must be sufficient to satisfy the strategic
  demand. A warning is printed if this is not the case and the field `data` contains no
  investment data, as the capacity can then be increased.
- The field `period_duration` is required to be indexable by a `PeriodPartition` and the
  individual periods must all satisfy the specified duration(s).
- The field `period_min` is required to be in the range [0, 1], indexable by a
  `PeriodPartition`. The sum over all demand periods of a strategic period, *i.e.*, of all
  representative periods, weighted with the probability of the operational scenarios,
  should be smaller than or equal to 1 (only a warning is thrown, as the model is still
  solvable). A warning is also thrown if the minimum energy of a demand period, *i.e.*, the
  fraction of the strategic demand, exceeds the energy that the capacity can deliver within
  the demand period and the field `data` contains no investment data.
- The field `period_max` is required to be in the range [0, 1] and indexable by a
  `PeriodPartition`. The sum over all demand periods of a strategic period, *i.e.*, of all
  representative periods, weighted with the probability of the operational scenarios,
  should be larger than or equal to 1 (only a warning is thrown, as the model is still
  solvable).
- A warning is thrown if the field `period_min` is larger than the field `period_max` in any
  demand period, provided that both fields are in the range [0, 1].
"""
function EMB.check_node(
    n::StratPeriodDemandSink,
    𝒯,
    modeltype::EnergyModel,
    check_timeprofiles::Bool,
)
    𝒯ᴵⁿᵛ = strategic_periods(𝒯)
    per_dur = period_duration(n)
    bool = true

    # The demand periods can only be calculated if the profile is indexable by a
    # `PeriodPartition`
    message = "are not allowed for the field `:period_duration`."
    bool_dur = EMB.check_partition_profile(per_dur, message)
    𝒯ᵖᵈ = bool_dur ? periods(n, 𝒯) : nothing

    bool_cap = all(capacity(n, t) ≥ 0 for t ∈ 𝒯)
    @assert_or_log(bool_cap, "The capacity must be non-negative.")
    @assert_or_log(
        all(inputs(n, p) ≥ 0 for p ∈ inputs(n)),
        "The values for the Dictionary `input` must be non-negative."
    )
    @assert_or_log(
        :surplus ∈ keys(n.penalty) && :deficit ∈ keys(n.penalty),
        "The entries `:surplus` and `:deficit` are required in the dictionary `penalty`."
    )
    if :surplus ∈ keys(n.penalty)
        message = "are not allowed for the key `:surplus` in the dictionary `penalty`."
        bool *= EMB.check_strategic_profile(surplus_penalty(n), message)
    else
        bool = false
    end
    if :deficit ∈ keys(n.penalty)
        message = "are not allowed for the key `:deficit` in the dictionary `penalty`."
        bool *= EMB.check_strategic_profile(deficit_penalty(n), message)
    else
        bool = false
    end

    if bool && bool_dur
        @assert_or_log(
            all(surplus_penalty(n, t_pd) + deficit_penalty(n, t_pd) ≥ 0 for t_pd ∈ 𝒯ᵖᵈ),
            "An inconsistent combination of `:surplus` and `:deficit` leads to an infeasible model."
        )
    end

    message = "are not allowed for the field `:strat_demand`."
    bool = EMB.check_strategic_profile(strategic_demand(n), message)
    bool_demand = bool
    # The capacity can be increased through investments
    bool_inv = any(isa(data, EMB.InvestmentData) for data ∈ node_data(n))
    if bool
        bool_strat = all(strategic_demand(n, t_inv) ≥ 0 for t_inv ∈ 𝒯ᴵⁿᵛ)
        @assert_or_log(bool_strat, "The strategic demand must be non-negative." )
        bool_strat *= any(
                sum(capacity(n, t) * scale_op_sp(t_inv, t) for t ∈ t_inv) <
                    strategic_demand(n, t_inv)
            for t_inv ∈ 𝒯ᴵⁿᵛ) * all(capacity(n, t) ≥ 0 for t ∈ 𝒯)
        bool_strat *= !bool_inv
        if bool_strat
            @warn(
                "The scaled summation of the capacity in each operational period is " *
                "smaller than the strategic demand in at least one strategic period. As a " *
                "consequence, a deficit for `demand_sink_strat_deficit` is guaranteed.",
                maxlog=1
            )
        end
    end

    if bool_dur
        @assert_or_log(
            all(sum(duration(t) for t ∈ t_pd) ≥ per_dur[t_pd] for t_pd ∈ 𝒯ᵖᵈ),
            "The duration of the last period on the `SimpleTimes` level is shorter than " *
            "specified. This is caused by inconsistently specified `period_duration` and " *
            "time structure."
        )
    end

    message = "are not allowed for the field `:period_min`."
    bool = EMB.check_partition_profile(period_demand_min(n), message)
    bool_min = false
    if bool && bool_dur
        bool_min = all(0 ≤ period_demand_min(n, t_pd) ≤ 1 for t_pd ∈ 𝒯ᵖᵈ)
        @assert_or_log(
            bool_min,
            "The minimum demand to be satisfied in a period must be in the range [0, 1]."
        )
        # The sum is calculated over the demand periods of all representative periods of a
        # strategic period, weighted with the probability of the operational scenarios
        bool_sum = any(
            sum(
                probability_scen(t_osc) *
                    sum(period_demand_min(n, t_pd) for t_pd ∈ periods(n, t_osc))
            for t_rp ∈ repr_periods(t_inv) for t_osc ∈ opscenarios(t_rp)) > 1
        for t_inv ∈ 𝒯ᴵⁿᵛ)
        if bool_min && bool_sum
            @warn(
                "The sum of the minimum period demands is in at least one strategic period " *
                "larger than 1. As a consequence, a deficit for `demand_sink_deficit` is " *
                "guaranteed.",
                maxlog=1
            )
        end
        # The minimum bound is that of `constraints_capacity`, which the capacity can only
        # satisfy within the demand period if it is not increased through investments
        if bool_min && bool_demand && bool_cap && !bool_inv
            bool_cap_min = any(
                period_demand_min(n, t_pd) * strategic_demand(n, t_inv) /
                    (multiple(first(t_pd)) / duration_strat(t_inv)) >
                        sum(capacity(n, t) * duration(t) for t ∈ t_pd)
            for t_inv ∈ 𝒯ᴵⁿᵛ for t_pd ∈ periods(n, t_inv))
            if bool_cap_min
                @warn(
                    "The minimum demand of at least one demand period is larger than the " *
                    "capacity within the demand period. As a consequence, a deficit for " *
                    "`demand_sink_deficit` is guaranteed.",
                    maxlog=1
                )
            end
        end
    end

    message = "are not allowed for the field `:period_max`."
    bool *= EMB.check_partition_profile(period_demand_max(n), message)
    bool_max = false
    if bool && bool_dur
        bool_max = all(0 ≤ period_demand_max(n, t_pd) ≤ 1 for t_pd ∈ 𝒯ᵖᵈ)
        @assert_or_log(
            bool_max,
            "The maximum demand to be satisfied in a period must be in the range [0, 1]."
        )
        # The sum is calculated over the demand periods of all representative periods of a
        # strategic period, weighted with the probability of the operational scenarios
        bool_sum = any(
            sum(
                probability_scen(t_osc) *
                    sum(period_demand_max(n, t_pd) for t_pd ∈ periods(n, t_osc))
            for t_rp ∈ repr_periods(t_inv) for t_osc ∈ opscenarios(t_rp)) < 1
        for t_inv ∈ 𝒯ᴵⁿᵛ)
        if bool_max && bool_sum
            @warn(
                "The sum of the maximum period demands is in at least one strategic period " *
                "smaller than 1. As a consequence, a surplus for `demand_sink_surplus` is " *
                "guaranteed.",
                maxlog=1
            )
        end
    end

    # The comparison requires both fields to be in the range [0, 1]
    if bool && bool_dur && bool_min && bool_max
        if any(period_demand_min(n, t_pd) > period_demand_max(n, t_pd) for t_pd ∈ 𝒯ᵖᵈ)
            @warn(
                "The minimum demand through the field `period_min` is larger than the " *
                "maximum demand through the field `period_max` in at least one demand " *
                "period resulting in a guaranteed penalty",
                maxlog=1
            )
        end
    end
end

"""
    EMB.check_node(n::LoadShiftingNode, 𝒯, modeltype::EnergyModel, check_timeprofiles::Bool)

This method checks that the `LoadShiftingNode` node is valid.

It reuses the standard checks of a `Sink` node through calling the function
[`EMB.check_node_default`](@extref EnergyModelsBase.check_node_default), but adds
additional checks on the values of the dictionary `input` and the load shift fields.

## Checks
 - The field `cap` is required to be non-negative.
 - The values of the dictionary `input` are required to be positive.
 - The dictionary `penalty` is required to have the keys `:deficit` and `:surplus`.
 - The sum of the values `:deficit` and `:surplus` of the dictionary `penalty` has to be
   non-negative to avoid an infeasible model.
 - The values of load_shift_times are required to be at least 1.
 - Every batch, which starts at a value of load_shift_times and lasts for
   load_shift_duration time periods, is required to lie within the length of 𝒯.
 - The batches of the values of load_shift_times are required not to overlap.
 - The values of load_shift_magnitude are required to be non-negative.
 - The values of load_shift_duration are required to be positive.
 - The values of load_shifts_per_period are required to be non-negative.
 - The values of load_shift_times_per_period are required to be positive.
"""
function EMB.check_node(
    n::LoadShiftingNode,
    𝒯,
    modeltype::EnergyModel,
    check_timeprofiles::Bool,
)
    EMB.check_node_default(n, 𝒯, modeltype, check_timeprofiles)

    𝒯ᴵⁿᵛ = strategic_periods(𝒯)

    @assert_or_log(
        all(inputs(n, p) > 0 for p ∈ inputs(n)),
        "The values for the Dictionary `input` must be positive."
    )
    # The constraints index `collect(𝒯)` directly, with the batch of a load shift time `t`
    # covering the indices `t:(t + load_shift_duration - 1)`
    @assert_or_log(
        all(n.load_shift_times .≥ 1),
        "The values of load_shift_times must be at least 1."
    )
    @assert_or_log(
        all(n.load_shift_times .+ (n.load_shift_duration - 1) .≤ length(𝒯)),
        "The batches of the values of load_shift_times must lie within the length of 𝒯."
    )
    @assert_or_log(
        all(diff(sort(n.load_shift_times)) .≥ n.load_shift_duration),
        "The batches of the values of load_shift_times must not overlap."
    )
    @assert_or_log(
        all(n.load_shift_magnitude ≥ 0),
        "The values of load_shift_magnitude must be non-negative."
    )
    @assert_or_log(
        all(n.load_shift_duration > 0),
        "The values of load_shift_duration must be positive."
    )
    @assert_or_log(
        all(n.load_shifts_per_period ≥ 0),
        "The values of load_shifts_per_period must be non-negative."
    )
    @assert_or_log(
        n.load_shift_times_per_period > 0,
        "The values of load_shift_times_per_period must be positive."
    )
end

"""
    EMB.check_node(n::AbstractMultipleInputSink, 𝒯, modeltype::EnergyModel, check_timeprofiles::Bool)

This method checks that an [`AbstractMultipleInputSink`](@ref) node is valid.

It reuses the standard checks of a `Sink` node through calling the function
[`EMB.check_node_default`](@extref EnergyModelsBase.check_node_default), but adds
an additional check on the values of the dictionary `input`.

## Checks
- The field `cap` is required to be non-negative.
- The values of the dictionary `input` are required to be positive.
- The dictionary `penalty` is required to have the keys `:deficit` and `:surplus`.
- The sum of the values `:deficit` and `:surplus` of the dictionary `penalty` has to be
  non-negative to avoid an infeasible model.
"""
function EMB.check_node(
    n::AbstractMultipleInputSink,
    𝒯,
    modeltype::EnergyModel,
    check_timeprofiles::Bool,
)
    EMB.check_node_default(n, 𝒯, modeltype, check_timeprofiles)

    @assert_or_log(
        all(inputs(n, p) > 0 for p ∈ inputs(n)),
        "The values for the Dictionary `input` must be positive (as they appear in a " *
        "denominator)."
    )
end

"""
    EMB.check_node(n::AbstractMultipleInputSinkStrat, 𝒯, modeltype::EnergyModel, check_timeprofiles::Bool)

This method checks that an [`AbstractMultipleInputSinkStrat`](@ref) node is valid.

It reuses the standard checks of a `Sink` node through calling the function
[`EMB.check_node_default`](@extref EnergyModelsBase.check_node_default), but adds
additional checks on the values of the dictionary `input` and on the field `data`.

## Checks
- The field `cap` is required to be non-negative.
- The values of the dictionary `input` are required to be positive.
- The dictionary `penalty` is required to have the keys `:deficit` and `:surplus`.
- The sum of the values `:deficit` and `:surplus` of the dictionary `penalty` has to be
  non-negative to avoid an infeasible model.
- The field `data` is required to contain no investment data, as investments would lead
  to bilinear constraints.
"""
function EMB.check_node(
    n::AbstractMultipleInputSinkStrat,
    𝒯,
    modeltype::EnergyModel,
    check_timeprofiles::Bool,
)
    EMB.check_node_default(n, 𝒯, modeltype, check_timeprofiles)

    @assert_or_log(
        all(inputs(n, p) > 0 for p ∈ inputs(n)),
        "The values for the Dictionary `input` must be positive (as they appear in a " *
        "denominator)."
    )
    @assert_or_log(
        !any(isa(data, EMB.InvestmentData) for data ∈ node_data(n)),
        "The node does not allow for investments, so the field `data` must not contain " *
        "investment data."
    )
end

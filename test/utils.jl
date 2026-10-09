"""
    a ≲ b

Approximate ≤ comparison with absolute tolerance `TEST_ATOL`.
"""
≲(a::Real, b::Real) = a ≤ b + TEST_ATOL

"""
    a ≳ b

Approximate ≥ comparison with absolute tolerance `TEST_ATOL`.
"""
≳(a::Real, b::Real) = a + TEST_ATOL ≥ b

"""
    element_optimize(el_mod_fun::Function, el_test_fun::Function; kwargs...)

Create the model through `el_mod_fun`, optimize it, test the optimization status and run
the standard tests from `el_test_fun`.

The `kwargs` are directly forwarded to `el_mod_fun`.
"""
function element_optimize(el_mod_fun::Function, el_test_fun::Function; kwargs...)
    m, case, modeltype = el_mod_fun(; kwargs...)
    set_optimizer(m, OPTIMIZER)
    optimize!(m)

    @test termination_status(m) == MOI.OPTIMAL
    if termination_status(m) != MOI.OPTIMAL
        @show termination_status(m)
    end
    el_test_fun(m, case)
    return m, case, modeltype
end

"""
    general_tests(m)

Perform general tests on the optimization model `m`, such as checking for optimality.
"""
function general_tests(m)
    # Check if the solution is optimal.
    @testset "optimal solution" begin
        @test termination_status(m) == MOI.OPTIMAL

        if termination_status(m) != MOI.OPTIMAL
            @show termination_status(m)
        end
    end
end

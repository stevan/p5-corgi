package Corgi::Machine;
use v5.40;
use experimental qw[ class switch ];
use Scalar::Util 'blessed';

class Corgi::Machine {
    field %primitives;  # Built-in operations
    field $debug = 0;   # Debug flag

    method load_primitives ($prims) {
        %primitives = %$prims;
    }

    method run ($expr, $initial_env = {}) {
        return $self->eval($expr, $initial_env, ['HALT']);
    }

    # Main eval: (Control, Environment, Kontinuation)
    method eval ($expr, $env, $k) {
        say "EVAL: ", (blessed $expr // ref($expr) // 'scalar') if $debug;

        # If expr is already a value (CLOSURE), just apply continuation
        if (ref($expr) eq 'Corgi::Closure') {
            return $self->apply_kont($k, $expr, $env);
        }

        given (blessed $expr) {
            when ('Corgi::AST::Term') {
                # Terminal value - check if it's a variable or constant
                if ($expr->name eq 'ident') {
                    # Variable lookup
                    my $var = $expr->value;
                    die "Unbound variable: $var" unless exists $env->{$var};
                    return $self->apply_kont($k, $env->{$var}, $env);
                } else {
                    # Constant value
                    return $self->apply_kont($k, $expr->value, $env);
                }
            }

            when ('Corgi::AST::Void') {
                return $self->apply_kont($k, undef, $env);
            }

            when ('Corgi::AST::Apply') {
                # Function application: eval func, then args, then apply
                my $new_k = ['APPLY_FUNC', $expr->args, $env, $k];
                return $self->eval($expr->func, $env, $new_k);
            }

            when ('Corgi::AST::BinOp') {
                # Special case: -> creates a closure (lambda)
                if ($expr->name eq '->') {
                    # Left side must be a BIND node
                    die "Lambda parameter must be BIND, got: " . (blessed($expr->first) // 'undef')
                        unless blessed($expr->first) eq 'Corgi::AST::Bind';

                    my $closure = Corgi::Closure->new(
                        param => $expr->first->ident,
                        body  => $expr->other,
                        env   => $env
                    );
                    return $self->apply_kont($k, $closure, $env);
                }

                # Regular binary operation: eval left first
                my $new_k = ['BINOP_LEFT', $expr, $env, $k];
                return $self->eval($expr->first, $env, $new_k);
            }

            default {
                die "Unknown expression type: " . (blessed $expr // ref($expr) // 'scalar');
            }
        }
    }

    # Apply continuation
    method apply_kont ($k, $value, $env) {
        my $tag = $k->[0];
        say "KONT: $tag" if $debug;

        given ($tag) {
            when ('HALT') {
                return $value;  # We're done!
            }

            when ('BINOP_LEFT') {
                # Left side evaluated, now eval right side
                my (undef, $expr, $saved_env, $rest_k) = @$k;
                my $new_k = ['BINOP_RIGHT', $expr->name, $value, $saved_env, $rest_k];
                return $self->eval($expr->other, $saved_env, $new_k);
            }

            when ('BINOP_RIGHT') {
                # Both sides evaluated, apply operator
                my (undef, $op, $left_val, $saved_env, $rest_k) = @$k;
                my $result = $self->apply_binop($op, $left_val, $value, $saved_env);
                return $self->apply_kont($rest_k, $result, $env);
            }

            when ('APPLY_FUNC') {
                # Function evaluated, now eval arguments
                my (undef, $arg_exprs, $saved_env, $rest_k) = @$k;
                if (@$arg_exprs == 0) {
                    # No arguments, apply immediately
                    return $self->apply_closure($value, [], $env, $rest_k);
                } else {
                    # Eval arguments left-to-right
                    my $new_k = ['APPLY_ARGS', $value, [], $arg_exprs, $saved_env, $rest_k];
                    return $self->eval($arg_exprs->[0], $saved_env, $new_k);
                }
            }

            when ('APPLY_ARGS') {
                # Accumulate evaluated arguments
                my (undef, $func, $evaled_args, $remaining_exprs, $saved_env, $rest_k) = @$k;
                push @$evaled_args, $value;

                if (@$evaled_args < @$remaining_exprs) {
                    # More arguments to evaluate
                    my $next_idx = scalar @$evaled_args;
                    my $new_k = ['APPLY_ARGS', $func, $evaled_args, $remaining_exprs, $saved_env, $rest_k];
                    return $self->eval($remaining_exprs->[$next_idx], $saved_env, $new_k);
                } else {
                    # All arguments evaluated, apply function
                    return $self->apply_closure($func, $evaled_args, $env, $rest_k);
                }
            }

            default {
                die "Unknown continuation: $tag";
            }
        }
    }

    # Apply a binary operator
    method apply_binop ($op, $left, $right, $env) {
        # Check if it's a primitive operation
        if (exists $primitives{$op}) {
            return $primitives{$op}->($left, $right);
        }

        # Handle special operators
        given ($op) {
            when (';') {
                # Sequence: discard left, return right
                return $right;
            }
            when (',') {
                # List cons: create pair/list
                return [$left, $right];
            }
            when (':') {
                # Pair construction
                return { left => $left, right => $right };
            }
            when ('.') {
                # Member access (simplified - left should be a hash)
                if (ref($left) eq 'HASH') {
                    return $left->{$right};
                }
                die "Member access on non-object";
            }
            default {
                die "Unknown binary operator: $op";
            }
        }
    }

    # Apply a closure (user-defined function)
    method apply_closure ($func, $arg_vals, $env, $k) {
        if (ref($func) eq 'Corgi::Closure') {
            # Single parameter only (curried)
            die "Arity mismatch: expected 1 arg, got " . scalar(@$arg_vals)
                unless @$arg_vals == 1;

            # Create new environment extending closure's captured environment
            my $new_env = { %{$func->env} };  # Copy closure environment

            # Bind single parameter to argument value
            $new_env->{$func->param} = $arg_vals->[0];

            # Evaluate body in new environment
            return $self->eval($func->body, $new_env, $k);
        } else {
            die "Cannot apply non-function: " . (ref($func) || $func);
        }
    }
}

1;


use v5.40;
use experimental qw[ class switch ];

## -----------------------------------------------------------------------------

class OP {
    field $name :param :reader;
}

class TERM :isa(OP) {
    field $value :param :reader;

    method to_string {
        sprintf '[VAL(%s):%s]' => $self->name, $value
    }
}

class VOID :isa(OP) {
    method to_string {
        '[VOID]'
    }
}

class BIND :isa(OP) {
    field $ident :param :reader;  # identifier being bound

    method to_string {
        sprintf '[BIND:%s]' => $ident;
    }
}

class APPLY :isa(OP) {
    field $func :param :reader;  # AST node (function expression)
    field $args :param :reader;  # arrayref of AST nodes

    method to_string {
        sprintf '[APPLY %s (%s)]' => $func->to_string, join(', ', map { $_->to_string } @$args);
    }
}

class UNOP :isa(OP) {
    field $first :param :reader;

    method to_string {
        sprintf '[UNOP(%s) -> %s]' => $self->name, $first->to_string;
    }
}

class BINOP :isa(UNOP) {
    field $other :param :reader;

    method to_string {
        sprintf '[BINNOP(%s) -> %s %s]' => $self->name, $self->first->to_string, $other->to_string;
    }
}

## -----------------------------------------------------------------------------

class BYTECODE {
    field $seqn :param :reader;
    field $op   :param :reader;
    field $data :param :reader = undef;

    method to_string {
        sprintf '%03d:%6s[ %4s ]' => $seqn, $op, $data // '~'
    }
}

class VM {
    field %env;
    field @queue;

    method load ($unit, $e) {
        @queue = $unit->compile->queue;
        %env = ( STACK => [], %$e );
    }

    method run {
        $self->step while @queue;
        return $env{STACK};
    }

    method step {
        my $inst = shift @queue;
        #use Data::Dumper ();
        #say '=' x 80;
        #say "STEP @ ", $inst->to_string;
        #say "%ENV > ", Data::Dumper::Dumper(\%env);
        given ($inst->op) {
            when ('CONST') {
                push $env{STACK}->@* => $inst->data;
            }
            when ('APPLY') {
                die "ERROR in APPLY(".$inst->data.") - Operation not found"
                    unless exists $env{ $inst->data };
                $env{ $inst->data }->( \%env )
            }
        }
        #say "%ENV < ", Data::Dumper::Dumper(\%env);
    }
}

## -----------------------------------------------------------------------------

class Compiler {
    field $root  :param :reader;
    field $seqn  :reader = 0;
    field @queue :reader;

    method compile {
        $self->assemble($root, \@queue) if scalar @queue == 0;
        return $self;
    }

    method assemble ($op, $q) {
        given (blessed $op) {
            when ('TERM') {
                push @$q => BYTECODE->new( seqn => ++$seqn, op => 'CONST', data => $op->value );
            }
            when ('VOID') {
                push @$q => BYTECODE->new( seqn => ++$seqn, op => 'CONST', data => undef );
            }
            when ('UNOP') {
                $self->assemble($op->first, $q);
                push @$q => BYTECODE->new( seqn => ++$seqn, op => 'APPLY', data => $op->name );
            }
            when ('BINOP') {
                $self->assemble($op->first, $q);
                $self->assemble($op->other, $q);
                push @$q => BYTECODE->new( seqn => ++$seqn, op => 'APPLY', data => $op->name );
            }
        }
    }
}

## -----------------------------------------------------------------------------

class CLOSURE {
    field $param :param :reader;   # single param name (string)
    field $body  :param :reader;   # AST node
    field $env   :param :reader;   # captured environment

    method to_string {
        sprintf '[CLOSURE(%s)]' => $param;
    }
}

## -----------------------------------------------------------------------------

class CEK_VM {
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
        if (ref($expr) eq 'CLOSURE') {
            return $self->apply_kont($k, $expr, $env);
        }

        given (blessed $expr) {
            when ('TERM') {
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

            when ('VOID') {
                return $self->apply_kont($k, undef, $env);
            }

            when ('APPLY') {
                # Function application: eval func, then args, then apply
                my $new_k = ['APPLY_FUNC', $expr->args, $env, $k];
                return $self->eval($expr->func, $env, $new_k);
            }

            when ('BINOP') {
                # Special case: -> creates a closure (lambda)
                if ($expr->name eq '->') {
                    # Left side must be a BIND node
                    die "Lambda parameter must be BIND, got: " . (blessed($expr->first) // 'undef')
                        unless blessed($expr->first) eq 'BIND';

                    my $closure = CLOSURE->new(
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
        if (ref($func) eq 'CLOSURE') {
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

## -----------------------------------------------------------------------------

class DEBUGGER {
    sub render ($class, $op, $depth=0) {
        my $indent = $depth ? (' ' x ($depth * 2)) : '';
        given (blessed $op) {
            when ('TERM') {
                say "${indent}TERM:", $op->to_string;
            }
            when ('VOID') {
                say "${indent}VOID:", $op->to_string;
            }
            when ('BIND') {
                say "${indent}BIND:", $op->to_string;
            }
            when ('APPLY') {
                say "${indent}APPLY:";
                say "${indent}  func:";
                $class->render($op->func, $depth + 2);
                say "${indent}  args:";
                for my $arg ($op->args->@*) {
                    $class->render($arg, $depth + 2);
                }
            }
            when ('UNOP') {
                say "${indent}UNOP:", $op->name;
                $class->render($op->first, $depth + 1);
            }
            when ('BINOP') {
                say "${indent}BINOP:", $op->name;
                $class->render($op->first, $depth + 1);
                $class->render($op->other, $depth + 1);
            }
        }
    }
}

## -----------------------------------------------------------------------------

class Parser {
    field $tokens     :param :reader;
    field $precedence :param :reader;
    field $pos = 0;

    # Main entry point
    method parse {
        my $result = $self->parse_expr(0);
        die "Unexpected tokens remaining" unless $self->at_end();
        return $result;
    }

    # Core Pratt parsing: parse expression with minimum binding power
    method parse_expr ($min_bp) {
        # 1. Parse the left side (nud - null denotation)
        my $left = $self->nud();

        # 2. Keep consuming operators while they bind tighter than min_bp
        while (!$self->at_end() && $self->get_bp() > $min_bp) {
            my $op = $self->current_token();
            $left = $self->led($left, $op);
        }

        return $left;
    }

    # NUD: Null denotation - handle token at start of expression
    method nud {
        my $token = $self->consume();

        # Handle numbers
        if ($self->is_number($token)) {
            return TERM->new(name => 'const', value => $token);
        }

        # Handle VOID/HALT token
        if ($token eq 'VOID' || $token eq 'HALT') {
            return VOID->new(name => 'void');
        }

        # Handle identifiers (for property access, variables, etc)
        if ($self->is_identifier($token)) {
            return TERM->new(name => 'ident', value => $token);
        }

        # Could add prefix operators here (e.g., unary -)
        die "Unexpected token at position " . ($pos - 1) . ": $token";
    }

    # LED: Left denotation - handle infix operator with left side already parsed
    method led ($left, $op) {
        $self->consume();  # eat the operator

        my $bp = $precedence->{$op};
        die "Unknown operator: $op" unless defined $bp;

        # Special handling for lambda operator
        if ($op eq '->') {
            # Parse body (right-associative for currying)
            my $body = $self->parse_expr($bp - 1);

            # Build curried lambdas from parameters
            return $self->build_curried_lambda($left, $body);
        }

        # Right-associative operators: **, ->
        # For right-associative: pass $bp - 1 (same precedence continues)
        # For left-associative: pass $bp (same precedence stops)
        my $is_right_assoc = ($op eq '**' || $op eq '->');
        my $right = $self->parse_expr($is_right_assoc ? $bp - 1 : $bp);

        return BINOP->new(
            name  => $op,
            first => $left,
            other => $right
        );
    }

    # Build curried lambda from parameter(s) and body
    # x -> body          => BINOP('->', BIND(x), body)
    # x, y -> body       => BINOP('->', BIND(x), BINOP('->', BIND(y), body))
    # x, y, z -> body    => BINOP('->', BIND(x), BINOP('->', BIND(y), BINOP('->', BIND(z), body)))
    method build_curried_lambda ($left, $body) {
        # Single parameter: x -> body
        if (blessed($left) eq 'TERM' && $left->name eq 'ident') {
            return BINOP->new(
                name  => '->',
                first => BIND->new(name => 'bind', ident => $left->value),
                other => $body
            );
        }

        # Multiple parameters: x, y -> body
        # Auto-curry to: x -> (y -> body)
        if (blessed($left) eq 'BINOP' && $left->name eq ',') {
            # Flatten comma list to get all params
            my @params = $self->flatten_params($left);

            # Build nested BINOP('->', BIND, ...) from right to left
            my $result = $body;
            for my $param (reverse @params) {
                $result = BINOP->new(
                    name  => '->',
                    first => BIND->new(name => 'bind', ident => $param),
                    other => $result
                );
            }
            return $result;
        }

        die "Invalid lambda parameter: " . $left->to_string;
    }

    # Flatten comma-separated identifiers into array
    method flatten_params ($expr) {
        my @params;

        # Recursively flatten nested commas (comma is left-associative)
        while (blessed($expr) eq 'BINOP' && $expr->name eq ',') {
            # Get rightmost element
            if (blessed($expr->other) eq 'TERM' && $expr->other->name eq 'ident') {
                unshift @params, $expr->other->value;
            } else {
                die "Invalid parameter in comma list: " . $expr->other->to_string;
            }
            $expr = $expr->first;
        }

        # Handle leftmost element
        if (blessed($expr) eq 'TERM' && $expr->name eq 'ident') {
            unshift @params, $expr->value;
        } else {
            die "Invalid parameter in comma list: " . $expr->to_string;
        }

        return @params;
    }

    # Helper methods
    method current_token { $tokens->[$pos] }
    method consume { $tokens->[$pos++] }
    method at_end { $pos >= scalar @$tokens }
    method get_bp {
        return 0 if $self->at_end();
        my $token = $self->current_token();
        return $precedence->{$token} // 0;
    }
    method is_number ($token) { $token =~ /^-?\d+$/ }
    method is_identifier ($token) { $token =~ /^[a-zA-Z_][a-zA-Z0-9_]*$/ }
}

## -----------------------------------------------------------------------------

my $ten  = TERM->new(name => 'const', value => 10);
my $one  = TERM->new(name => 'const', value => 1);
my $two  = TERM->new(name => 'const', value => 2);
my $four = TERM->new(name => 'const', value => 4);

# (10 + ((4 - 1) * 2))
my $complex = BINOP->new(
    name  => '+',
    first => $ten,
    other => BINOP->new(
        name  => '*',
        first => BINOP->new(
            name  => '-',
            first => $four,
            other => $one,
        ),
        other => $two,
    )
);

say '=' x 80;
say '(10 + ((4 - 1) * 2))';
say '=' x 80;

say "AST -> String:";
say '-' x 80;
say $complex->to_string;

say '-' x 80;
say "AST -> OPTREE";
say '-' x 80;
DEBUGGER->render($complex);

say '-' x 80;
say "COMPILED OPERATIONS QUEUE:";
say '-' x 80;
my $unit = Compiler->new( root => $complex )->compile;
say $_->to_string foreach $unit->queue;

say '-' x 80;
say "VM RUN:";
say '-' x 80;
my $vm = VM->new;
$vm->load($unit, +{
    '+' => sub ( $e ) {
        my $rhs = pop $e->{STACK}->@*;
        my $lhs = pop $e->{STACK}->@*;
        push $e->{STACK}->@* => $lhs + $rhs;
    },
    '*' => sub ( $e ) {
        my $rhs = pop $e->{STACK}->@*;
        my $lhs = pop $e->{STACK}->@*;
        push $e->{STACK}->@* => $lhs * $rhs;
    },
    '-' => sub ( $e ) {
        my $rhs = pop $e->{STACK}->@*;
        my $lhs = pop $e->{STACK}->@*;
        push $e->{STACK}->@* => $lhs - $rhs;
    }
});
say "(10 + ((4 - 1) * 2)) == ??";
say "Perl said = " . (10 + ((4 - 1) * 2));
say "<VM> said = ", join ', ' => $vm->run->@*;

say '=' x 80;
say 'PARSER EXAMPLE: 10 + 4 - 1 * 2';
say '=' x 80;

# Define operator precedence (higher number = tighter binding)
my $precedence = {
    # Lambda - absolutely lowest precedence
    '->'  => 0.1,    # lambda: x -> body (right-associative)

    # Sequencing
    ';'   => 0.5,    # sequence: evaluate left, then right

    # List construction
    ','   => 1,      # CONS for lists

    # Pair construction
    ':'   => 5,      # pair/tuple: key:value

    # Logical OR
    '||'  => 10,     # logical or

    # Logical AND
    '&&'  => 20,     # logical and

    # Equality comparison
    '=='  => 30,     # equal
    '!='  => 30,     # not equal

    # Relational comparison
    '<'   => 40,     # less than
    '>'   => 40,     # greater than
    '<='  => 40,     # less than or equal
    '>='  => 40,     # greater than or equal

    # Addition/Subtraction
    '+'   => 50,     # addition
    '-'   => 50,     # subtraction

    # Multiplication/Division/Modulo
    '*'   => 60,     # multiplication
    '/'   => 60,     # division
    '%'   => 60,     # modulo

    # Exponentiation (right-associative)
    '**'  => 70,     # power

    # Member access - highest precedence
    '.'   => 80,     # property/method access
};

# Token array to parse
my $tokens = [10, '+', 4, '-', 1, '*', 2];

# Parse it!
my $parser = Parser->new(
    tokens     => $tokens,
    precedence => $precedence
);
my $parsed_ast = $parser->parse();

say "AST -> String:";
say '-' x 80;
say $parsed_ast->to_string;

say '-' x 80;
say "AST -> OPTREE";
say '-' x 80;
DEBUGGER->render($parsed_ast);

say '-' x 80;
say "COMPILED OPERATIONS QUEUE:";
say '-' x 80;
my $unit2 = Compiler->new( root => $parsed_ast )->compile;
say $_->to_string foreach $unit2->queue;

say '-' x 80;
say "VM RUN:";
say '-' x 80;
my $vm2 = VM->new;
$vm2->load($unit2, +{
    '+' => sub ( $e ) {
        my $rhs = pop $e->{STACK}->@*;
        my $lhs = pop $e->{STACK}->@*;
        push $e->{STACK}->@* => $lhs + $rhs;
    },
    '*' => sub ( $e ) {
        my $rhs = pop $e->{STACK}->@*;
        my $lhs = pop $e->{STACK}->@*;
        push $e->{STACK}->@* => $lhs * $rhs;
    },
    '-' => sub ( $e ) {
        my $rhs = pop $e->{STACK}->@*;
        my $lhs = pop $e->{STACK}->@*;
        push $e->{STACK}->@* => $lhs - $rhs;
    }
});
say "10 + 4 - 1 * 2 == ??";
say "Perl said = " . (10 + 4 - 1 * 2);
say "<VM> said = ", join ', ' => $vm2->run->@*;

say '=' x 80;
say 'COMPREHENSIVE OPERATOR TESTS';
say '=' x 80;

# Test 1: Semicolon sequencing with HALT
say "\nTest 1: Semicolon sequencing (1 ; 2 ; 3 ; HALT)";
say '-' x 80;
my $test1 = Parser->new(
    tokens => [1, ';', 2, ';', 3, ';', 'HALT'],
    precedence => $precedence
)->parse();
say $test1->to_string;
DEBUGGER->render($test1);

# Test 2: Comma for lists
say "\nTest 2: Comma lists (1 , 2 , 3)";
say '-' x 80;
my $test2 = Parser->new(
    tokens => [1, ',', 2, ',', 3],
    precedence => $precedence
)->parse();
say $test2->to_string;
DEBUGGER->render($test2);

# Test 3: Colon for pairs
say "\nTest 3: Pair construction with colon (x : 10)";
say '-' x 80;
my $test3 = Parser->new(
    tokens => ['x', ':', 10],
    precedence => $precedence
)->parse();
say $test3->to_string;
DEBUGGER->render($test3);

# Test 4: Mixed colon and comma (a:1 , b:2)
say "\nTest 4: Pairs in list (a : 1 , b : 2)";
say '-' x 80;
my $test4 = Parser->new(
    tokens => ['a', ':', 1, ',', 'b', ':', 2],
    precedence => $precedence
)->parse();
say $test4->to_string;
DEBUGGER->render($test4);

# Test 5: Exponentiation right-associativity (2 ** 3 ** 2)
say "\nTest 5: Right-associative exponentiation (2 ** 3 ** 2)";
say '-' x 80;
my $test5 = Parser->new(
    tokens => [2, '**', 3, '**', 2],
    precedence => $precedence
)->parse();
say $test5->to_string;
say "Should parse as: 2 ** (3 ** 2) = 2 ** 9 = 512";
DEBUGGER->render($test5);

# Test 6: Dot operator for member access (obj.prop.method)
say "\nTest 6: Member access (obj . prop . method)";
say '-' x 80;
my $test6 = Parser->new(
    tokens => ['obj', '.', 'prop', '.', 'method'],
    precedence => $precedence
)->parse();
say $test6->to_string;
DEBUGGER->render($test6);

# Test 7: Logical operators (x == 1 && y > 2 || z < 3)
say "\nTest 7: Logical operators (x == 1 && y > 2 || z < 3)";
say '-' x 80;
my $test7 = Parser->new(
    tokens => ['x', '==', 1, '&&', 'y', '>', 2, '||', 'z', '<', 3],
    precedence => $precedence
)->parse();
say $test7->to_string;
DEBUGGER->render($test7);

# Test 8: Complex expression mixing everything
say "\nTest 8: Complex expression (obj.x + 1 : obj.y * 2 , a ; b)";
say '-' x 80;
my $test8 = Parser->new(
    tokens => ['obj', '.', 'x', '+', 1, ':', 'obj', '.', 'y', '*', 2, ',', 'a', ';', 'b'],
    precedence => $precedence
)->parse();
say $test8->to_string;
DEBUGGER->render($test8);

say '=' x 80;
say 'CEK MACHINE EXAMPLES';
say '=' x 80;

# Setup CEK VM with primitives
my $cek = CEK_VM->new;
$cek->load_primitives({
    '+' => sub ($a, $b) { $a + $b },
    '-' => sub ($a, $b) { $a - $b },
    '*' => sub ($a, $b) { $a * $b },
    '/' => sub ($a, $b) { $a / $b },
    '==' => sub ($a, $b) { $a == $b ? 1 : 0 },
    '>' => sub ($a, $b) { $a > $b ? 1 : 0 },
    '<' => sub ($a, $b) { $a < $b ? 1 : 0 },
});

# CEK Test 1: Simple arithmetic (same as original test)
say "\nCEK Test 1: Arithmetic (10 + 4 - 1 * 2)";
say '-' x 80;
my $cek_test1 = Parser->new(
    tokens => [10, '+', 4, '-', 1, '*', 2],
    precedence => $precedence
)->parse();
say "AST:";
DEBUGGER->render($cek_test1);
my $result1 = $cek->run($cek_test1);
say "CEK Result: $result1";
say "Expected: 12";

# CEK Test 2: Lambda and closure
say "\nCEK Test 2: Lambda and Closure";
say '-' x 80;
# Parse: (x -> x + 10)
my $lambda2 = Parser->new(
    tokens => ['x', '->', 'x', '+', 10],
    precedence => $precedence
)->parse();
# Apply it to 5
my $cek_test2 = APPLY->new(
    name => 'apply',
    func => $lambda2,
    args => [TERM->new(name => 'const', value => 5)]
);
say "AST: (x -> x + 10)(5)";
DEBUGGER->render($cek_test2);
my $result2 = $cek->run($cek_test2);
say "CEK Result: $result2";
say "Expected: 15";

# CEK Test 3: Closure capturing environment
say "\nCEK Test 3: Closure Capturing Environment";
say '-' x 80;
# Parse: x -> x + y
my $lambda3 = Parser->new(
    tokens => ['x', '->', 'x', '+', 'y'],
    precedence => $precedence
)->parse();
# Apply to 5 with y=100 in environment
my $cek_test3 = APPLY->new(
    name => 'apply',
    func => $lambda3,
    args => [TERM->new(name => 'const', value => 5)]
);
say "AST: (x -> x + y)(5) with y=100 in environment";
DEBUGGER->render($cek_test3);
my $result3 = $cek->run($cek_test3, { y => 100 });
say "CEK Result: $result3";
say "Expected: 105";

# CEK Test 4: Higher-order function
say "\nCEK Test 4: Higher-Order Function";
say '-' x 80;
# Parse outer: f -> f(10)  [Note: can't parse f(10) yet, so build manually]
# Parse inner: x -> x * 2
my $inner_lambda = Parser->new(
    tokens => ['x', '->', 'x', '*', 2],
    precedence => $precedence
)->parse();

# Outer lambda: f -> f(10) - built manually since we don't have call syntax yet
my $outer_lambda = BINOP->new(
    name => '->',
    first => BIND->new(name => 'bind', ident => 'f'),
    other => APPLY->new(
        name => 'apply',
        func => TERM->new(name => 'ident', value => 'f'),
        args => [TERM->new(name => 'const', value => 10)]
    )
);

my $cek_test4 = APPLY->new(
    name => 'apply',
    func => $outer_lambda,
    args => [$inner_lambda]
);
say "AST: (f -> f(10))(x -> x * 2)";
DEBUGGER->render($cek_test4);
my $result4 = $cek->run($cek_test4);
say "CEK Result: $result4";
say "Expected: 20";

# CEK Test 5: Sequencing operator
say "\nCEK Test 5: Sequencing (1 ; 2 ; 3)";
say '-' x 80;
my $cek_test5 = Parser->new(
    tokens => [1, ';', 2, ';', 3],
    precedence => $precedence
)->parse();
say "AST:";
DEBUGGER->render($cek_test5);
my $result5 = $cek->run($cek_test5);
say "CEK Result: $result5";
say "Expected: 3 (last value)";

# CEK Test 6: Pair construction
say "\nCEK Test 6: Pair Construction (a : 10)";
say '-' x 80;
my $cek_test6 = BINOP->new(
    name => ':',
    first => TERM->new(name => 'const', value => 'a'),
    other => TERM->new(name => 'const', value => 10)
);
say "AST:";
DEBUGGER->render($cek_test6);
my $result6 = $cek->run($cek_test6);
use Data::Dumper;
say "CEK Result: ", Dumper($result6);
say "Expected: hash with left='a', right=10";

# CEK Test 7: Lambda arrow syntax tests
say "\nCEK Test 7: Lambda Arrow Syntax";
say '-' x 80;

# 7a: Simple lambda
say "7a: Simple lambda (x -> x + 1)";
my $test7a = Parser->new(
    tokens => ['x', '->', 'x', '+', 1],
    precedence => $precedence
)->parse();
DEBUGGER->render($test7a);

# 7b: Multi-parameter lambda auto-curries
say "\n7b: Multi-parameter lambda (x, y -> x + y) - AUTO-CURRIED";
my $test7b = Parser->new(
    tokens => ['x', ',', 'y', '->', 'x', '+', 'y'],
    precedence => $precedence
)->parse();
say "Parses as nested lambdas:";
DEBUGGER->render($test7b);
say "This is equivalent to: x -> y -> x + y";

# Apply curried version: first to 3, then to 4
my $apply7b_1 = APPLY->new(
    name => 'apply',
    func => $test7b,
    args => [TERM->new(name => 'const', value => 3)]
);
my $partial7b = $cek->run($apply7b_1);
say "After applying to 3, we get a closure";

my $apply7b_2 = APPLY->new(
    name => 'apply',
    func => $partial7b,
    args => [TERM->new(name => 'const', value => 4)]
);
my $result7b = $cek->run($apply7b_2);
say "Then applying to 4 gives: $result7b";
say "Expected: 7";

# 7c: Curried lambda (right-associative)
say "\n7c: Curried lambda (x -> y -> x + y)";
my $test7c = Parser->new(
    tokens => ['x', '->', 'y', '->', 'x', '+', 'y'],
    precedence => $precedence
)->parse();
DEBUGGER->render($test7c);
say "This should parse as: x -> (y -> x + y) [curried]";

# Apply curried function: first apply to 10, get back a function
my $apply7c_1 = APPLY->new(
    name => 'apply',
    func => $test7c,
    args => [TERM->new(name => 'const', value => 10)]
);
my $partial_fn = $cek->run($apply7c_1);
say "After applying to 10, we get a closure";

# Then apply the result to 5
my $apply7c_2 = APPLY->new(
    name => 'apply',
    func => $partial_fn,
    args => [TERM->new(name => 'const', value => 5)]
);
my $result7c = $cek->run($apply7c_2);
say "Then applying to 5 gives: $result7c";
say "Expected: 15";

# 7d: Equivalence test - comma syntax vs explicit currying
say "\n7d: Equivalence: (x, y -> x + y) === (x -> y -> x + y)";
my $comma_syntax = Parser->new(
    tokens => ['x', ',', 'y', '->', 'x', '+', 'y'],
    precedence => $precedence
)->parse();

my $explicit_curry = Parser->new(
    tokens => ['x', '->', 'y', '->', 'x', '+', 'y'],
    precedence => $precedence
)->parse();

say "Comma syntax AST:";
DEBUGGER->render($comma_syntax);
say "\nExplicit curry AST:";
DEBUGGER->render($explicit_curry);
say "\nBoth produce identical nested lambda structure!";

# 7e: Three parameter currying
say "\n7e: Three parameters (x, y, z -> x + y + z)";
my $test7e = Parser->new(
    tokens => ['x', ',', 'y', ',', 'z', '->', 'x', '+', 'y', '+', 'z'],
    precedence => $precedence
)->parse();
say "Parses as triply-nested lambdas:";
DEBUGGER->render($test7e);

# Apply it step by step
my $step1 = APPLY->new(name => 'apply', func => $test7e,
    args => [TERM->new(name => 'const', value => 10)]);
my $after1 = $cek->run($step1);

my $step2 = APPLY->new(name => 'apply', func => $after1,
    args => [TERM->new(name => 'const', value => 20)]);
my $after2 = $cek->run($step2);

my $step3 = APPLY->new(name => 'apply', func => $after2,
    args => [TERM->new(name => 'const', value => 30)]);
my $result7e = $cek->run($step3);

say "Applying to 10, then 20, then 30: $result7e";
say "Expected: 60";

__END__

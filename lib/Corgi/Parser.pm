package Corgi::Parser;
use v5.40;
use experimental qw[ class ];
use Scalar::Util 'blessed';

class Corgi::Parser {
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
            return Corgi::AST::Term->new(name => 'const', value => $token);
        }

        # Handle VOID/HALT token
        if ($token eq 'VOID' || $token eq 'HALT') {
            return Corgi::AST::Void->new(name => 'void');
        }

        # Handle identifiers (for property access, variables, etc)
        if ($self->is_identifier($token)) {
            return Corgi::AST::Term->new(name => 'ident', value => $token);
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

        return Corgi::AST::BinOp->new(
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
        if (blessed($left) eq 'Corgi::AST::Term' && $left->name eq 'ident') {
            return Corgi::AST::BinOp->new(
                name  => '->',
                first => Corgi::AST::Bind->new(name => 'bind', ident => $left->value),
                other => $body
            );
        }

        # Multiple parameters: x, y -> body
        # Auto-curry to: x -> (y -> body)
        if (blessed($left) eq 'Corgi::AST::BinOp' && $left->name eq ',') {
            # Flatten comma list to get all params
            my @params = $self->flatten_params($left);

            # Build nested BINOP('->', BIND, ...) from right to left
            my $result = $body;
            for my $param (reverse @params) {
                $result = Corgi::AST::BinOp->new(
                    name  => '->',
                    first => Corgi::AST::Bind->new(name => 'bind', ident => $param),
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
        while (blessed($expr) eq 'Corgi::AST::BinOp' && $expr->name eq ',') {
            # Get rightmost element
            if (blessed($expr->other) eq 'Corgi::AST::Term' && $expr->other->name eq 'ident') {
                unshift @params, $expr->other->value;
            } else {
                die "Invalid parameter in comma list: " . $expr->other->to_string;
            }
            $expr = $expr->first;
        }

        # Handle leftmost element
        if (blessed($expr) eq 'Corgi::AST::Term' && $expr->name eq 'ident') {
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

1;

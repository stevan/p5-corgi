package Corgi::Machine::Primitives;
use v5.40;
use Exporter 'import';

our @EXPORT_OK = qw( $PRIMITIVES );

# Built-in primitive operations
our $PRIMITIVES = {
    # Arithmetic operators
    '+' => sub ($a, $b) { $a + $b },
    '-' => sub ($a, $b) { $a - $b },
    '*' => sub ($a, $b) { $a * $b },
    '/' => sub ($a, $b) {
        die "Division by zero" if $b == 0;
        $a / $b
    },
    '%' => sub ($a, $b) {
        die "Modulo by zero" if $b == 0;
        $a % $b
    },
    '**' => sub ($a, $b) { $a ** $b },

    # Comparison operators
    '==' => sub ($a, $b) { $a == $b ? 1 : 0 },
    '!=' => sub ($a, $b) { $a != $b ? 1 : 0 },
    '<'  => sub ($a, $b) { $a < $b ? 1 : 0 },
    '>'  => sub ($a, $b) { $a > $b ? 1 : 0 },
    '<=' => sub ($a, $b) { $a <= $b ? 1 : 0 },
    '>=' => sub ($a, $b) { $a >= $b ? 1 : 0 },

    # Logical operators
    '&&' => sub ($a, $b) {
        # Short-circuit: if a is false, return a, else return b
        # Note: In CEK machine, both sides are already evaluated
        $a ? $b : $a
    },
    '||' => sub ($a, $b) {
        # Short-circuit: if a is true, return a, else return b
        # Note: In CEK machine, both sides are already evaluated
        $a ? $a : $b
    },

    # Note: The following operators are handled specially in Machine.pm:
    # '->' : Creates closures (handled in eval BINOP case)
    # ';'  : Sequencing (discard left, return right)
    # ','  : List construction (returns arrayref)
    # ':'  : Pair construction (returns hashref)
    # '.'  : Member access (requires object/hash handling)
};

1;

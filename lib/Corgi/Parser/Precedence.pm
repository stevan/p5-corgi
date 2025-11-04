package Corgi::Parser::Precedence;
use v5.40;
use Exporter 'import';

our @EXPORT_OK = qw( $PRECEDENCE );

# Operator precedence table (higher number = tighter binding)
our $PRECEDENCE = {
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

1;

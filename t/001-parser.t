#!/usr/bin/env perl
use v5.40;
use experimental qw[ class ];

use lib 'lib';
use Corgi::AST;
use Corgi::Parser;
use Corgi::Util;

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

say '=' x 80;
say 'PARSER TESTS';
say '=' x 80;

# Test 1: Simple arithmetic
say "\nTest 1: Arithmetic (10 + 4 - 1 * 2)";
say '-' x 80;
my $test1 = Corgi::Parser->new(
    tokens => [10, '+', 4, '-', 1, '*', 2],
    precedence => $precedence
)->parse();
Corgi::Util::Debugger->render($test1);
say "Expected: (10+4) - (1*2) = 12";

# Test 2: Lambda syntax
say "\nTest 2: Lambda (x -> x + 1)";
say '-' x 80;
my $test2 = Corgi::Parser->new(
    tokens => ['x', '->', 'x', '+', 1],
    precedence => $precedence
)->parse();
Corgi::Util::Debugger->render($test2);

# Test 3: Multi-parameter lambda (auto-curried)
say "\nTest 3: Multi-param lambda (x, y -> x + y)";
say '-' x 80;
my $test3 = Corgi::Parser->new(
    tokens => ['x', ',', 'y', '->', 'x', '+', 'y'],
    precedence => $precedence
)->parse();
Corgi::Util::Debugger->render($test3);
say "Auto-curried to: x -> (y -> x + y)";

# Test 4: Sequencing
say "\nTest 4: Sequencing (1 ; 2 ; 3)";
say '-' x 80;
my $test4 = Corgi::Parser->new(
    tokens => [1, ';', 2, ';', 3],
    precedence => $precedence
)->parse();
Corgi::Util::Debugger->render($test4);

# Test 5: Pair construction
say "\nTest 5: Pairs (a : 1 , b : 2)";
say '-' x 80;
my $test5 = Corgi::Parser->new(
    tokens => ['a', ':', 1, ',', 'b', ':', 2],
    precedence => $precedence
)->parse();
Corgi::Util::Debugger->render($test5);

say "\n" . '=' x 80;
say "All parser tests completed!";
say '=' x 80;

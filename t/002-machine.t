#!/usr/bin/env perl
use v5.40;
use experimental qw[ class ];

use lib 'lib';
use Corgi::AST;
use Corgi::Parser;
use Corgi::Parser::Precedence qw( $PRECEDENCE );
use Corgi::Machine;
use Corgi::Machine::Primitives qw( $PRIMITIVES );
use Corgi::Closure;
use Corgi::Util;

# Setup Machine with primitives
my $machine = Corgi::Machine->new;
$machine->load_primitives($PRIMITIVES);

say '=' x 80;
say 'MACHINE (CEK) TESTS';
say '=' x 80;

# Test 1: Arithmetic
say "\nTest 1: Arithmetic (10 + 4 - 1 * 2)";
say '-' x 80;
my $expr1 = Corgi::Parser->new(
    tokens => [10, '+', 4, '-', 1, '*', 2],
    precedence => $PRECEDENCE
)->parse();
my $result1 = $machine->run($expr1);
say "Result: $result1";
say "Expected: 12";
die "FAIL" unless $result1 == 12;

# Test 2: Lambda
say "\nTest 2: Lambda (x -> x + 10)(5)";
say '-' x 80;
my $lambda2 = Corgi::Parser->new(
    tokens => ['x', '->', 'x', '+', 10],
    precedence => $PRECEDENCE
)->parse();
my $apply2 = Corgi::AST::Apply->new(
    name => 'apply',
    func => $lambda2,
    args => [Corgi::AST::Term->new(name => 'const', value => 5)]
);
my $result2 = $machine->run($apply2);
say "Result: $result2";
say "Expected: 15";
die "FAIL" unless $result2 == 15;

# Test 3: Closure capturing environment
say "\nTest 3: Closure (x -> x + y)(5) with y=100";
say '-' x 80;
my $lambda3 = Corgi::Parser->new(
    tokens => ['x', '->', 'x', '+', 'y'],
    precedence => $PRECEDENCE
)->parse();
my $apply3 = Corgi::AST::Apply->new(
    name => 'apply',
    func => $lambda3,
    args => [Corgi::AST::Term->new(name => 'const', value => 5)]
);
my $result3 = $machine->run($apply3, { y => 100 });
say "Result: $result3";
say "Expected: 105";
die "FAIL" unless $result3 == 105;

# Test 4: Currying
say "\nTest 4: Curried (x, y -> x + y)(3)(4)";
say '-' x 80;
my $curried = Corgi::Parser->new(
    tokens => ['x', ',', 'y', '->', 'x', '+', 'y'],
    precedence => $PRECEDENCE
)->parse();

my $step1 = Corgi::AST::Apply->new(
    name => 'apply',
    func => $curried,
    args => [Corgi::AST::Term->new(name => 'const', value => 3)]
);
my $partial = $machine->run($step1);

my $step2 = Corgi::AST::Apply->new(
    name => 'apply',
    func => $partial,
    args => [Corgi::AST::Term->new(name => 'const', value => 4)]
);
my $result4 = $machine->run($step2);
say "Result: $result4";
say "Expected: 7";
die "FAIL" unless $result4 == 7;

# Test 5: Sequencing
say "\nTest 5: Sequencing (1 ; 2 ; 3)";
say '-' x 80;
my $seq = Corgi::Parser->new(
    tokens => [1, ';', 2, ';', 3],
    precedence => $PRECEDENCE
)->parse();
my $result5 = $machine->run($seq);
say "Result: $result5";
say "Expected: 3";
die "FAIL" unless $result5 == 3;

say "\n" . '=' x 80;
say "✓ All machine tests PASSED!";
say '=' x 80;

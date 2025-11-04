#!/usr/bin/perl

use strict;
use warnings;

$\="\n";

use Set::Object;

{
    package Role;
    use Moose;

    has '_methods' => (
        is  => 'rw',
        isa => 'Set::Object'
    );

    has '_conflicts' => (
        is  => 'rw',
        isa => 'Set::Object'
    );

    sub BUILD {
        my ($self, $params) = @_;

        my $methods = $params->{methods};
        unless (blessed $methods) {
            $methods = Set::Object->new(@{$methods})
        }

        $self->_methods($methods);

        my $conflicts = $params->{conflicts};
        unless (blessed $conflicts) {
            $conflicts = Set::Object->new(@{$conflicts})
        }

        $self->_conflicts($conflicts);
    }
}

sub compose {
    my ($r1, $r2, @rest) = @_;

    # if it is just me, then return
    return $r1 unless defined $r2;

    my $r1_methods = $r1->_methods;
    my $r2_methods = $r2->_methods;

    # create a new role from the list of
    # methods and conflicts I found in the
    # first two roles
    my $r = Role->new(
        methods   => $r1_methods->symmetric_difference($r2_methods),
        conflicts => $r1_methods->intersection($r2_methods)
                                ->unique($r1->_conflicts)
                                ->unique($r2->_conflicts),
    );

    # recurse on compose ...
    compose($r, @rest);
}

sub a { 'a' };
sub b { 'b' };
sub c { 'c' };
sub d { 'd' };
sub e { 'e' };
sub f { 'f' };
sub g { 'g' };
sub h { 'h' };

my $r1 = Role->new(methods => [ \&a, \&b, \&c ]);
my $r2 = Role->new(methods => [ \&d, \&e, \&f ]);
my $r3 = Role->new(methods => [ \&a, \&e, \&c ]);
my $r4 = Role->new(methods => [ \&f, \&g, \&h ]);

my $r = compose($r1, $r2, $r3, $r4);

$\="\n";

print join ", " => map { Class::MOP::Method->wrap($_)->fully_qualified_name } $r->_methods->elements;
# output: main::d, main::h, main::b, main::g

print join ", " => map { Class::MOP::Method->wrap($_)->fully_qualified_name } $r->_conflicts->elements;
# output: main::f, main::e, main::c, main::a

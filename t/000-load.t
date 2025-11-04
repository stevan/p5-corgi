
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

class DEBUGGER {
    sub render ($class, $op, $depth=0) {
        my $indent = $depth ? (' ' x ($depth * 2)) : '';
        given (blessed $op) {
            when ('TERM') {
                say "${indent}TERM:", $op->to_string;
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





















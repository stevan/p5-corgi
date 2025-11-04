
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

        # Could add prefix operators here (e.g., unary -)
        die "Unexpected token at position " . ($pos - 1) . ": $token";
    }

    # LED: Left denotation - handle infix operator with left side already parsed
    method led ($left, $op) {
        $self->consume();  # eat the operator

        my $bp = $precedence->{$op};
        die "Unknown operator: $op" unless defined $bp;

        # For left-associative: pass $bp (same precedence stops)
        # For right-associative: pass $bp - 1 (same precedence continues)
        my $right = $self->parse_expr($bp);  # left-associative

        return BINOP->new(
            name  => $op,
            first => $left,
            other => $right
        );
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
    '+' => 10,
    '-' => 10,
    '*' => 20,
    '/' => 20,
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

__END__

> perl -I lib t/000-load.t

prints the following output:
```
================================================================================
(10 + ((4 - 1) * 2))
================================================================================
AST -> String:
--------------------------------------------------------------------------------
[BINNOP(+) -> [VAL(const):10] [BINNOP(*) -> [BINNOP(-) -> [VAL(const):4] [VAL(const):1]] [VAL(const):2]]]
--------------------------------------------------------------------------------
AST -> OPTREE
--------------------------------------------------------------------------------
BINOP:+
  TERM:[VAL(const):10]
  BINOP:*
    BINOP:-
      TERM:[VAL(const):4]
      TERM:[VAL(const):1]
    TERM:[VAL(const):2]
--------------------------------------------------------------------------------
COMPILED OPERATIONS QUEUE:
--------------------------------------------------------------------------------
001: CONST[   10 ]
002: CONST[    4 ]
003: CONST[    1 ]
004: APPLY[    - ]
005: CONST[    2 ]
006: APPLY[    * ]
007: APPLY[    + ]
--------------------------------------------------------------------------------
VM RUN:
--------------------------------------------------------------------------------
(10 + ((4 - 1) * 2)) == ??
Perl said = 16
<VM> said = 16
```



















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

class Optree {
    field $root  :param :reader;
    field @queue :reader;

    method compile ($op=$root) {
        given (blessed $op) {
            when ('TERM') {
                push @queue => $op;
            }
            when ('UNOP') {
                $self->compile($op->first);
                push @queue => $op;
            }
            when ('BINOP') {
                $self->compile($op->first);
                $self->compile($op->other);
                push @queue => $op;
            }
        }
    }

    method draw_tree ($op=$root, $depth=0) {
        my $indent = $depth ? (' ' x ($depth * 2)) : '';
        given (blessed $op) {
            when ('TERM') {
                say "${indent}TERM:", $op->to_string;
            }
            when ('UNOP') {
                say "${indent}UNOP:", $op->name;
                $self->draw_tree($op->first, $depth + 1);
            }
            when ('BINOP') {
                say "${indent}BINOP:", $op->name;
                $self->draw_tree($op->first, $depth + 1);
                $self->draw_tree($op->other, $depth + 1);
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
# + 10 * - 4 1 2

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

say '-' x 80;
say "AST -> String:";
say '-' x 80;
say $complex->to_string;

say '-' x 80;
say "OPTREE -> String";
say '-' x 80;
my $optree = Optree->new( root => $complex );
$optree->draw_tree;

say '-' x 80;
say "COMPILED OPERATIONS QUEUE:";
say '-' x 80;
$optree->compile;
say $_->to_string foreach $optree->queue;

























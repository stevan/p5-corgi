package Corgi::AST;
use v5.40;
use experimental qw[ class ];

## AST Node Classes

class Corgi::AST::Node {
    field $name :param :reader;
}

class Corgi::AST::Term :isa(Corgi::AST::Node) {
    field $value :param :reader;

    method to_string {
        sprintf '[VAL(%s):%s]' => $self->name, $value
    }
}

class Corgi::AST::Void :isa(Corgi::AST::Node) {
    method to_string {
        '[VOID]'
    }
}

class Corgi::AST::Bind :isa(Corgi::AST::Node) {
    field $ident :param :reader;

    method to_string {
        sprintf '[BIND:%s]' => $ident;
    }
}

class Corgi::AST::Apply :isa(Corgi::AST::Node) {
    field $func :param :reader;  # AST node (function expression)
    field $args :param :reader;  # arrayref of AST nodes

    method to_string {
        sprintf '[APPLY %s (%s)]' => $func->to_string, join(', ', map { $_->to_string } @$args);
    }
}

class Corgi::AST::UnOp :isa(Corgi::AST::Node) {
    field $first :param :reader;

    method to_string {
        sprintf '[UNOP(%s) -> %s]' => $self->name, $first->to_string;
    }
}

class Corgi::AST::BinOp :isa(Corgi::AST::UnOp) {
    field $other :param :reader;

    method to_string {
        sprintf '[BINOP(%s) -> %s %s]' => $self->name, $self->first->to_string, $other->to_string;
    }
}

1;

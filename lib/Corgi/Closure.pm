package Corgi::Closure;
use v5.40;
use experimental qw[ class ];

class Corgi::Closure {
    field $param :param :reader;   # single param name (string)
    field $body  :param :reader;   # AST node
    field $env   :param :reader;   # captured environment

    method to_string {
        sprintf '[CLOSURE(%s)]' => $param;
    }
}

1;

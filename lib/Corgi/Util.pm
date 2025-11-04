package Corgi::Util::Debugger;
use v5.40;
use experimental qw[ switch ];
use Scalar::Util 'blessed';

sub render ($class, $op, $depth=0) {
    my $indent = $depth ? (' ' x ($depth * 2)) : '';
    given (blessed $op) {
        when ('Corgi::AST::Term') {
            say "${indent}TERM:", $op->to_string;
        }
        when ('Corgi::AST::Void') {
            say "${indent}VOID:", $op->to_string;
        }
        when ('Corgi::AST::Bind') {
            say "${indent}BIND:", $op->to_string;
        }
        when ('Corgi::AST::Apply') {
            say "${indent}APPLY:";
            say "${indent}  func:";
            $class->render($op->func, $depth + 2);
            say "${indent}  args:";
            for my $arg ($op->args->@*) {
                $class->render($arg, $depth + 2);
            }
        }
        when ('Corgi::AST::UnOp') {
            say "${indent}UNOP:", $op->name;
            $class->render($op->first, $depth + 1);
        }
        when ('Corgi::AST::BinOp') {
            say "${indent}BINOP:", $op->name;
            $class->render($op->first, $depth + 1);
            $class->render($op->other, $depth + 1);
        }
    }
}

1;

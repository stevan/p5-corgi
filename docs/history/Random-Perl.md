```perl

# because this is a constant, it will
# get replaced at compile time

enum Op :const {
    ADD => '+',
    SUB => '-',
    MUL => '*',
    DIV => '/',
};

# this will be part of the
# runtime types

type Expr {
    Num   => Int,
    Var   => Str,
    Let   => [ Str, Expr, Expr ],
    BinOp => [ Op,  Expr, Expr ],
};

# you gotta say it is a multi

# type arguments can be unpacked with Type[]

sub eval :multi ( $env, Num[ $i ] ) { $i }

sub eval :multi ( $env, Var[ $x ] ) { $env{ $x } }

sub eval :multi ( $env, Let[ $x, $exp, $body ] ) {
    $env{ $x } = eval( $env, $exp );
    eval( $env, $body );
}

sub eval :multi ( $env, BinOp[ $op, $exp1, $exp2 ] ) {
    my $v1 = eval( $env, $expr1 );
    my $v2 = eval( $env, $expr2 );
    match $op {
        ADD => { v1 + v2 },
        SUB => { v1 - v2 },
        MUL => { v1 * v2 },
        DIV => { v1 / v2 },
        _   => { die 'Unknown operator: ' . $op }
    }
}

print eval(
    {},
    Let[ 'x', Num[ 1 ],
        Binop[ ADD, Var['x'], Var['x'] )
    )
);

```

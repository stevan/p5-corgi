

```
/add/ := fun [$x] -> fun [$y] -> ($x + $y)

let $x := add(10)(10)

name       = [a-z]+
operator   = [+-*/%]
identifier = ':' + name
variable   = '$' + name
type       = '*' + name

infix[","] = cons(apply(r), apply(l))
infix[";"] = run(r).andThen(l)

arguments  = {apply_expression}+

apply_expression = '(' + identifier + ' ' + arguments + ')'
apply_statement = '[' + identifier + ' ' + arguments + '];'

program = {apply_statement}+

[:type *Exp];
[:type *Stmt];

[:type *Eval];
[:type *EvalAndThen];


[:op "," ([*Exp $l], [*Exp $r])
    [((:eval $l), (:eval $r))]
];

[:op ";" ([*Stmt $s], [*Stmt $next])
    [:eval $s :andThen $next]
];

[:def :say [*Array @args]
    [:native "*main::say" @args]];

[:def :printf ([*Str $template], [*Array @args])
    [:native "*main::printf" ($template, @args)]];

[:def :greet ()
    [:say @"Hello"];
    [:say @"World"];
];

[:def :greeting [*Str $name]
    [*Str (:printf (@"Hello %s", ($name))) ]
];




[:say (:+ ((:int 1), (:int 1)))];
[:= (:int $x), (:int 10)];


[:= (:array[int] $array), (:array[int] (:int 1), (:int 2), (:int 3))];

[:for [:int $i], [:< $i (:length $array)], [:++ $i],
    [:say (:[] $array, $i)]
];


[:while [:true],
    [:say (:concat (:str "Hello"), (:str " "), (:str "World"))];

```

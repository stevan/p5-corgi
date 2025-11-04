
# Types

A `type` is something that is internally checked, they are core language elements.

A `data` type are core structures used in the language.

- some are algebraic types
    - like `Bool` which has two values, `True` and `False`
    - like `Scalar` which is similar to a `Maybe` monad
- some introduce syntax
    - `Pair` introduces the infix `=>` operator as a constructor
        - ex. `Foo => 10` is the same as `Pair(Foo, 10)`
    - `Array` and `Hash` are both modeled as Cons style lists
        - they introduce the circumfix operators (`[]` and `{}` respectively)
- others introduce type syntax
    - `Code` adds the `->` type operator which denotes the boundary between a function args and return value type

Typed tuples are defined with the infix `*` operator
    - ex. `Int * Int` is a 2 element tuple both of which are `Int`s

# Interface definitions

An `interface` can be seen as a type for a `unit`

# Class definitions

The only place to put executable code is within a `class` which you can think of as being analogous to a `module` or `package`

A `class` has an `interface` type, the `class` must provide all the elements of the `interface` to be type checked.

# Function definitons

All functions take and return one value, which is a Tuple of the args and a Tuple of the return values. Through this mechanism we can take and return mutiple arguments in a type safe way.

For example:
`let add = ($a : Int, $b : Int ) -> Int { $a + $b }`

 The binding `add` now has the type: `(Int * Int) -> Int;` the parameter definition in the function can be seen as doing a destructuring bind on the tuple.

 If you wanted to return muliple values it would be like this:
`let duplicate = ($value : Int) -> (Int * Int) { ($a, $a) }`

The binding `duplicate` will just duplicate the value given and return a 2 element tuple. This can be destructured in implicit callbacks.

# Assigment

Traditional variabel assignment is not allowed, only pattern matching, function calls and callbacks.

## Pattern Matching

With pattern matching it is possible to create variable bindings when destructuring. In this context the variable `_` means that it is safe to ignore the value. These variables are simple identifiers without sigils.

## Function Calls

Function calls can introduce variables via arguments. To differentiate these from other bindings, they must be prefixed with a sigil `$` for scalar, `@` for Array, `%` for Hash and `&` for Code. It is also possible to name a variable as just the sigil for brevity (or in cases where there is no more meaningful a name (why call it `@array` when `@` would be sufficient))

## Implicit Callbacks

Lastly you can create an implict callback through this mechanism:
```
join('=', @) <- split(',', '1,2,3,4,5')
```
The right hand side of the expression is executed first, in this case we `split` a csv on the `,` character and return an Array. Instead of assigning this array to a variable, which will be passed into another function call, we "return" it to another function call, in this case a `join` call which creates a string of `=` seperated values. The array returned from `split` is (in this example) shows as the variable `@` (for brevity), but these variables follow the same rules a function args in that they should have sigils.

It is also possible to take advantage of tuple destructuring as well, using the `duplicate` function defined above, here are some examples:
```
($x, $y) <- duplicate(10); # not very useful, but just binds two values and returns them.

(duplicate($x), duplicate($y)) <- duplicate(10); # results in this ... ((10, 10), (10, 10))

(_, duplicate($)) <- duplicate(10); # the _ is ignored and this results in ... ((10, 10))

# this results in (((10, 10), (10, 10)), ((10, 10), (10, 10)))
((duplicate($x1), duplicate($y2)), (duplicate($x3), duplicate($y4)))
    <- (duplicate($x), duplicate($y))
        <- duplicate(10);
```

```

type Any;

type Value is Any;

type Char  is Value;
type Int   is Value;
type Float is Value;
type Str   is Value;

data Error is Value = (Str);

data Bool is Value = True | False;

data Code [`a -> `b] is Value;

data Scalar[`a] is Value = Some( `a ) | None;
data Pair  [`a] is Value = Str => Scalar(`a);
data Array [`a] is Value = [] | [ Scalar(`a), Array[`a] ];
data Hash  [`a] is Value = {} | { Pair[`a],   Hash[`a]  };

## ...

let foo = () -> Str { 'bar' };

let add = ($a : Int, $b : Int) -> Int { $a + $b }

let cond = ($cond : Bool, $if : Code[ () -> `a ], $else : Code[ () -> `a ]) -> `a {
    match ($cond)
        | True  -> $if()
        | False -> $else()
}

let double_if_more_than_10 = ($val : Int) -> Int {
    cond(
        $val <= 10,
            () -> Int { $val },
            () -> Int { $val * 2 },
    )
}

## ...

interface ERROR [Error] {
    throw : Error -> ();
}

interface CHAR [Char] {
    map : (Char * Code[Char -> `a]) -> `a;
}

interface INT [Int] {
    map : (Int * Code[Int -> `a]) -> `a;

    :infix<+> : (Int * Int) -> Int;
    :infix<-> : (Int * Int) -> Int;
    :infix<*> : (Int * Int) -> Int;
    :infix</> : (Int * Int) -> Float;
}

interface FLOAT [Float] {
    map : (Float * Code[Float -> `a]) -> `a;

    :infix<+> : (Float * Float) -> Float;
    :infix<-> : (Float * Float) -> Float;
    :infix<*> : (Float * Float) -> Float;
    :infix</> : (Float * Float) -> Float;
}

interface STR [Str] {
    map : (Str * Code[Str -> `a]) -> `a;

    split   : (Str * Char)       -> Array[Str];
    join    : (Str * Array[Str]) -> Str;

    explode : (Str)         -> Array[Char];
    combine : (Array[Char]) -> Str;

    char_at : (Str * Int) -> Char
}

interface BOOL [Bool] {
    map : (Bool * Code[Bool -> `a]) -> `a;

    is_true  : (Bool) -> Bool;
    is_false : (Bool) -> Bool;
    not      : (Bool) -> Bool;

    :prefix<!> : (Bool) -> Bool;

    :infix<==> : (Bool * Bool) -> Bool;
    :infix<!=> : (Bool * Bool) -> Bool;
}

interface PAIR [Pair] {
    map   : (Pair * Code[Pair -> `a]) -> `a;

    key   : (Pair[`a]) -> Str;
    value : (Pair[`a]) -> `a;
}

interface SCALAR [Scalar] {
    map         : (Scalar[`a] * Code[`a -> `b])           -> Scalar[`b];

    get         : (Scalar[`a])                            -> `a;
    get_or_else : (Scalar[`a] * Code[() -> `a])           -> `a;
    or_else     : (Scalar[`a] * Code[() -> Scalar[`a]])   -> Scalar[`a];

    is_defined  : (Scalar[`a])                            -> Bool;
    is_empty    : (Scalar[`a])                            -> Bool;

    flatmap     : (Scalar[`a] * Code[`a -> Scalar[`b]])   -> Scalar[`b];
    flatten     : (Scalar[`a])                            -> Scalar[`a];
    filter      : (Scalar[`a] * Code[`a -> Bool])         -> Scalar[`a];
    foreach     : (Scalar[`a] * Code[`a -> ()])           -> () ;
    forall      : (Scalar[`a] * Code[`a -> Bool])         -> Bool;
    exists      : (Scalar[`a] * Code[`a -> Bool])         -> Bool;
}

interface ARRAY [Array] {
    map      : (Array[`a] * Code[`a -> `b]) -> Array[`b];

    push     : (Array[`a] * Scalar[`a])     -> Array[`a];
    pop      : (Array[`a])                  -> (Array[`a] * Scalar[`a]);

    shift    : (Array[`a])                  -> (Array[`a] * Scalar[`a]);
    unshift  : (Array[`a] * Scalar[`a])     -> Array[`a];

    contains : (Array[`a] * Scalar[`a])     -> Bool;
    reverse  : (Array[`a])                  -> Array[`a];
    length   : (Array[`a])                  -> Int;
}

interface HASH [Hash] {
    map    : (Hash[`a] * Code[`a -> `b]) -> Hash[`b];

    get    : (Hash[`a] * Str)            -> Scalar[`a];
    exists : (Hash[`a] * Str)            -> Bool;
    delete : (Hash[`a] * Str)            -> Hash[`a] * Scalar[`a];

    keys   : (Hash[`a])                  -> Array[Str];
    values : (Hash[`a])                  -> Array[`a];
}

## ....

class Core.Bool : BOOL {

    method map = ($ : Bool, & : Code[ Bool -> `a ] ) -> `a {
        &($)
    }

    method is_true = ($ : Bool) -> Bool {
        match ($)
            | True  -> True
            | False -> False
    }

    method is_false = ($ : Bool) -> Bool {
        match ($)
            | True  -> False
            | False -> True
    }

    method not = ($ : Bool) -> Bool {
        match ($)
            | True  -> False
            | False -> True
    }

    method :prefix<!> = ($ : Bool) -> Bool {
        not($)
    }

    method :infix<==> = ($a : Bool, $b : Bool) -> Bool {
        match ($a)
            | $b -> True
            | _  -> False
    }

    method :infix<!=> = ($a : Bool, $b : Bool) -> Bool {
        not($a eq $b)
    }
}

class Core.Scalar : SCALAR {

    method get = ($ : Scalar[`a]) -> `a {
        match ($)
            | None    -> Error('Cannot call ->get on None')
            | Some(x) -> x
    }

    method get_or_else = ($ : Scalar[`a], & : Code[() -> `a]) -> `a {
        match ($)
            | None    -> &()
            | Some(x) -> x
    }

    method or_else = ($ : Scalar[`a], & : Code[() -> Scalar[`a]]) -> Scalar[`a] {
        match ($)
            | None    -> &()
            | Some(x) -> Some(x)
    }

    method is_defined = ($ : Scalar[`a]) -> Bool {
        match ($)
            | None    -> False
            | Some(_) -> True
    }

    method is_empty = ($ : Scalar[`a]) -> Bool {
        match ($)
            | None    -> True
            | Some(_) -> False
    }

    method map = ($ : Scalar[`a], & : Code[`a -> `b]) -> Scalar[`b] {
        match ($)
            | None    -> None
            | Some(x) -> Some(&(x))
    }

    method flatmap = ($ : Scalar[`a], & : Code[`a -> Scalar[`b]]) -> Scalar[`b] {
        match ($)
            | None    -> None
            | Some(x) -> &(x)
    }

    method flatten = ($ : Scalar[`a]) -> Scalar[`a] {
        match ($)
            | None    -> None
            | Some(x) -> Some(x)
    }

    method filter = ($ : Scalar[`a], & : Code[`a -> Bool]) -> Scalar[`a] {
        match ($)
            | None    -> None;
            | Some(x) -> match &(x)
                | True  -> Some(x)
                | False -> None
    }

    method foreach = ($ : Scalar[`a], & : Code[`a -> ()]) -> () {
        match ($)
            | None    -> ()
            | Some(x) -> &(x)
    }

    method forall = ($ : Scalar[`a], & : Code[`a -> Bool]) -> Bool {
        match ($)
            | None    -> True
            | Some(x) -> &(x)
    }

    method exists = ($ : Scalar[`a], & : Code[`a -> Bool]) -> Bool {
        match ($)
            | None    -> Fals
            | Some(x) -> &(x
    }
}

class Core.Array : ARRAY {

    method map = (@ : Array[`a], & : Code[`a -> `b]) -> Array[`b] {
        match (@)
            | []       -> []
            | [ h, t ] -> [ &(h), map(t, &) ]
    }

    method push = (@ : Array[`a], $ : Scalar[`a]) -> Array[`a] {
        reverse(unshift(reverse(@), $))
    }

    method pop = (@ : Array[`a]) -> (Array[`a] * Scalar[`a])  {
        (reverse(@), $v) <- shift(reverse(@))
    }

    method shift = (@ : Array[`a]) -> (Array[`a] * Scalar[`a])  {
        match (@)
            | []       -> (@, None)
            | [ h, t ] -> (t, Some(h))
    }

    method unshift = (@ : Array[`a], $ : Scalar[`a]) -> Array[`a] {
        [ $, @ ]
    }

    method contains = (@ : Array[`a], $ : Scalar[`a]) -> Bool {
        match (@)
            | []       -> False
            | [ $, _ ] -> True
            | [ _, t ] -> contains(t, $)
    }

    method reverse = (@ : Array[`a]) -> Array[`a] {
        match (@)
            | []       -> []
            | [ h, t ] -> [ reverse(t), h ]
    }

    method length = (@ : Array[`a]) -> Int {
        match (@)
            | []       -> 0
            | [ _, t ] -> 1 + length(t)
    }
}

class Core.Hash : HASH {

    method map = (% : Hash[`a], & : Code[`a -> `b]) -> Hash[`b] {
        match (%)
            | {}          -> {}
            | { p, rest } -> { &(p), map(rest, &) }
        }
    }

    method get = (% : Hash[`a], $key : Str) -> Scalar[`a] {
        match (%)
            | {}                  -> None
            | { $key => v, _    } -> Some(v)
            | { _    => _, rest } -> get(rest, $key)
    }

    method exists = (% : Hash[`a], $key : Str) -> Bool {
        match (%)
            | {}                  -> False
            | { $key => _, _    } -> True
            | { _    => _, rest } -> exists(rest, $key)
    }

    method delete = (% : Hash[`a], $key : Str) -> Hash[`a] * Scalar[`a] {
        match (%)
            | {}                  -> {}
            | { $key => _, rest } -> rest
            | { k    => v, rest } -> { k => v, delete(rest, $key) }
    }

    method keys = (% : Hash[`a]) -> Array[Str] {
        match (%)
            | {}               -> []
            | { k => _, rest } -> [ k, keys( rest ) ]
    }

    method values = (% : Hash[`a]) -> Array[`a] {
        match (%)
            | {}               -> []
            | { _ => v, rest } -> [ v, values( rest ) ]
    }

}

actor Bounce {

    has $.count = 0;

    recieve ($from) {
        | bounce ($msg) -> $from ->! $msg, ($x + 1)
        | Error  ($msg) -> throw Error("Got msg($msg) from bounce")
    }
}




```

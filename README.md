# Corgi - A Functional Language with CEK Machine

Corgi is a small functional programming language implemented in modern Perl (v5.40). It features auto-currying, first-class closures, and is evaluated using a CEK (Control-Environment-Kontinuation) abstract machine.

## Overview

Corgi compiles token streams into Abstract Syntax Trees (ASTs) using a Pratt parser with operator precedence, then evaluates them using a CEK machine. The language is purely functional with emphasis on lambda calculus and currying.

## Architecture

```
Tokens → Parser (Pratt) → AST → Machine (CEK) → Result
```

### Core Components

1. **Parser** - Pratt parser with operator precedence
2. **AST** - Abstract syntax tree representation
3. **Machine** - CEK abstract machine for evaluation
4. **Closure** - First-class function closures

## Language Features

### Lambda Functions

Lambdas use the arrow syntax `->` and are automatically curried:

```perl
# Single parameter
x -> x + 1

# Multiple parameters (auto-curried)
x, y -> x + y    # Equivalent to: x -> (y -> x + y)

# Explicit currying
x -> y -> x + y
```

All lambdas are single-parameter internally. Multi-parameter syntax is syntactic sugar that desugars to nested lambdas.

### Closures

Functions capture their lexical environment:

```perl
# Closure captures 'y' from environment
x -> x + y    # When y=100 in env, creates closure over y
```

### Operators

**Arithmetic:** `+`, `-`, `*`, `/`, `%`, `**` (exponentiation)
**Comparison:** `==`, `!=`, `<`, `>`, `<=`, `>=`
**Logical:** `&&`, `||`
**Structural:**
- `;` - Sequencing (evaluate left, return right)
- `,` - List construction (creates arrays)
- `:` - Pair construction (creates hashes)
- `.` - Member access
- `->` - Lambda construction

### Operator Precedence

From lowest to highest binding power:

```
->  (0.1)  - Lambda (right-associative)
;   (0.5)  - Sequencing
,   (1)    - List construction
:   (5)    - Pair construction
||  (10)   - Logical OR
&&  (20)   - Logical AND
==  (30)   - Equality
<   (40)   - Comparison
+   (50)   - Addition/Subtraction
*   (60)   - Multiplication/Division/Modulo
**  (70)   - Exponentiation (right-associative)
.   (80)   - Member access
```

### BIND Nodes

The `BIND` node represents binding sites in the AST:

```perl
x -> body    # Becomes: BINOP('->', BIND('x'), body)
```

This design allows BIND to be reused for future assignment operators.

## Module Structure

```
lib/Corgi/
├── AST.pm                   # AST node classes
│   ├── Node                 # Base node
│   ├── Term                 # Values (constants, identifiers)
│   ├── Void                 # Void/unit type
│   ├── Bind                 # Binding sites
│   ├── Apply                # Function application
│   ├── UnOp                 # Unary operations
│   └── BinOp                # Binary operations
│
├── Parser.pm                # Pratt parser
├── Parser/
│   └── Precedence.pm        # Operator precedence table
│
├── Machine.pm               # CEK abstract machine
├── Machine/
│   └── Primitives.pm        # Primitive operations
│
├── Closure.pm               # Closure representation
└── Util.pm                  # AST debugger/visualizer
```

## Usage Example

```perl
use v5.40;
use Corgi::AST;
use Corgi::Parser;
use Corgi::Parser::Precedence qw( $PRECEDENCE );
use Corgi::Machine;
use Corgi::Machine::Primitives qw( $PRIMITIVES );

# Create parser
my $parser = Corgi::Parser->new(
    tokens => ['x', ',', 'y', '->', 'x', '+', 'y'],
    precedence => $PRECEDENCE
);

# Parse to AST
my $ast = $parser->parse();

# Create and configure machine
my $machine = Corgi::Machine->new;
$machine->load_primitives($PRIMITIVES);

# Evaluate (returns a closure)
my $add = $machine->run($ast);

# Apply curried function
my $add5 = $machine->run(
    Corgi::AST::Apply->new(
        name => 'apply',
        func => $add,
        args => [Corgi::AST::Term->new(name => 'const', value => 5)]
    )
);

# Apply again to get result
my $result = $machine->run(
    Corgi::AST::Apply->new(
        name => 'apply',
        func => $add5,
        args => [Corgi::AST::Term->new(name => 'const', value => 3)]
    )
);

say $result;  # 8
```

## CEK Machine

The CEK machine evaluates ASTs directly without compilation to bytecode. It maintains three components:

- **Control (C):** The current expression being evaluated
- **Environment (E):** Variable bindings (hash mapping names to values)
- **Kontinuation (K):** Explicit stack of continuation frames

### Continuation Frames

- `HALT` - Evaluation complete
- `BINOP_LEFT` - Evaluated left operand, now evaluate right
- `BINOP_RIGHT` - Both operands evaluated, apply operator
- `APPLY_FUNC` - Function evaluated, now evaluate arguments
- `APPLY_ARGS` - Accumulating evaluated arguments

### Evaluation Rules

**Lambda (`->`)**:
```
BINOP('->', BIND(x), body) → CLOSURE(x, body, env)
```

**Application**:
```
APPLY(closure, args) → eval(body, env[x ↦ arg])
```

**Binary operators**:
```
BINOP(op, left, right) → eval(left) then eval(right) then apply(op)
```

## Testing

```bash
# Parser tests
perl t/001-parser.t

# Machine/evaluation tests
perl t/002-machine.t
```

### Parser Tests

- Arithmetic expression parsing
- Lambda syntax with auto-currying
- Operator precedence
- Sequencing and pair construction

### Machine Tests

- Arithmetic evaluation
- Lambda application
- Closure environment capture
- Currying and partial application
- Sequencing semantics

## Design Principles

### 1. Auto-Currying

All functions are single-parameter. Multi-parameter syntax automatically converts to nested single-parameter functions:

```perl
f(x, y, z) = x + y + z
# Becomes:
f = x -> (y -> (z -> x + y + z))
```

### 2. Operator-Based Lambdas

Lambdas are not a special form - they're just the `->` operator with BIND on the left:

```perl
BINOP('->', BIND('x'), body)
```

This makes the language more uniform and extensible.

### 3. Explicit Continuations

The CEK machine makes control flow explicit through continuation frames, enabling:
- Clear semantics
- Easier debugging
- Foundation for advanced features (exceptions, coroutines)

### 4. Direct AST Interpretation

No compilation to bytecode. The machine evaluates AST nodes directly, simplifying the implementation and making it easier to add features.

## Future Extensions

Potential additions to the language:

1. **Assignment operator** (`=`) using BIND nodes
2. **Pattern matching** on data structures
3. **Let bindings** for local definitions
4. **Recursive bindings** (letrec)
5. **Call syntax** (currently requires manual APPLY nodes)
6. **Type system** (Hindley-Milner type inference)
7. **Lazy evaluation** for `&&` and `||`
8. **List comprehensions**
9. **Module system**
10. **First-class continuations** (call/cc)

## Implementation Notes

### Right-Associative Operators

The `->` and `**` operators are right-associative:

```perl
x -> y -> body    # Parses as: x -> (y -> body)
2 ** 3 ** 2       # Parses as: 2 ** (3 ** 2)
```

Implemented by passing `$bp - 1` in the parser's `led()` method for these operators.

### Special Operators in Machine

Some operators are handled specially in the machine rather than as primitives:

- `->` creates closures during evaluation
- `;` implements sequencing (discard left value)
- `,` constructs arrays
- `:` constructs hash pairs
- `.` performs member access on hashes

### Environment Capture

Closures capture the entire environment when created:

```perl
my $closure = CLOSURE->new(
    param => 'x',
    body  => $body_ast,
    env   => $current_env  # Captured!
);
```

When applied, a new environment extends the captured one with the parameter binding.

## Requirements

- Perl v5.40 or later
- Experimental features: `class`, `switch`
- Core modules: `Scalar::Util`

## License

This is experimental research code exploring language implementation techniques.

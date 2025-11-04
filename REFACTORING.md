# Corgi Language - Refactoring Summary

## Overview
Successfully refactored from a monolithic test file into a clean modular structure with separated concerns.

## Module Structure

### Core Modules (`lib/Corgi/`)

1. **AST.pm** - All AST node classes
   - `Corgi::AST::Node` - Base node
   - `Corgi::AST::Term` - Terminal values (constants, identifiers)
   - `Corgi::AST::Void` - Void/unit type
   - `Corgi::AST::Bind` - Binding sites (lambda params, assignment targets)
   - `Corgi::AST::Apply` - Function application
   - `Corgi::AST::UnOp` - Unary operations
   - `Corgi::AST::BinOp` - Binary operations

2. **Parser.pm** - Pratt parser
   - Operator precedence parsing
   - Auto-currying for lambdas
   - Converts `x, y -> body` to nested `x -> (y -> body)`

3. **Parser/Precedence.pm** - Operator precedence table
   - Exported `$PRECEDENCE` hash
   - Single source of truth for operator precedence
   - Used by Parser and tests

4. **Machine.pm** - CEK abstract machine
   - Control-Environment-Kontinuation evaluation
   - First-class closures
   - Tail-call friendly architecture

5. **Machine/Primitives.pm** - Primitive operations
   - Exported `$PRIMITIVES` hash
   - All arithmetic, comparison, and logical operators
   - Used by Machine and tests

6. **Closure.pm** - Closure representation
   - Single parameter (curried)
   - Captured environment
   - Body AST

7. **Util.pm** - Utilities
   - `Corgi::Util::Debugger` - AST visualization

## Key Design Decisions

### 1. BIND Nodes Replace LAMBDA
- **Before:** Special `LAMBDA` node with array of params
- **After:** `BINOP('->', BIND(x), body)`
- **Benefit:** Uniform representation, reusable for assignment

### 2. Auto-Currying
- All lambdas are single-parameter
- `x, y -> body` desugars to `x -> (y -> body)`
- Enables partial application naturally

### 3. Arrow Operator (`->`)
- Lowest precedence (0.1)
- Right-associative for currying
- Works within operator precedence framework

### 4. CEK Machine Instead of Bytecode
- **Removed:** Compiler, BYTECODE, stack-based VM
- **Added:** Direct AST interpretation with explicit continuations
- **Benefit:** Simpler, supports closures, easier to extend

## Operator Precedence Table

```perl
'->'  => 0.1,    # lambda (right-assoc)
';'   => 0.5,    # sequencing
','   => 1,      # list construction
':'   => 5,      # pair construction
'||'  => 10,     # logical or
'&&'  => 20,     # logical and
'=='  => 30,     # equality
'<'   => 40,     # comparison
'+'   => 50,     # addition/subtraction
'*'   => 60,     # multiplication/division
'**'  => 70,     # exponentiation (right-assoc)
'.'   => 80,     # member access
```

## Test Structure

### t/001-parser.t
- Arithmetic expressions
- Lambda syntax
- Auto-currying
- Sequencing
- Pair construction

### t/002-machine.t
- Arithmetic evaluation
- Lambda evaluation
- Closure environment capture
- Currying with partial application
- Sequencing semantics

## Primitive Operations

All primitive operations are defined in `Machine/Primitives.pm`:

**Arithmetic:** `+`, `-`, `*`, `/`, `%`, `**`
**Comparison:** `==`, `!=`, `<`, `>`, `<=`, `>=`
**Logical:** `&&`, `||` (note: evaluated eagerly in CEK)

**Special operators** (handled in Machine.pm):
- `->` : Creates closures
- `;`  : Sequencing (discard left, return right)
- `,`  : List construction (returns arrayref)
- `:`  : Pair construction (returns hashref)
- `.`  : Member access (requires object/hash)

## Example Usage

```perl
use Corgi::AST;
use Corgi::Parser;
use Corgi::Parser::Precedence qw( $PRECEDENCE );
use Corgi::Machine;
use Corgi::Machine::Primitives qw( $PRIMITIVES );

my $parser = Corgi::Parser->new(
    tokens => ['x', '->', 'x', '+', 1],
    precedence => $PRECEDENCE
);

my $ast = $parser->parse();

my $machine = Corgi::Machine->new;
$machine->load_primitives($PRIMITIVES);

my $closure = $machine->run($ast);  # Returns a closure
```

## Next Steps

Potential areas for expansion:
1. Add assignment operator `=` using BIND nodes
2. Implement pattern matching
3. Add let/letrec for recursive bindings
4. Implement call syntax (currently manual APPLY nodes)
5. Add more primitive operations
6. Implement proper error reporting with source locations
7. Add type system (Hindley-Milner?)

## Testing

```bash
perl t/001-parser.t   # Parser tests
perl t/002-machine.t  # Machine/evaluation tests
```

All tests passing! ✓

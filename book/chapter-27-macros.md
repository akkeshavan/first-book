# Chapter 25: Metaprogramming with Macros

First's macro system lets you write compile-time code transformations in
ordinary First.  Macros run *before* type-checking and splice rewritten AST
fragments back into the program.  Because macro bodies are just First code
(evaluated by an interpreter, not a separate meta-language), there is no
context switch to learn.

---

## Declaring a macro

```first
macro double($x) -> Syntax {
  return quote { $x + $x };
}

export function f(n: Int) -> Int {
  return double(n + 1);   // expands to (n + 1) + (n + 1)
}
```

The parameter `$x` captures whatever syntax the caller passes.  `quote { ... }`
lifts an expression to a `Syntax` value; `$x` inside quotes splices it back.

A macro may have multiple parameters:

```first
macro if_zero($n, $then, $else) -> Syntax {
  return quote { if $n == 0 { $then } else { $else } };
}
```

---

## The `Syntax` ADT

Macro bodies work with `Syntax` values.  The full type, defined in
`lib/Macro.first`, is:

```first
type Syntax =
  | SAtom(String)                   // identifier or keyword
  | SInt(Int)                       // integer literal
  | SStr(String)                    // string literal
  | SBool(Bool)                     // boolean literal
  | SList(Array<Syntax>)            // argument group / list
  | SNode(String, Array<Syntax>);   // tagged composite node
```

Constructors and predicates available inside macro bodies:

| Builtin           | Description |
|-------------------|-------------|
| `SAtom(s)`        | Construct an atom (identifier) |
| `SInt(n)`         | Construct an integer literal |
| `SStr(s)`         | Construct a string literal |
| `SBool(b)`        | Construct a boolean literal |
| `SList(arr)`      | Construct a list of syntax nodes |
| `SNode(tag, arr)` | Construct a tagged node |
| `isSAtom(s)` / `isSInt(s)` / … | Predicate tests |
| `atomName(s)`     | Extract the string from an `SAtom` |
| `nodeTag(s)`      | Extract the tag string from an `SNode` |
| `nodeChildren(s)` | Extract children from an `SNode` |
| `listItems(s)`    | Extract items from an `SList` |
| `intVal(s)` / `strVal(s)` / `boolVal(s)` | Extract leaf values |

### SNode tag reference

When constructing or inspecting composite nodes, the tag string names the
node kind.  Here are the tags the compiler uses:

| Tag            | Children (in order)                   | Meaning |
|----------------|---------------------------------------|---------|
| `"call"`       | `[callee: SAtom, args...]`            | Function call |
| `"binary"`     | `[op: SAtom, lhs, rhs]`              | Binary op (`+`, `-`, `*`, `/`, `%`, `==`, `!=`, `<`, `<=`, `>`, `>=`, `&&`, `\|\|`, `++`) |
| `"unary"`      | `[op: SAtom, operand]`               | Unary op (`-`, `!`) |
| `"if"`         | `[cond, then, else]`                  | If-expression |
| `"match"`      | `[scrutinee, arm...]`                 | Match-expression |
| `"arm"`        | `[pattern, body]`                     | One match arm |
| `"let"`        | `[name: SAtom, value]`               | Let binding |
| `"var"`        | `[name: SAtom, value]`               | Mutable var binding |
| `"assign"`     | `[name: SAtom, value]`               | Assignment |
| `"return"`     | `[value]`                             | Return statement |
| `"block"`      | `[stmt...]`                           | Block expression |
| `"lambda"`     | `[params: SList, body]`              | Anonymous function |
| `"field"`      | `[receiver, field: SAtom]`           | Field access |
| `"index"`      | `[array, index]`                      | Array index |
| `"array"`      | `[elem...]`                           | Array literal |
| `"record"`     | `[field-entry...]`                    | Record literal |
| `"field_entry"`| `[name: SAtom, value]`               | One record field |
| `"type_ann"`   | `[expr, type: SAtom]`                | Type annotation |

---

## Hygienic name generation with `gensym`

When a macro introduces a new binding, use `gensym` to avoid accidental
capture:

```first
macro get_fresh_name($x) -> Syntax {
  let fresh = gensym("tmp");
  // fresh is an SAtom like SAtom("tmp_m1").
  // Use atomName(fresh) to get the string.
  return SStr(atomName(fresh));
}
```

`gensym(base)` returns an `SAtom` whose name is globally unique within a
compilation.  Pass the resulting atom wherever you need a fresh identifier.

---

## Cross-module macros

Macros exported from a module are automatically available to any file that
imports that module with `import * "Module"`:

```first
// lib/Utils.first
export macro assert_eq($a, $b) -> Syntax {
  return quote {
    if $a != $b {
      println("assertion failed");
    }
  };
}
```

```first
// main.first
import * "Utils"

export interaction main() -> Unit {
  assert_eq(1 + 1, 2);  // expands at compile time
}
```

Local macros take priority over imported ones with the same name.

---

## `@derive` attribute syntax

As an alternative to `derive(...)`, you can use the Lean 4–style attribute
notation:

```first
// Legacy syntax (still works):
derive(ToString, Eq) type Color = | Red | Green | Blue;

// Attribute syntax:
@derive(ToString, Eq) type Color = | Red | Green | Blue;

// With export:
export @derive(Eq, Ord) type Priority = | Low | Medium | High;
```

Both forms produce identical compiled output.

---

## Macros inside `interaction` bodies

Macros work inside `interaction` bodies the same as inside `function` bodies:

```first
macro greet($name) -> Syntax {
  return quote { "Hello, " + $name };
}

export interaction main() -> Unit {
  let msg = greet("world");
  println(msg);
}
```

---

## Macro body language

Macro bodies are evaluated by a small interpreter supporting:

- `let`/`var` bindings, `return`, `if`/`else`
- `match` on `Syntax` constructors
- Arithmetic and string operations (`+`, `-`, `*`, `/`, `%`, `++`)
- Array literals and `length`, `concat` builtins
- All `Syntax` constructors and predicates listed above
- `gensym(base)` for hygienic names
- `intToString(n)` for string conversion

The interpreter does **not** support I/O, loops, or recursion.  For complex
transformations, write helper functions in the macro body using `let` and
`match`.

---

## Summary

| Feature | Syntax |
|---------|--------|
| Declare a macro | `macro name($p) -> Syntax { body }` |
| Export a macro | `export macro name($p) -> Syntax { body }` |
| Quote an expression | `quote { expr }` |
| Splice a Syntax value | `$name` inside `quote { }` |
| Inspect a node's tag | `nodeTag(s)` |
| Inspect a node's children | `nodeChildren(s)` |
| Generate a fresh identifier | `gensym("base")` |
| Import a macro from a module | `import * "Module"` (automatically available) |
| Attribute-style derive | `@derive(Eq, Ord) type T = ...` |

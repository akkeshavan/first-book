# Appendix C: Monadic Operators

First provides four **monadic operators** (`>>=`, `>>`, `<$>`, `<*>`) for composing computations in a clear, structural way. These operators are allowed in both `function` and `interaction` declarations. **Purity is determined by the operand types, not by the operator itself.**

A chain of `>>=` over `Option<T>` values is entirely pure. A chain over I/O operations is effectful. The compiler enforces the purity boundary at the operand level — a pure function cannot call I/O built-ins regardless of how those calls are written.

---

## 1. The four operators

The parser rewrites each operator into a function call. The Prelude provides `bind`, `fmap`, and `apply` for `Option<T>`.

| Operator | Desugaring                                   | Meaning |
|----------|----------------------------------------------|---------|
| `>>=`    | `bind(m, f)`                                | Run `m`; pass its result to `f`; return the result of `f`. If `m` fails (None/Err), `f` is not called. |
| `>>`     | `then(m, n)`                                | Run `m`, then `n`; return the result of `n`. Both are evaluated eagerly (safe for pure chains; see note). |
| `<$>`    | `fmap(f, m)`                                | Apply pure function `f` to the value inside `m`, keeping the container type. |
| `<*>`    | `apply(f, m)`                               | Applicative: apply a function inside a context to a value inside a context. |

**Note on `>>`:** Both sides of `>>` are evaluated eagerly before `then` is called. For pure `Option`/`Result` chains this is safe — there are no side effects to sequence. For interaction chains, deferred sequencing (where the right side only executes if the left succeeds) will be a property of the future `Interaction<T>` type. The do-block already generates deferred continuations for `expr;` lines; infix `>>` will gain this behaviour when first-class interaction types land.

---

## 2. Pure Option composition inside a `function`

Monadic operators are **not** restricted to interactions. The following is legal:

```first
function safeDivide(a: Int, b: Int) -> Option<Int> {
  return if (b == 0) { None() } else { Some(a / b) };
}

function parsePositive(n: Int) -> Option<Int> {
  return if (n > 0) { Some(n) } else { None() };
}

// Pure function using >>= — entirely legal.
function calculateRatio(a: Int, b: Int) -> Option<Int> {
  return parsePositive(b)
      >>= function(divisor: Int) -> Option<Int> {
            return safeDivide(a, divisor);
          };
}
```

`calculateRatio(100, 4)` returns `Some(25)`. `calculateRatio(100, 0)` returns `None` — the division is never attempted.

---

## 3. Lifting a pure function with `<$>` (fmap)

```first
function doubleIfPresent(opt: Option<Int>) -> Option<Int> {
  return (function(x: Int) -> Int { return x * 2; }) <$> opt;
}
```

`doubleIfPresent(Some(21))` returns `Some(42)`. `doubleIfPresent(None())` returns `None`.

---

## 4. Result error propagation

For `Result<T, E>`, use `andThen` and `mapResult` from the Prelude (2-parameter HKT dispatch for `>>=` is not yet supported for `Result`):

```first
function parseInt(s: String) -> Result<Int, String> { ... }
function requirePositive(n: Int) -> Result<Int, String> { ... }

// Pure function: parse then validate.
function parseAndValidate(s: String) -> Result<Int, String> {
  return andThen(parseInt(s), requirePositive);
}
```

Short-circuiting works automatically: if `parseInt` returns `Err(...)`, `requirePositive` is never called.

---

## 5. Mixed pipeline: pure stages, interaction boundary

The recommended architecture keeps pure functions pure and delegates I/O to interactions:

```first
// Pure stages — independently verifiable.
function parse(s: String) -> Option<Int>  { ... }
function validate(n: Int) -> Option<Int>  { ... }
function transform(n: Int) -> Int         { ... }

// Interaction owns the I/O boundary.
interaction main() -> Unit {
  let raw    = readLine();
  let result = parse(raw) >>= validate;
  match result {
    Some(n) => println(intToString(transform(n))),
    None    => println("invalid input")
  };
  return;
}
```

The `>>=` chain is pure (over `Option<Int>`), so First verifies it in the pure fragment. Only `readLine` and `println` are interactions.

---

## 6. Prelude support

After `import * "Prelude"`, the following free functions are in scope for `Option<T>`:

| Function | Signature | Operator |
|----------|-----------|----------|
| `bind`   | `(Option<A>, A -> Option<B>) -> Option<B>` | `>>=` |
| `fmap`   | `(A -> B, Option<A>) -> Option<B>` | `<$>` |
| `apply`  | `(Option<A -> B>, Option<A>) -> Option<B>` | `<*>` |

For `Result<T, E>`:

| Function      | Signature | Meaning |
|---------------|-----------|---------|
| `andThen`     | `(Result<T,E>, T -> Result<U,E>) -> Result<U,E>` | bind / `>>=` equivalent |
| `mapResult`   | `(Result<T,E>, T -> U) -> Result<U,E>` | fmap equivalent |

---

## 7. Summary

| Concept | Detail |
|---------|--------|
| **Where allowed** | Both `function` and `interaction`. Purity depends on operand types. |
| `>>=` | Monadic bind — short-circuits on failure. |
| `>>` | Monadic sequence — right side is deferred (not evaluated if left fails). |
| `<$>` | Functor map — apply a pure function inside a container. |
| `<*>` | Applicative — combine two context-wrapped values. |
| **Option support** | `bind`, `fmap`, `apply` in Prelude. |
| **Result support** | `andThen`, `mapResult` in Prelude. |

---

## Runnable example

The project `examples/chapter-15-monadic-operators` demonstrates all three patterns. From the repo root:

```bash
cd examples/chapter-15-monadic-operators
fir run
```

Expected output: pure Option chains, pure Result validation, and a mixed pipeline that reads from stdin.

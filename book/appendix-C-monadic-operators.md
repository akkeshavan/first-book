# Appendix C: Monadic Operators

First provides four **monadic operators** (`>>=`, `>>`, `<$>`, `<*>`) for composing computations in a clear, structural way. These operators are allowed in both `function` and `interaction` declarations. **Purity is determined by the operand types, not by the operator itself.**

A chain of `>>=` over `Option<T>` values is entirely pure. A chain over I/O operations is effectful. The compiler enforces the purity boundary at the operand level — a pure function cannot call I/O built-ins regardless of how those calls are written.

---

## 1. The four operators

The parser rewrites each operator into a function call. The Prelude provides `bind`, `fmap`, and `apply` overloads for both `Option<T>` and `Result<T,E>`.

| Operator | Desugaring                                              | Meaning |
|----------|---------------------------------------------------------|---------|
| `>>=`    | `bind(m, f)`                                           | Run `m`; pass its result to `f`; return the result of `f`. If `m` fails (None/Err), `f` is not called. |
| `>>`     | `bind(m, function(_) { return n; })`                   | Run `m`; if it succeeds discard the value and run `n`. **`n` is deferred** — it is only evaluated if `m` succeeds. |
| `<$>`    | `fmap(f, m)`                                           | Apply pure function `f` to the value inside `m`, keeping the container type. |
| `<*>`    | `apply(f, m)`                                          | Applicative: apply a function inside a context to a value inside a context. |

**`>>` deferred semantics:** `a >> b` desugars to `bind(a, function(_) { return b; })`, not to `then(a, b)`. The right-hand side `b` is wrapped in a lambda and only evaluated when `a` produces a successful value. This means a short-circuiting monad (Option, Result) never evaluates `b` when `a` fails.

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

`>>=` works for `Result<T,E>` exactly as it does for `Option<T>`. The Prelude provides `bind`/`fmap`/`apply` overloads for `Result`, so the compiler resolves the right overload from the first argument's type:

```first
function parseInt(s: String) -> Result<Int, String> { ... }
function requirePositive(n: Int) -> Result<Int, String> { ... }
function doubleResult(n: Int) -> Result<Int, String> { return Ok(n * 2); }

// >>= chains — pure function, error propagation automatic.
function parseAndValidate(s: String) -> Result<Int, String> {
  return parseInt(s) >>= requirePositive;
}

// Multi-stage chain:
function parseDoubleValidate(s: String) -> Result<Int, String> {
  return parseInt(s) >>= doubleResult >>= requirePositive;
}
```

Short-circuiting is automatic: if `parseInt` returns `Err(...)`, the remaining stages are skipped and the error is threaded through. `andThen` from the Prelude is a named alias for the same operation and can be used interchangeably.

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

After `import * "Prelude"`, the following free functions are in scope. The compiler resolves the right overload from the first argument's type:

**Option overloads:**

| Function | Signature | Operator |
|----------|-----------|----------|
| `bind`   | `(Option<A>, A -> Option<B>) -> Option<B>` | `>>=` |
| `fmap`   | `(A -> B, Option<A>) -> Option<B>` | `<$>` |
| `apply`  | `(Option<A -> B>, Option<A>) -> Option<B>` | `<*>` |

**Result overloads:**

| Function | Signature | Operator |
|----------|-----------|---------|
| `bind`   | `(Result<T,E>, T -> Result<U,E>) -> Result<U,E>` | `>>=` |
| `fmap`   | `(A -> B, Result<A,E>) -> Result<B,E>` | `<$>` |
| `apply`  | `(Result<A->B,E>, Result<A,E>) -> Result<B,E>` | `<*>` |
| `andThen` | `(Result<T,E>, T -> Result<U,E>) -> Result<U,E>` | alias for `bind` |
| `mapResult` | `(Result<T,E>, T -> U) -> Result<U,E>` | non-operator fmap |

---

## 7. Summary

| Concept | Detail |
|---------|--------|
| **Where allowed** | Both `function` and `interaction`. Purity depends on operand types. |
| `>>=` | Monadic bind — short-circuits on failure. Works for `Option` and `Result`. |
| `>>` | Monadic sequence — RHS wrapped in a thunk, only evaluated if LHS succeeds. |
| `<$>` | Functor map — apply a pure function inside a container. |
| `<*>` | Applicative — combine two context-wrapped values. |
| **Option support** | `bind`, `fmap`, `apply` overloads in Prelude. |
| **Result support** | `bind`, `fmap`, `apply` overloads in Prelude (`andThen`/`mapResult` are aliases). |

---

## Runnable example

The project `examples/chapter-15-monadic-operators` demonstrates all three patterns. From the repo root:

```bash
cd examples/chapter-15-monadic-operators
fir run
```

Expected output: pure Option chains, pure Result validation, and a mixed pipeline that reads from stdin.

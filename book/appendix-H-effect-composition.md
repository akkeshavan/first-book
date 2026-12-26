# Appendix H: Effect Composition — What Works Now and What's Coming

This appendix maps First's current effect-composition capabilities against a principled design, so you know exactly what you can rely on today and where the roadmap leads.

---

## 1. The two layers of effect composition

**Layer 1 — Pure composition** (available now): combine values inside `Option<T>`, `Result<T,E>`, or any other pure container using monadic operators, `|>`, and free functions from the Prelude. No effect system required.

**Layer 2 — Interaction composition** (planned): sequence, map, and filter computations that perform I/O as first-class values, with correct deferred evaluation and static effect tracking.

---

## 2. What works today

### `|>` — forward pipe (syntactic sugar)

`a |> f` desugars to `f(a)`. It is purely syntactic — no monad, no effect awareness. It composes any expressions as long as the types line up.

```first
function double(n: Int) -> Int  { return n * 2; }
function negate(n: Int) -> Int  { return 0 - n; }
function fmt(n: Int) -> String  { return intToString(n); }

let result = 3 |> double |> negate |> fmt;  // "-6"
```

For partial application, `x |> f(y)` desugars to `f(x, y)` (injects `x` as the first argument):

```first
function add(a: Int, b: Int) -> Int { return a + b; }

let r = 10 |> add(5);  // add(10, 5) = 15
```

### `>>=`, `<$>`, `<*>` — monadic operators in pure functions

Allowed in both `function` and `interaction` declarations. Purity is determined by the operand types. A chain of `>>=` over `Option<Int>` inside a `function` is entirely pure.

```first
function safeDiv(a: Int, b: Int) -> Option<Int> {
  return if (b == 0) { None() } else { Some(a / b) };
}
function doubleOpt(n: Int) -> Option<Int> { return Some(n * 2); }

// Pure function — legal.
function compute(a: Int, b: Int) -> Option<Int> {
  return safeDiv(a, b) >>= doubleOpt;
}
```

### Combining `|>` and `>>=`

```first
function pipeline(raw: String) -> Option<Int> {
  return parseInt(raw) >>= validate >>= function(n: Int) -> Option<Int> {
    return Some(n |> double |> clamp);
  };
}
```

### `andThen` and `mapResult` for `Result<T,E>`

The 2-parameter HKT dispatch needed to make `>>=` work for `Result` is not yet implemented. Use `andThen` and `mapResult` directly:

```first
function parseAndValidate(s: String) -> Result<Int, String> {
  return andThen(parseInt(s), requirePositive);
}
```

### Free functions in Prelude

| Function | Type | Operator |
|----------|------|----------|
| `bind`   | `(Option<A>, A -> Option<B>) -> Option<B>` | `>>=` for Option |
| `fmap`   | `(A -> B, Option<A>) -> Option<B>` | `<$>` for Option |
| `apply`  | `(Option<A->B>, Option<A>) -> Option<B>` | `<*>` for Option |
| `bind`   | `(Result<T,E>, T -> Result<U,E>) -> Result<U,E>` | `>>=` for Result |
| `fmap`   | `(A -> B, Result<A,E>) -> Result<B,E>` | `<$>` for Result |
| `apply`  | `(Result<A->B,E>, Result<A,E>) -> Result<B,E>` | `<*>` for Result |
| `andThen` | `(Result<T,E>, T -> Result<U,E>) -> Result<U,E>` | alias for Result bind |
| `mapResult` | `(Result<T,E>, T -> U) -> Result<U,E>` | non-operator fmap |

The compiler resolves the right `bind`/`fmap`/`apply` overload from the first argument's type, so `>>=`, `<$>`, and `<*>` work uniformly over both `Option<T>` and `Result<T,E>`:

```first
// Works for Option:
function validateOpt(n: Int) -> Option<Int> { return if (n > 0) { Some(n) } else { None() }; }
function computeOpt(s: String) -> Option<Int> { return parseInt(s) >>= validateOpt; }

// Works for Result — same operators, different first argument type:
function validateRes(n: Int) -> Result<Int, String> {
  return if (n > 0) { Ok(n) } else { Err("not positive") };
}
function computeRes(s: String) -> Result<Int, String> { return parseInt(s) >>= validateRes; }
```

### Sequence and traverse (Monad module)

`import * "Monad"` gives nine combinators for running a list of fallible computations and collecting results:

- **Option:** `sequenceOption`, `mapMOption`, `forMOption`, `replicateMOption`, `whenOption`, `unlessOption`
- **Result:** `sequenceResult`, `mapMResult`, `forMResult`

All are tail-recursive pure functions. `sequenceOption` and `mapMOption` short-circuit on the first `None`; `sequenceResult` and `mapMResult` short-circuit on the first `Err`.

---

## 3. The functional core / interaction shell pattern

Keep all logic in pure functions. Let the interaction own only the I/O boundary.

```first
// ── Pure core ─────────────────────────────────────────────────────────────
function parse(s: String) -> Option<Int>    { ... }
function validate(n: Int) -> Option<Int>    { return if (n > 0) { Some(n) } else { None() }; }
function transform(n: Int) -> Int           { return n * 2; }
function format(n: Int) -> String           { return "Result: " + intToString(n); }

// ── Interaction shell ─────────────────────────────────────────────────────
interaction main() -> Unit {
  let raw = readLine();
  match parse(raw) >>= validate {
    None    => println("invalid input"),
    Some(n) => println(n |> transform |> format)
  };
  return;
}
```

### Why this matters

A pure function that needs a tax rate should accept it as an argument, not fetch it from a database. This is **dependency injection**: the interaction fetches the value and passes it in; the function stays pure, testable, and verifiable.

```first
// Pure — takes all dependencies as arguments.
function calculatePrice(basePrice: Int, taxRate: Int) -> Int { ... }

// Interaction — fetches and injects.
interaction main() -> Unit {
  let taxRate = fetchTaxRate();  // interaction
  let price = calculatePrice(100, taxRate);  // pure
  println(formatPrice(price));
  return;
}
```

---

## 4. Known limitations and planned work

### `mapInteraction` / `filterInteraction`

Higher-order functions over interaction-returning callbacks require `Interaction<T>` as a first-class value. Currently not possible — use an explicit loop in the interaction instead.

> **Note — `while` is not a loop in First.** `while(cond) { ... }` parses as a function call applied to a block and executes the body exactly **once**. Use `loop { if (!cond) { break; } else {}; body }` for indefinite loops inside `interaction` bodies.

```first
// Until first-class Interaction<T> lands, write the loop explicitly:
interaction printAll(items: Array<String>) -> Unit {
  let i = 0;
  let n = arrayLength(items);
  loop {
    if (i >= n) { break; } else {};
    println(items[i]);
    i = i + 1;
  };
  return;
}
```

### Deferred execution model for IO

`readFileSafe` and friends are implemented as First interactions wrapping the raw `readFile` builtin. When `Interaction<T>` is first-class, these can be represented as deferred values that compose with `>>=` without executing immediately.

---

## 5. Roadmap

| Phase | Feature | Unlocks |
|-------|---------|---------|
| ✅ Done | `\|>`, `>>=`/`<$>`/`<*>` in pure functions, Prelude `bind`/`fmap`/`apply` for `Option` | Pure composition |
| ✅ Done | `>>` desugars to `bind(a, function(_){return b;})` — b is deferred | Correct sequencing semantics |
| ✅ Done | `bind`/`fmap`/`apply` overloads for `Result<T,E>` — `>>=` works for Result | Uniform operator syntax |
| Future | First-class `Interaction<T>` | `mapInteraction`, interaction HOFs |
| Future | Verifier support for interaction types | Formal safety proofs across the boundary |

The monad laws for `Option` and `Result` are stated in `first-mathlib/Logic/Monad.first` as axioms (pending tactic-engine support for definitional unfolding of ADT functions).

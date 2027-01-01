# Chapter 30: Specifying Functions with `@[requires]` / `@[ensures]`

First's theorem prover lets you write proofs *about* your functions. The
`@[requires]` and `@[ensures]` annotations take this one step further: they let
you attach a **specification** directly to a `function` declaration, expressing
what callers must guarantee (preconditions) and what the function guarantees
back (postconditions).

---

## The basic idea

```first
@[requires(n > 0)]
@[ensures(result > n)]
function double(n: Int) -> Int {
    return n * 2;
}
```

`@[requires(n > 0)]` — the caller must supply a positive `n`.  
`@[ensures(result > n)]` — the function promises the return value exceeds `n`.  
`result` is the reserved name for the return value inside `@[ensures]`.

---

## What the compiler does

When you annotate a function, the compiler automatically generates a companion
**proof obligation** theorem:

```first
// Auto-generated from the annotations above:
theorem double__spec(n: Int)(h_req_0: Eq(n > 0, true))
    -> Eq(double(n) > n, true)
by { sorry; }
```

The theorem:
- takes one parameter per `@[requires]` clause, named `h_req_0`, `h_req_1`, …
- returns the conjunction of all `@[ensures]` clauses (`result` replaced with
  the actual call `double(n)`)
- has a `sorry` body, so it compiles but emits a warning

```
warning: Unverified spec for 'double': implement theorem double__spec to discharge this obligation
warning: sorry: proof placeholder (goal closed without verification)
```

The binary still runs correctly — `sorry` is non-blocking by design, allowing
you to adopt specs gradually.

---

## Multiple requires and ensures

Each `@[requires]` adds a hypothesis parameter to `__spec`. Multiple
`@[ensures]` are AND-combined:

```first
@[requires(n > 0)]
@[requires(m > 0)]
@[ensures(result > 0)]
@[ensures(result > n)]
function add_and_double(n: Int, m: Int) -> Int {
    return (n + m) * 2;
}
```

Generated obligation:

```first
theorem add_and_double__spec(n: Int, m: Int)
    (h_req_0: Eq(n > 0, true))
    (h_req_1: Eq(m > 0, true))
    -> And<Eq(add_and_double(n, m) > 0, true),
           Eq(add_and_double(n, m) > n, true)>
by { sorry; }
```

---

## Discharging the obligation

Replace the generated `sorry` with a real proof by writing the theorem
yourself. The compiler finds it by name (`funcName__spec`) and uses yours
instead of the generated one:

```first
theorem double__spec(n: Int)(h: Eq(n > 0, true))
    -> Eq(double(n) > n, true)
by {
    omega;
}
```

`omega` handles linear arithmetic over `Int`, so it can prove `n * 2 > n`
given `n > 0`.

For more complex postconditions you may need `simp`, `ring`, or a manual
proof using `obtain`, `cases`, etc. (see Chapter 18).

---

## What you can write in specs

Specs are ordinary First expressions evaluated in the function's parameter
scope. Any expression that typechecks as `Bool` is valid:

```first
// Arithmetic comparisons
@[requires(n >= 0)]
@[ensures(result >= n)]

// Boolean connectives
@[requires(n > 0 && m > 0)]

// Function calls (useful for spec helpers)
@[requires(is_sorted(xs))]
@[ensures(is_sorted(result))]
```

`result` is only in scope inside `@[ensures]` — it refers to the return value
of the annotated function.

---

## Specs are non-blocking by default

A function with unverified specs (`sorry`-bodied `__spec` theorem) compiles and
runs normally. The warnings tell you exactly which obligations remain open. This
lets you:

1. Annotate functions first to document intent
2. Run and ship the code
3. Prove the obligations at your own pace

A future `--strict-specs` flag will make unverified specs a hard error for
production builds.

---

## Limitations (Phase 1)

- `@[requires]` / `@[ensures]` work only on pure `function` declarations, not
  on `interaction` declarations.
  Effect-row interactions will be covered in Chapter 31.
- The `result` keyword is only available in `@[ensures]`, not `@[requires]`.
- Recursive functions generate the same obligation; proving it may require
  induction (write the theorem manually).

---

## Full example

```first
import * "Prelude";
import * "Prop";

@[requires(n > 0)]
@[ensures(result > n)]
function double(n: Int) -> Int {
    return n * 2;
}

@[requires(n > 0)]
@[requires(m > 0)]
@[ensures(result > 0)]
function add_pos(n: Int, m: Int) -> Int {
    return n + m;
}

@[requires(n > 0)]
@[ensures(result > 0)]
@[ensures(result > n)]
function triple(n: Int) -> Int {
    return n * 3;
}

export interaction main() -> Unit {
    println("double(3)    = " + intToString(double(3)));
    println("add_pos(2,3) = " + intToString(add_pos(2, 3)));
    println("triple(4)    = " + intToString(triple(4)));
}
```

---

## Summary

| Annotation | Meaning | Scope |
|------------|---------|-------|
| `@[requires(P)]` | Caller must ensure `P` | Parameters |
| `@[ensures(Q)]` | Function guarantees `Q` | Parameters + `result` |

The generated `funcName__spec` theorem is the formal proof obligation. Replace
its `sorry` body with a real tactic proof to fully verify the function.

Next up: **Chapter 31 — Specifying Interactions** covers `@[requires]` /
`@[ensures]` on `interaction` declarations with `State<S>` effects, using
`old_state` and `state` to reason about pre- and post-conditions on mutable
state.

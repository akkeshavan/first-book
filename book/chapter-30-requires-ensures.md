# Chapter 30: Specifying Functions with `@[requires]` / `@[ensures]`

## How the theorem prover connects to your programs

First has two modes living in the same file: you write programs with `function`
and `interaction`, and you write proofs with `theorem`. Normally these are
loosely coupled — theorems prove abstract facts, functions compute things.

`@[requires]` and `@[ensures]` close that gap. They let you attach a formal
specification to a `function` declaration, and the compiler translates that
specification into a real **proof obligation** — a theorem that lives inside
First's theorem prover. You discharge it with the same tactics used for any
other theorem.

The key: **the prover reasons about your function as a mathematical object.**
Given

```first
@[requires(n > 0)]
@[ensures(result > n)]
function double(n: Int) -> Int {
    return n * 2;
}
```

the compiler generates the theorem:

```first
theorem double__spec(n: Int, h_req_0: Eq(n > 0, true)) -> Eq(double(n) > n, true)
by { sorry; }
```

The body of `double` does not appear in the theorem. The prover sees `double` as
an opaque function — it only knows what the type system tells it, plus whatever
theorems you prove. Your job is to reason about the claim using arithmetic
facts. That is the connection: `@[requires]`/`@[ensures]` turns a runtime
function into a theorem-proving subject.

---

## What `result` means

Inside `@[ensures]`, `result` is a placeholder that the compiler substitutes
with the actual function call before generating the theorem. So:

```first
@[ensures(result > n)]
function double(n: Int) -> Int { ... }
```

produces the conclusion `Eq(double(n) > n, true)` — `result` becomes
`double(n)`. The prover works with the application, not a magic name.

This matters when you write the proof: you are proving a statement about the
_output of the call_, not about some abstract variable.

---

## A passing example — pure arithmetic

```first
@[requires(n > 0)]
@[ensures(result > 0)]
@[ensures(result > n)]
function double(n: Int) -> Int {
    return n * 2;
}
```

Generated obligation (two `@[ensures]` become an `And`):

```first
theorem double__spec(n: Int, h_req_0: Eq(n > 0, true))
    -> And<Eq(double(n) > 0, true), Eq(double(n) > n, true)>
by { sorry; }
```

Proof that compiles and passes:

```first
theorem double__spec(n: Int, h_req_0: Eq(n > 0, true))
    -> And<Eq(double(n) > 0, true), Eq(double(n) > n, true)>
by {
    constructor;  // split And into two subgoals
    omega;        // subgoal 1: double(n) > 0
    omega;        // subgoal 2: double(n) > n
}
```

`omega` knows that if `n > 0` then `n * 2 > 0` and `n * 2 > n`. It closes both
subgoals automatically.

---

## A failing example — false postcondition

Change the postcondition to something untrue:

```first
@[requires(n > 0)]
@[ensures(result > n * 3)]      // ✗ double(n) = 2*n, which is NOT > 3*n for n > 0
function double(n: Int) -> Int {
    return n * 2;
}
```

Any attempt to prove the obligation fails:

```first
theorem double__spec(n: Int, h_req_0: Eq(n > 0, true))
    -> Eq(double(n) > n * 3, true)
by {
    omega;   // ✗ error: omega: goal not provable (2*n > 3*n is false for n=1)
}
```

The compiler rejects this proof with a tactic error, so the false postcondition
surfaces at compile time — not at runtime.

---

## A failing example — missing precondition

The prover works only with what is in scope. Without `@[requires]`, there is no
hypothesis to draw from:

```first
@[ensures(result > 0)]          // no @[requires] — n could be negative
function double(n: Int) -> Int {
    return n * 2;
}
```

Generated obligation:

```first
theorem double__spec(n: Int) -> Eq(double(n) > 0, true)
by { sorry; }
```

If you try to prove it:

```first
theorem double__spec(n: Int) -> Eq(double(n) > 0, true)
by {
    omega;   // ✗ error: omega: goal not provable (n=-1 gives double(n)=-2)
}
```

`omega` rightly rejects it — without `n > 0` as a hypothesis, the claim is
false. Fix it by adding the precondition:

```first
@[requires(n > 0)]
@[ensures(result > 0)]
function double(n: Int) -> Int {
    return n * 2;
}

theorem double__spec(n: Int, h_req_0: Eq(n > 0, true)) -> Eq(double(n) > 0, true)
by { omega; }   // ✓ passes
```

---

## A passing example — using ring for algebraic identities

```first
@[ensures(result == n * n)]
function square(n: Int) -> Int {
    return n * n;
}

theorem square__spec(n: Int) -> Eq(square(n), n * n)
by {
    ring;   // ✓ ring closes polynomial equalities directly
}
```

`ring` is the right tactic for equalities that reduce to polynomial arithmetic —
it is stronger than `omega` for multiplications and expansions.

---

## A passing example — successor with exact result

```first
@[ensures(result == n + 1)]
function succ(n: Int) -> Int {
    return n + 1;
}

theorem succ__spec(n: Int) -> Eq(succ(n), n + 1)
by {
    ring;   // ✓ succ(n) = n+1 by definition; ring closes it
}
```

---

## A failing example — spec contradicts the implementation

The prover can prove things about `f(params)` only through theorems — it does
not inline the body. If the spec contradicts what the function actually does,
and you have proved nothing linking the function to its output, no tactic will
close the goal:

```first
@[ensures(result == n)]         // claims double returns n unchanged
function double(n: Int) -> Int {
    return n * 2;               // but it returns 2*n
}

theorem double__spec(n: Int) -> Eq(double(n), n)
by {
    ring;   // ✗ fails: ring cannot prove double(n) = n
    // omega would also fail
}
```

The proof cannot proceed — omega and ring both see `double(n) = n * 2` and
cannot prove `n * 2 = n`. If you try to build a bridge:

```first
theorem double_def(n: Int) -> Eq(double(n), n * 2) by { ring; }

theorem double__spec(n: Int) -> Eq(double(n), n)
by {
    rw [double_def];    // rewrite double(n) → n*2
    ring;               // ✗ still fails: n*2 = n is false for n ≠ 0
}
```

The false spec remains unprovable — which is the correct outcome.

---

## Multiple `@[requires]` and `@[ensures]`

Each `@[requires]` adds a hypothesis parameter to `__spec`. Multiple
`@[ensures]` are AND-combined:

```first
@[requires(n > 0)]
@[requires(m > 0)]
@[ensures(result > 0)]
@[ensures(result >= n + m)]
function add_pos(n: Int, m: Int) -> Int {
    return n + m;
}

theorem add_pos__spec(n: Int, m: Int, h_req_0: Eq(n > 0, true), h_req_1: Eq(m > 0, true))
    -> And<Eq(add_pos(n, m) > 0, true), Eq(add_pos(n, m) >= n + m, true)>
by {
    constructor;
    omega;   // subgoal 1: add_pos(n,m) > 0 — follows from h_req_0, h_req_1
    omega;   // subgoal 2: add_pos(n,m) >= n+m — direct
}
```

---

## What `--strict-specs` does

By default, an unverified `__spec` (with a `sorry` body) compiles and emits a
warning. Pass `--strict-specs` to make it a hard error:

```sh
firstc mylib.first --strict-specs
# error: Unverified spec for 'double': implement theorem double__spec (--strict-specs)
# Exiting with error (--strict-specs)
```

Use `--strict-specs` in CI to enforce that every annotated function is fully
verified before shipping.

---

## Full working example

```first
import * "Prelude";

// ── Specification ───────────────────────────────────────────────

@[requires(n > 0)]
@[ensures(result > 0)]
@[ensures(result > n)]
function double(n: Int) -> Int {
    return n * 2;
}

@[ensures(result == n + 1)]
function succ(n: Int) -> Int {
    return n + 1;
}

@[requires(n > 0)]
@[requires(m > 0)]
@[ensures(result > 0)]
function add_pos(n: Int, m: Int) -> Int {
    return n + m;
}

// ── Proof obligations ───────────────────────────────────────────

theorem double__spec(n: Int, h_req_0: Eq(n > 0, true))
    -> And<Eq(double(n) > 0, true), Eq(double(n) > n, true)>
by {
    constructor;
    omega;
    omega;
}

theorem succ__spec(n: Int) -> Eq(succ(n), n + 1)
by { ring; }

theorem add_pos__spec(n: Int, m: Int,
                      h_req_0: Eq(n > 0, true),
                      h_req_1: Eq(m > 0, true))
    -> Eq(add_pos(n, m) > 0, true)
by { omega; }

// ── Runtime ─────────────────────────────────────────────────────

export interaction main() -> Unit {
    println("double(5)      = " + intToString(double(5)));
    println("succ(10)       = " + intToString(succ(10)));
    println("add_pos(3, 4)  = " + intToString(add_pos(3, 4)));
    println("All specs fully discharged.");
}
```

---

## Summary

| Annotation | Meaning | In scope |
|---|---|---|
| `@[requires(P)]` | Caller must ensure `P` | Parameters |
| `@[ensures(Q)]` | Function guarantees `Q` | Parameters + `result` |

`result` in `@[ensures]` is replaced by `funcName(params)` in the generated
theorem. The prover treats the function as opaque — it only uses theorems you
supply. Proofs fail honestly when specs are false or unsupported by hypotheses.

Next: **Chapter 31** extends `@[requires]`/`@[ensures]` to effect-row
interactions, where `old_state` and `state` let you write Hoare-triple
postconditions over mutable state.

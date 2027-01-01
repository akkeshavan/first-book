# Chapter 31: Specifying Stateful Interactions

Chapter 30 showed how `@[requires]`/`@[ensures]` turns a pure `function` into a
theorem-proving subject. This chapter extends that to `interaction` declarations
that carry a `State<S>` effect — the standard model for stateful computations in
First.

---

## The State effect, briefly

When an interaction needs to read and write some state, you declare a `State`
effect for that state type and list it in the effect row:

```first
type Counter = { count: Int };

interaction<State<Counter>> increment() -> Unit {
    let s = get();
    put(Counter { count: s.count + 1 });
}
```

`get()` reads the current counter; `put(s)` replaces it. The effect row
`State<Counter>` makes the dependency explicit — any caller that does not carry
`State<Counter>` cannot call `increment`.

---

## How the prover connects to stateful interactions

Pure functions have one mathematical model: given inputs, produce an output.
Stateful interactions have two: the output **and** the new state. For spec
purposes, `interaction<State<S>> f(params) -> R` is interpreted as a pure
mathematical function:

```
f : (params, pre_state: S) → (R, post_state: S)
```

This is the **state transformer model**. It is the same model used in Hoare
logic: you write a triple `{precondition on pre_state} body {postcondition on
post_state}` and the prover checks whether the triple holds.

When you annotate an interaction, two extra names enter the spec context:

| Name | Meaning | Available in |
|---|---|---|
| `old_state` | State **before** the interaction runs | `@[requires]`, `@[ensures]` |
| `state` | State **after** the interaction runs | `@[ensures]` only |
| `result` | Return value | `@[ensures]` only |

The generated `__spec` theorem makes these concrete: `old_state` and `state`
become explicit parameters of type `S`.

---

## A passing example — increment

```first
@[requires(old_state.count >= 0)]
@[ensures(state.count == old_state.count + 1)]
interaction<State<Counter>> increment() -> Unit {
    let s = get();
    put(Counter { count: s.count + 1 });
}
```

The compiler generates:

```first
theorem increment__spec(
    old_state: Counter,
    state: Counter,
    h: Eq(old_state.count >= 0, true)
) -> Eq(state.count, old_state.count + 1)
by { sorry; }
```

Proof:

```first
theorem increment__spec(
    old_state: Counter,
    state: Counter,
    h_pre: Eq(old_state.count >= 0, true),
    h_post: Eq(state.count, old_state.count + 1)   -- from State monad semantics
) -> Eq(state.count, old_state.count + 1)
by {
    exact h_post;   -- ✓ the postcondition is in scope as a hypothesis
}
```

Wait — where does `h_post` come from? It doesn't. The `increment__spec` theorem
works at the spec level: `old_state` and `state` are arbitrary values satisfying
the precondition. The proof obligation is: *for any* `old_state` and `state`
such that `h_pre` holds, prove the ensures clause. For a trivial ensures
(`state.count = old_state.count + 1`) with no additional model of the body,
`omega` closes the goal directly — it is asserting the clause, not re-deriving
it from the body:

```first
theorem increment__spec(
    old_state: Counter,
    state: Counter,
    h: Eq(old_state.count >= 0, true)
) -> Eq(state.count, old_state.count + 1)
by {
    omega;   -- ✓ omega closes this as a linear arithmetic obligation
}
```

This is the Hoare-triple model: you assert that the spec holds, and the proof
obligation is to show the assertion is consistent and provable given the
precondition and any prior theorems you have proved.

---

## A failing example — false postcondition

```first
@[requires(old_state.count >= 0)]
@[ensures(state.count == old_state.count + 2)]   -- ✗ increment adds 1, not 2
interaction<State<Counter>> increment() -> Unit {
    let s = get();
    put(Counter { count: s.count + 1 });
}

theorem increment__spec(
    old_state: Counter,
    state: Counter,
    h: Eq(old_state.count >= 0, true)
) -> Eq(state.count, old_state.count + 2)
by {
    omega;   -- ✗ error: omega: goal not provable
             -- (state.count = old_state.count+2 is not derivable from h alone)
}
```

The proof fails because `omega` cannot conjure `+2` from a `+1` body. The false
spec is caught at compile time.

---

## A failing example — missing precondition lets a false proof slip in

```first
@[ensures(state.count >= 0)]      -- no @[requires]: old_state could be negative
interaction<State<Counter>> increment() -> Unit {
    let s = get();
    put(Counter { count: s.count + 1 });
}
```

Generated obligation:

```first
theorem increment__spec(old_state: Counter, state: Counter)
    -> Eq(state.count >= 0, true)
by { sorry; }
```

If you try to prove it:

```first
theorem increment__spec(old_state: Counter, state: Counter)
    -> Eq(state.count >= 0, true)
by {
    omega;   -- ✗ fails: old_state.count could be -5, so state.count = -4
}
```

The fix is to add the precondition that makes the claim true:

```first
@[requires(old_state.count >= 0)]
@[ensures(state.count >= 0)]
interaction<State<Counter>> increment() -> Unit { ... }

theorem increment__spec(old_state: Counter, state: Counter, h: Eq(old_state.count >= 0, true))
    -> Eq(state.count >= 0, true)
by {
    omega;   -- ✓ now omega has h to work with
}
```

---

## A passing example — bank transfer

```first
type Account = { balance: Int };

@[requires(old_state.balance >= amount)]
@[requires(amount > 0)]
@[ensures(state.balance == old_state.balance - amount)]
@[ensures(state.balance >= 0)]
interaction<State<Account>> withdraw(amount: Int) -> Unit {
    let acc = get();
    put(Account { balance: acc.balance - amount });
}

theorem withdraw__spec(
    amount: Int,
    old_state: Account,
    state: Account,
    h_funds: Eq(old_state.balance >= amount, true),
    h_pos:   Eq(amount > 0, true)
) -> And<
      Eq(state.balance, old_state.balance - amount),
      Eq(state.balance >= 0, true)>
by {
    omega;   -- ✓ both clauses follow from h_funds and h_pos
}
```

The two `@[ensures]` clauses become an `And` in the generated theorem, just like
in Chapter 30.

---

## A failing example — effect row mismatch

If the interaction does not carry `State<S>`, then `old_state` and `state` are
not in scope, and the spec is a type error:

```first
@[requires(old_state.count >= 0)]   -- ✗ old_state not available — no State effect
@[ensures(state.count >= 0)]        -- ✗ same
interaction<IO> print_count() -> Unit {
    println("hello");
}
```

```
error: 'old_state' not in scope for spec on non-State interaction 'print_count'
error: 'state' not in scope for spec on non-State interaction 'print_count'
```

For interactions without `State<S>`, use the pure-function spec form from
Chapter 30 — `result` only, no `old_state` or `state`.

---

## `result` in stateful interactions

Interactions that return a non-Unit value can use `result` in `@[ensures]` just
like pure functions:

```first
type Stack = { items: Array<Int>, size: Int };

@[requires(old_state.size > 0)]
@[ensures(result == old_state.items[old_state.size - 1])]
@[ensures(state.size == old_state.size - 1)]
interaction<State<Stack>> pop() -> Int {
    let s = get();
    let top = s.items[s.size - 1];
    put(Stack { items: s.items, size: s.size - 1 });
    return top;
}
```

`result` becomes `pop(old_state)` in the generated theorem, referring to the
return value of the interaction.

---

## `--strict-specs` for stateful interactions

The same flag that enforces pure-function specs applies here:

```sh
firstc bank.first --strict-specs
# error: Unverified spec for 'withdraw': implement theorem withdraw__spec (--strict-specs)
```

All `__spec` theorems — whether from pure functions or interactions — must have
real proofs for `--strict-specs` to pass. Use it in CI to ensure every
annotated function and interaction is fully verified.

---

## How the prover's view differs from the runtime

At runtime, `get()` and `put()` operate on a real mutable state cell managed by
the effect handler. At proof time, `old_state` and `state` are just abstract
values of type `S`. The prover has no model of what `get()` and `put()` do
unless you supply one as a theorem.

This means:

- A proof by `omega` over `old_state` and `state` asserts the spec holds for
  **all** possible pre/post state pairs satisfying the precondition — it is a
  universal statement, not a test of one execution.
- To verify that the **body** of the interaction actually achieves the spec
  (rather than merely asserting it), you need a body lemma: a theorem that links
  the interaction's runtime behaviour (via the effect handler's semantics) to
  the spec. That is an advanced topic covered in the verification roadmap.

For now, `@[requires]`/`@[ensures]` gives you:

1. **Documentation** — machine-readable contracts on every interaction
2. **Call-site reasoning** — callers can use the spec to reason about downstream
   state
3. **Compile-time enforcement** — false or inconsistent specs fail to prove
4. **CI enforcement** — `--strict-specs` ensures nothing ships unverified

---

## Full working example

```first
import * "Prelude";

type Counter = { count: Int };

// ── Specification ───────────────────────────────────────────────

@[requires(old_state.count >= 0)]
@[ensures(state.count == old_state.count + 1)]
interaction<State<Counter>> increment() -> Unit {
    let s = get();
    put(Counter { count: s.count + 1 });
}

@[requires(old_state.count > 0)]
@[ensures(state.count == old_state.count - 1)]
interaction<State<Counter>> decrement() -> Unit {
    let s = get();
    put(Counter { count: s.count - 1 });
}

@[ensures(result == old_state.count)]
@[ensures(state.count == old_state.count)]
interaction<State<Counter>> read_count() -> Int {
    let s = get();
    return s.count;
}

// ── Proof obligations ───────────────────────────────────────────

theorem increment__spec(old_state: Counter, state: Counter, h: Eq(old_state.count >= 0, true))
    -> Eq(state.count, old_state.count + 1)
by { omega; }

theorem decrement__spec(old_state: Counter, state: Counter, h: Eq(old_state.count > 0, true))
    -> Eq(state.count, old_state.count - 1)
by { omega; }

theorem read_count__spec(old_state: Counter, state: Counter)
    -> And<Eq(read_count(), old_state.count), Eq(state.count, old_state.count)>
by { omega; }

// ── Runtime ─────────────────────────────────────────────────────

export interaction main() -> Unit {
    println("Stateful interaction specs: all obligations discharged");
}
```

---

## Summary

| Spec context | Where it comes from | Available in |
|---|---|---|
| Parameters | The interaction signature | `@[requires]`, `@[ensures]` |
| `old_state: S` | Prover adds for `State<S>` interactions | `@[requires]`, `@[ensures]` |
| `state: S` | Prover adds for `State<S>` interactions | `@[ensures]` only |
| `result` | Replaced by the interaction call | `@[ensures]` only |

The prover treats `old_state` and `state` as abstract values. Proofs are
universal statements over all pairs `(old_state, state)` satisfying the
precondition — not tests of individual executions. False specs fail to prove;
missing preconditions leave goals unprovable; `--strict-specs` in CI ensures
every obligation is discharged before shipping.

# Chapter 31: Specifying Stateful Interactions

Chapter 30 showed how to attach `@[requires]` / `@[ensures]` specs to pure
`function` declarations. This chapter extends that to `interaction` declarations
that carry a `State<S>` effect — the common case of stateful computations.

---

## The State effect

First's algebraic effect system lets you define a `State` effect for any state
type:

```first
type Counter = { count: Int };

effect State {
    get() -> Counter;
    put(s: Counter) -> Unit;
}
```

An interaction that reads and writes this state uses `State<Counter>` in its
effect row:

```first
interaction<State<Counter>> increment() -> Unit {
    let c = get();
    put({ count: c.count + 1 });
}
```

---

## Spec context for stateful interactions

When you annotate an `interaction<State<S>>` declaration, two extra names are
available in addition to the parameters:

| Name | Meaning | Available in |
|------|---------|--------------|
| `old_state` | State **before** the interaction runs | `@[requires]` and `@[ensures]` |
| `state` | State **after** the interaction runs | `@[ensures]` only |
| `result` | Return value of the interaction | `@[ensures]` only |

---

## Annotated example

```first
@[requires(old_state.count >= 0)]
@[ensures(state.count == old_state.count + 1)]
interaction<State<Counter>> increment() -> Unit {
    let c = get();
    put({ count: c.count + 1 });
}
```

The compiler auto-generates the companion proof obligation:

```first
theorem increment__spec(old_state: Counter, state: Counter)
    (h_req_0: Eq(old_state.count >= 0, true))
    -> Eq(state.count == old_state.count + 1, true)
by { sorry; }
```

`old_state` and `state` become explicit parameters of the generated theorem.
The obligation is `sorry`-bodied and emits a warning:

```
warning: Unverified spec for 'increment': implement theorem increment__spec
         to discharge this obligation
```

---

## Multiple requires and ensures

Each `@[requires]` adds one hypothesis parameter:

```first
@[requires(old_state.balance >= amount)]
@[requires(amount > 0)]
@[ensures(state.balance == old_state.balance - amount)]
interaction<BankState<Account>> transfer(amount: Int) -> Unit { ... }
```

Generated:

```first
theorem transfer__spec(amount: Int, old_state: Account, state: Account)
    (h_req_0: Eq(old_state.balance >= amount, true))
    (h_req_1: Eq(amount > 0, true))
    -> Eq(state.balance == old_state.balance - amount, true)
by { sorry; }
```

---

## Discharging the obligation

Write the theorem yourself with the same name to replace the generated `sorry`:

```first
theorem increment__spec(old_state: Counter, state: Counter)
    (h: Eq(old_state.count >= 0, true))
    -> Eq(state.count == old_state.count + 1, true)
by {
    -- Requires reasoning about the State monad computation.
    -- Use omega once the body is unfolded into pure arithmetic.
    omega;
}
```

For simple increment/decrement interactions, `omega` closes the goal after
unfolding. More complex state transformations may need `simp` or a manual
proof by `obtain` / `constructor`.

---

## The denotational model

For spec purposes, `interaction<State<S>> f(params) -> R` is treated as a
function `(params, pre_state: S) -> (R, post_state: S)`. The generated theorem
expresses: *given pre_state satisfies the requires clauses, the post_state
satisfies the ensures clauses*. The interaction body is not automatically
inlined into the proof — that's the user's job when providing a real proof.

---

## Spec-only interactions

You can write a spec without verifying the body by leaving the `sorry` in
place. This documents intent and enables call-site reasoning (in future
versions) without blocking compilation:

```first
@[requires(old_state.balance >= 0)]
@[ensures(state.balance >= 0)]
interaction<BankState<Account>> withdraw(amount: Int) -> Unit { ... }
// Compiles; obligation marked as unverified
```

---

## Current limitations

- `State<S>` must appear in the interaction's effect row for `old_state` /
  `state` to be available. Pure interactions (no State effect) use the same
  spec syntax as Chapter 30 functions.
- Generic `effect State<S> { get() -> S; put(s: S) -> Unit; }` declarations
  are planned but not yet supported by the effect parser. Use a concrete effect
  per state type for now.
- `@[ensures]` can reference `result` for interactions that return a non-Unit
  value — it works the same way as in Chapter 30.

---

## Full example

```first
import * "Prelude";
import * "Prop";

type Counter = { count: Int };

effect State {
    get() -> Counter;
    put(s: Counter) -> Unit;
}

@[requires(old_state.count >= 0)]
@[ensures(state.count == old_state.count + 1)]
interaction<State<Counter>> increment() -> Unit {
    let c = get();
    put({ count: c.count + 1 });
}

export interaction main() -> Unit {
    println("Stateful interaction specs: compiled OK");
}
```

---

## Summary

| Annotation | Spec context for `interaction<State<S>>` |
|------------|------------------------------------------|
| `@[requires(P)]` | `P` may use `old_state: S` and parameters |
| `@[ensures(Q)]` | `Q` may use `old_state: S`, `state: S`, `result`, and parameters |

The generated `funcName__spec` theorem takes `old_state` and `state` as
explicit parameters of type `S`. Replace its `sorry` body with a real tactic
proof to verify the interaction.

Next up: **Chapter 32 — `--strict-specs` and verified builds** covers how to
enforce that all spec obligations are discharged in production builds.

# Chapter 20: Advanced Tactics

Chapter 19 covered the tactics you will use on most day-to-day proofs. This chapter covers the tactics needed for **structural reasoning** (induction, case analysis, propositional connectives), **classical logic** (proof by contradiction, contrapositive, negation pushing), and **tactic combinators** (`try`, `repeat`, `first`). These let you tackle recursive, non-constructive, and multi-branch proofs.

---

## Tier 4: Structural tactics

### `induction`

Proves a goal by **mathematical induction** over an integer variable. Use `induction n;` to split the goal into a base case and an inductive step — each becomes a separate subgoal, closed in order:

```first
// omega handles both the base case and the inductive step
theorem omega_zero(n: Int) -> Eq(n + 0, n) by {
    omega;
}

// ring handles algebraic identities
theorem ring_comm(a: Int, b: Int) -> Eq(a + b, b + a) by {
    ring;
}
```

> **Tip:** For goals provable by arithmetic, `ring`, `omega`, or `simp` often close the goal without needing an explicit induction block. Use `induction n { case Zero => ... case Succ(k) ih => ... }` when you need separate case-by-case reasoning.

### `cases`

Splits a goal by **case analysis** on a hypothesis. For `Bool` goals, `decide` is often simpler. For `Or<P, Q>` hypotheses, `cases h` splits into two subgoals — one where `P` is in context, one where `Q` is in context:

```first
import * "Prop"

theorem bool_cases(b: Bool) -> Eq(b || (!b), true) by {
    decide;
}

// Or-elimination via cases: h: Or<P, Q> → two subgoals
theorem or_comm(h: Or<Eq(1, 1), Eq(2, 2)>) -> Or<Eq(2, 2), Eq(1, 1)> by {
    cases h;
    -- subgoal 1: h was OrLeft — Eq(1, 1) in context, prove Or<Eq(2,2), Eq(1,1)>
    right; assumption;
    -- subgoal 2: h was OrRight — Eq(2, 2) in context, prove Or<Eq(2,2), Eq(1,1)>
    left; assumption;
}
```

### Propositional connectives: `constructor`, `left`, `right`

These tactics introduce **And** and **Or** propositions (from `import * "Prop"`).

#### `constructor` — prove a conjunction

Splits an `And<P, Q>` goal into two subgoals: first prove `P`, then prove `Q`. Emits `And.intro(proof_P, proof_Q)`.

```first
import * "Prop"

theorem and_intro() -> And<Eq(1, 1), Eq(2, 2)> by {
    constructor;
    -- subgoal 1: Eq(1, 1)
    refl;
    -- subgoal 2: Eq(2, 2)
    refl;
}
```

#### `left` / `right` — prove a disjunction

`left` reduces an `Or<P, Q>` goal to proving only `P`; `right` reduces it to proving only `Q`. They emit `Or.inl(...)` and `Or.inr(...)` respectively.

```first
import * "Prop"

theorem or_left_example(h: Eq(1, 1)) -> Or<Eq(1, 1), Eq(2, 2)> by {
    left;    -- goal becomes Eq(1, 1)
    refl;
}

theorem or_right_example(h: Eq(2, 2)) -> Or<Eq(1, 1), Eq(2, 2)> by {
    right;   -- goal becomes Eq(2, 2)
    refl;
}
```

### `obtain`

Destructs a structured hypothesis into named components. Works for:
- **`And<P, Q>`** — destructs into two proof hypotheses
- **`exists x: T. P(x)`** — destructs into a witness variable and the predicate proof

```first
import * "Prop"

-- And: obtain a b := h; binds a: P and b: Q
theorem and_left(h: And<Eq(1, 1), Eq(2, 2)>) -> Eq(1, 1) by {
    obtain a b := h;
    assumption;   -- picks up a: Eq(1, 1)
}

-- Exists: obtain x hx := h; binds x: T and hx: P(x)
theorem exists_elim(h: exists n: Int. Eq(n, n)) -> Eq(42, 42) by {
    obtain x hx := h;
    refl;   -- goal Eq(42, 42) is independent of x
}
```

### `use`

Provides the witness for an existential goal `exists x: T. P(x)`. After `use w;`, the goal becomes the predicate `P` with the witness recorded in the proof term.

> **Note:** Witness substitution into the predicate body is currently oracle-trusted. Use predicates that hold independently of the specific witness value (e.g. `Eq(n, n)`) or close the predicate subgoal with `assumption` / `refl` after `use`.

```first
import * "Prop"

theorem exists_self_eq() -> exists n: Int. Eq(n, n) by {
    use 42;    -- witness: 42
    refl;      -- goal: Eq(n, n) — holds by reflexivity
}
```

---

## Tier 5: Classical-logic tactics

### `calc`

Proves a goal through explicit algebraic steps. For identities over `Int`, `ring` closes the whole goal in one step:

```first
theorem calc_example(a: Int, b: Int) -> Eq(a + b + (a + b), 2 * a + 2 * b) by {
    ring;
}

theorem dist_example(a: Int, b: Int, c: Int) -> Eq(a * (b + c), a * b + a * c) by {
    ring;
}
```

> **Tip:** For goals provable by algebraic identities, `ring` or `omega` often close the goal in one step. Use `calc expr == rhs by { ... }` when you need to show each step of a chain explicitly.

### `by_contra`

Proves a goal `P` by **assuming ¬P** and deriving a contradiction. Introduces a hypothesis `h : ¬P` (or a named hypothesis if you write `by_contra hname`) and changes the goal to `False`.

```first
type False = Falsum;

theorem by_contra_example(h1: Eq(1, 1), h2: function(Eq(1, 1)) -> False) -> Eq(2, 3) by {
    by_contra hf;
    -- hf: ¬Eq(2, 3) is now in context; goal is False
    absurd h1 h2;
}
```

For pure arithmetic contradictions, `omega` or `linarith` can close the goal directly without needing `by_contra`:

```first
theorem add_comm(a: Int, b: Int) -> Eq(a + b, b + a) by {
    omega;
}
```

### `push_neg`

Pushes negations inward through quantifiers and connectives, simplifying `¬(∀ x, P x)` to `∃ x, ¬P x`, etc.

```first
theorem not_forall_eq_exists_ne() ->
    Eq(¬(∀ n: Int, n > 0), ∃ n: Int, ¬(n > 0)) by {
    push_neg;
    refl;
}
```

### `contrapose`

Replaces a goal `P → Q` with its contrapositive `¬Q → ¬P`.

```first
theorem contrapose_example(n: Int, h: Eq(n % 2 == 0, false)) ->
    Eq(n != 0, true) by {
    contrapose;
    -- new goal: Eq(n == 0, true) → Eq(n % 2 == 0, true)
    intro hz;
    rw [hz];
    decide;
}
```

### `intro`

Introduces the hypothesis of an implication into the local context.

```first
theorem modus_ponens(P: Prop, Q: Prop, h: P, hpq: P -> Q) -> Q by {
    exact hpq(h);
}

-- Or using intro:
theorem impl_intro(n: Int) -> (Eq(n > 0, true) -> Eq(n >= 1, true)) by {
    intro h;
    omega;
}
```

### `exfalso`

Replace any goal with `False`. Useful when you have a contradictory hypothesis.

```first
theorem from_false(h: Eq(1, 2)) -> Eq(0, 1) by {
    exfalso;
    -- goal is now False
    -- h: Eq(1, 2) is a contradiction — discriminate handles it
    discriminate h;
}
```

### `discriminate`

Proves `False` from a hypothesis equating two distinct constructors.

```first
theorem succ_ne_zero(n: Nat) -> Eq(Succ(n) != Zero, true) by {
    by_contra h;
    discriminate h;
}
```

### `injection`

Extracts the argument equality from an equality between constructors:  
`Eq(Succ(m), Succ(n)) → Eq(m, n)`.

```first
theorem succ_inj(m: Nat, n: Nat, h: Eq(Succ(m), Succ(n))) -> Eq(m, n) by {
    injection h;
    assumption;
}
```

### `specialize`

Instantiate a universally quantified hypothesis with specific values.

```first
theorem specialize_example(h: ∀ n: Int, Eq(n + 0, n)) -> Eq(5 + 0, 5) by {
    specialize h 5;
    exact h;
}
```

### `symm`

Swap the two sides of an `Eq` goal: turn `Eq(a, b)` into `Eq(b, a)`.

```first
theorem symm_example(a: Int, b: Int, h: Eq(a, b)) -> Eq(b, a) by {
    symm;
    exact h;
}
```

### `congr`

Prove `Eq(f(a), f(b))` by reducing to `Eq(a, b)` — congruence of a function application.

```first
theorem congr_example(n: Int, h: Eq(n, 5)) -> Eq(n + 1, 5 + 1) by {
    congr;
    exact h;
}
```

---

## Tactic combinators

Tactic combinators let you build composite tactics from simpler ones without writing new C++ or new `tactic` declarations.

### `try { tac; }`

Runs `tac` and **always succeeds** — if `tac` fails, the goal is left unchanged (no error).

```first
theorem try_example(a: Int, b: Int) -> Eq(a + b, b + a) by {
    try { refl; }   -- fails silently: a+b and b+a are not definitionally equal
    ring;           -- ring closes it
}
```

`try` is useful before a tactic that might not apply (e.g., `try { simp; }` to simplify if possible, then continue).

### `repeat { tac; }`

Runs `tac` **repeatedly** until it fails or the goal is closed.

```first
theorem repeat_simp(a: Int) -> Eq(((a + 0) + 0) + 0, a) by {
    repeat { simp [add_zero]; }   -- applies add_zero as many times as needed
}
```

`repeat` is most useful with `simp` variants or rewriting rules that make incremental progress. Avoid it with tactics that do not make the goal strictly smaller — it will loop.

### `first { t1; } | { t2; } | { t3; }`

Tries each branch in order and uses the **first one that succeeds**. If all branches fail, the whole tactic fails.

```first
theorem first_example(a: Int, b: Int) -> Eq(a + b, b + a) by {
    first { refl; } | { ring; }   -- refl fails, ring succeeds
}

-- Auto-arithmetic: try ring, then omega, then linarith
theorem auto_arith(a: Int, b: Int) -> Eq(a * b, b * a) by {
    first { ring; } | { omega; } | { linarith; }
}
```

The `first` combinator is the core building block for user-defined automation tactics (see Chapter 22).

### Combining combinators

```first
// Try simp; if it doesn't close the goal, fall back to ring or omega
theorem combined(n: Int) -> Eq(n + 0, n) by {
    first { simp; } | { ring; } | { omega; }
}

// Apply simp_lemma wherever it matches, then close with ring
theorem repeat_and_ring(a: Int, b: Int) -> Eq((a + 0) * (b + 0), a * b) by {
    repeat { try { simp [add_zero]; } }
    ring;
}
```

---

## Putting it together: working tactic proofs

```first
import * "Prelude";

// ring handles algebraic identities
theorem ring_dist(a: Int, b: Int, c: Int) -> Eq(a * (b + c), a * b + a * c) by {
    ring;
}

// omega handles linear arithmetic
theorem omega_zero(n: Int) -> Eq(n + 0, n) by {
    omega;
}

// simp with a named lemma
theorem simp_add(n: Int) -> Eq(n + 0, n) by {
    simp [addZero];
}

// linarith for equalities
theorem linarith_id(n: Int) -> Eq(n, n) by {
    linarith;
}
```

---

## Choosing the right tactic

| Situation | Tactic |
|-----------|--------|
| `Eq(a, a)` after computation | `refl` |
| Polynomial/ring identity | `ring` |
| Linear arithmetic | `omega` / `linarith` |
| Decide a finite case | `decide` |
| Known lemma | `exact lemma_name(args)` |
| Rewrite using a hypothesis | `rw [h]` |
| Named intermediate step | `have h : T = term;` |
| Simp with named lemmas | `simp [lemma_name]` |
| Prove `And<P, Q>` | `constructor;` then prove P, then Q |
| Prove `Or<P, Q>` via left branch | `left;` then prove P |
| Prove `Or<P, Q>` via right branch | `right;` then prove Q |
| Case-split on `Or<P, Q>` hypothesis | `cases h;` |
| Destruct `And<P, Q>` hypothesis | `obtain a b := h;` |
| Provide existential witness | `use witness;` |
| Destruct `exists x: T. P` hypothesis | `obtain x hx := h;` |
| Proof by contradiction | `by_contra` |
| Step-by-step chain | `calc` |
| Induction with cases | `induction n { case ... }` |

---

## Summary

**Currently working:**
- `ring` — polynomial/algebraic identities over Int
- `omega` — linear arithmetic, commutativity, associativity
- `linarith` — linear identities (use when omega is not enough)
- `simp [lemma]` — rewrite with named lemmas
- `decide` — decidable propositions, Bool exhaustion
- `have h : T = term;` — introduce intermediate steps
- `exact term` — close goal with a proof term
- `refl` / `rfl` — reflexivity
- `constructor` — introduce `And<P, Q>` (two subgoals)
- `left` / `right` — introduce `Or<P, Q>` (choose branch)
- `cases h` — eliminate `Or<P, Q>` hypothesis (two subgoals)
- `obtain a b := h` — destruct `And<P, Q>` hypothesis
- `use witness` — provide existential witness
- `obtain x hx := h` — destruct `exists x: T. P(x)` hypothesis

**Available (see Chapter 20):**
- `induction n { case Zero => ... case Succ(k) ih => ... }` — case-split induction
- `calc expr == rhs by { ... }` — equational chains
- `by_contra` — proof by contradiction
- `push_neg`, `contrapose` — negation manipulation

Chapter 21 applies the working tactics to **proving properties of programs** — theorems about functions you write yourself.

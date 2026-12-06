# Chapter 13: Refinement Types

A **refinement type** is a type with an attached predicate: `{{ x: T where predicate(x) }}`. Only values satisfying the predicate inhabit the type. First checks these predicates at **compile time** where possible, and injects runtime checks at system boundaries (function calls, return values) where compile-time verification isn't feasible.

Refinement types give you guarantees like "this function only accepts positive integers" or "this index is always in bounds" without needing `Option<T>` wrappers or defensive runtime checks scattered through your code.

---

## Basic syntax

```first
// A non-negative integer
type NonNeg = {{ n: Int where n >= 0 }};

// A positive integer
type PositiveInt = {{ x: Int where x > 0 }};

// A bounded index (must be in [0, 100))
type BoundedIdx = {{ i: Int where i >= 0 && i < 100 }};
```

---

## Refinements on function arguments

```first
// safeDivide only accepts positive divisors
function safeDivide(a: Int, b: {{ x: Int where x > 0 }}) -> Int {
    return a / b;
}

safeDivide(10, 2);    // OK: 2 > 0 — checked at compile time
safeDivide(10, 0);    // ERROR: refinement violated: 0 is not > 0
```

The error appears at the **call site**, not inside the function. The function body can assume `b > 0` without any runtime check.

---

## Refinements on return types

```first
function abs(x: Int) -> {{ n: Int where n >= 0 }} {
    return if (x >= 0) { x } else { -x };
}

let n: {{ n: Int where n >= 0 }} = abs(-5);   // n = 5, guaranteed non-negative
```

The compiler verifies the return value satisfies the refinement. Callers receive a type that carries the guarantee.

---

## NonNeg — the most common refinement

`NonNeg` (non-negative integers) is a user-defined alias for `{{ n: Int where n >= 0 }}`:

```first
type NonNeg = {{ n: Int where n >= 0 }};

function factorial(n: NonNeg) -> Int {
    return if (n == 0) { 1 } else { n * factorial(n - 1) };
}

factorial(5);    // 120
factorial(-1);   // ERROR: refinement violated at call site
```

---

## Refinements and dependent types

Refinements and dependent types work together. `Fin<n>` from Chapter 12 is essentially:

```first
// Fin<n> is structurally: {{ i: Int where i >= 0 && i < n }}
```

Using `Fin<n>` as an index into `Vec<T, n>` gives you:
- **Dependent types** guarantee the Vec has exactly n elements
- **Refinement types** guarantee the index is in `[0, n)`
- Together: compile-time proof that array access is always safe

---

## Subtyping with refinements

Refinement types form a natural subtype hierarchy:

```first
// {{ n: Int where n > 0 }}  is a subtype of  {{ n: Int where n >= 0 }}
// Because every n > 0 is also n >= 0

function takesNonNeg(n: {{ n: Int where n >= 0 }}) -> Int { return n; }

let pos: {{ n: Int where n > 0 }} = 5;
takesNonNeg(pos);   // OK: Int > 0 is a subtype of Int >= 0
```

The compiler inserts a subtype coercion automatically; you don't need explicit casts.

---

## Float refinements

> **Note:** Refinements on `Float` values are not yet fully supported by the compiler. For arithmetic safety constraints, use `Int` refinements (as shown in the examples above).

---

## Runtime checks at boundaries

For values that come from outside the program (user input, file reads, network), the compiler can't verify refinements statically. It inserts a runtime check:

```first
function factorial(n: {n: Int | n >= 0}) -> Int {
    return if (n <= 1) { 1 } else { n * factorial(n - 1) };
}

interaction main() -> Unit {
    let userInput: Int = 5;    // in real code: readInt()
    // userInput has type Int (unrestricted)

    // Explicit coercion to NonNeg — compiler inserts a runtime check here
    let n: {{ n: Int where n >= 0 }} = userInput;    // runtime: panics if userInput < 0
    println(intToString(factorial(n)));   // safe: n is definitely NonNeg
}
```

You can also check explicitly:

```first
function factorial(n: {n: Int | n >= 0}) -> Int {
    return if (n <= 1) { 1 } else { n * factorial(n - 1) };
}

interaction main() -> Unit {
    let x: Int = 4;    // in real code: readInt()
    if (x >= 0) {
        // Inside this branch, x is known to satisfy x >= 0
        let n: {{ n: Int where n >= 0 }} = x;    // no runtime check needed: compiler proved it
        println(intToString(factorial(n)));
    } else {
        println("negative input");
    };
}
```

---

## Defining your own refinement types

```first
// Even integers
type Even = {{ n: Int where n % 2 == 0 }};

// Sorted arrays (checked structurally — may require proof)
type SortedList = {{ xs: Array<Int> where isSorted(xs) }};

// Email — only checked at runtime (non-computable statically)
type Email = {{ s: String where isValidEmail(s) }};
```

For complex predicates (like `isSorted`), First falls back to runtime checks unless you provide a proof.

---

## Refinements vs. dependent types — when to use which

| Feature | Dependent types (Ch 12) | Refinement types (Ch 13) |
|---------|------------------------|--------------------------|
| Constraint on | A type parameter | The value itself |
| Typical use | Array length, index | Ranges, non-zero, sign |
| Checked at | Compile time (always) | Compile time or runtime |
| Syntax | `Vec<T, n>`, `Fin<n>` | `{{ x: T where predicate }}` |

For **structural invariants** (lengths, shapes), use dependent types. For **value constraints** (ranges, non-zero, ordering), use refinement types.

---

## Summary

- `{{ x: T where p(x) }}` — refine any type with a boolean predicate
- Violations are reported at the **call site** (not inside the function)
- `NonNeg` is the most common refinement: `{{ n: Int where n >= 0 }}`
- Refinements compose with dependent types (`Fin<n>`)
- Compile-time for literal values; runtime for external input

Chapter 14 covers **higher-kinded types** — polymorphism over type constructors like `Option`, `Array`, and user-defined containers.

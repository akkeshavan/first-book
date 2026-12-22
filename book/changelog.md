# First Language — Release Notes

---

## v0.7.0 — 2026-12-22

### Algebraic Effect Rows

Pure functions and interactions have always been distinct in First. v0.7.0 makes the boundary *precise* at the type level by letting you declare which effects an interaction is allowed to perform.

```first
effect IO {
    readLine() -> String;
    println(s: String) -> Unit;
}

effect DB {
    query(sql: String) -> String;
}

// Can only perform IO — compiler rejects any DB call inside
interaction<IO> greet() -> Unit {
    println("Hello!");
}

// Needs both
interaction<IO, DB> doWork() -> Unit {
    let line = readLine();
    println(query(line));
}
```

An interaction with no row annotation (`interaction foo()`) remains unrestricted — existing code is unchanged. Adding a row is opt-in, and First enforces it at compile time.

See **Chapter 28 — Algebraic Effect Rows** for the full picture, including theorems about effects using `simulate` and `pureInteraction`.

---

### Strict mode (`--strict`)

Pass `--strict` to `firstc` to enforce stricter FP conventions across your codebase:

| Rule | Default | `--strict` |
|---|---|---|
| Bare `interaction` (no effect row) | allowed | **error** |
| `var` in a `function` body | allowed | **error** |

```bash
firstc --strict MyModule.first -o MyModule
```

Recommended for library code or projects that want to enforce a fully functional style throughout.

---

### `for-in` and `var` in pure functions

`for-in` is now explicitly allowed in `function` bodies. Iterating over a range or array is equivalent to a fold — it has no side effects — so the compiler's previous restriction was overly conservative.

```first
function sumTo(n: Int) -> Int {
    var total = 0;
    for i in range(0, n) {
        total = total + i;
    }
    return total;
}
```

`var` (local mutable variables) is also allowed in `function` bodies by default. Local mutation is stack-confined and does not escape — the function is still referentially transparent. Use `--strict` if you want to ban `var` from pure functions.

---

### New chapter: Algebraic Effect Rows (Chapter 28)

A full chapter covering effect declarations, row annotations, multiple effects, the `--strict` flag, and theorems about effectful computations.

---

## v0.6.x and earlier

For earlier release history, see the [compiler CHANGELOG](https://github.com/akkeshavan/first/blob/main/CHANGELOG.md) in the main repository.

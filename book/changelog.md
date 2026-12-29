# First Language — Release Notes

---

## v0.7.3 — 2026-12-29

### Proof kernel: Phase 3 and Phase 4 — 20+ kernel-verified rules

The CIC proof kernel (`src/proof/checker.cpp`) now independently verifies proof terms for most structural and classical tactics. Tactics emit `ProofTerm` IR (8 constructors: FVar, BVar, Const, App, Lam, Pi, Let, Hole) and the kernel re-checks structural correctness using an LCF-style checker.

**Phase 3 — oracle-hole elimination for structural rules:**
- `Eq.symm`, `Eq.trans` — now fully checked with EqType flip and midpoint inference
- `Or.elim` — both branches checked; Or hypothesis verified
- `False.elim` — argument type checked against `False`
- `Not.intro` — Lam body checked against extended context
- `Nat.rec` / `induction` — k typed as `Nat`; ih typed as `motive(k)`; base and step cases checked
- `And.intro`, `And.left`, `And.right`, `Or.inl`, `Or.inr`, `True.intro` — all fully checked
- `Nat.succ_injective`, `Eq.mpr` / `rw`, `have`, `intro`, `assumption` — all fully checked

**Phase 4 — classical logic rules:**
- `absurd h1 h2` — emits `App(App(Const("absurd"), FVar(h1)), FVar(h2))`; both sub-proofs verified
- `exfalso` — wraps proof body with `False.elim`; body verified against `False`
- `by_contra hf` — emits `Classical.byContra(Lam(hf, body))`; builds `¬goal` via `cloneType`, verifies body proves `False`
- `specialize h arg` — typed Let binding with explicit annotation; FVar-App type threading eliminates oracle fallback

**Infrastructure added:** `typeArena_` for constructed types, `tryInferType` FVar-App chains, `cloneType` helper for `¬P` construction, `Classical.byContra` kernel rule.

Arithmetic/decision-procedure tactics (`simp`, `ring`, `omega`, `linarith`, etc.) remain oracle-trusted (Hole) — they delegate to Z3.

**Test suite:** 805/805 passing.

### `@[total]` enforcement

Theorems may not call non-total recursive functions. The type checker pre-scans for recursive functions without `@[total]` or `total function` and rejects such calls in theorem signatures and bodies.

---

## v0.7.2 — 2026-12-23

### Bug fixes

**`Result<T,E> >>=` LLVM IR type mismatch** — Chaining `>>=` on a `Result` could produce an LLVM type error at compile time when the continuation returned a pointer type. The IR generator now coerces `i64 ↔ ptr` correctly at `return` sites and in match PHI nodes.

**Lambda parameter scope in `>>=` continuations** — An inline lambda passed as the second argument to `>>=` could fail to bind its parameter name in the IR generator's scope table, causing a "null argument" LLVM error. The parameter is now registered before the body is lowered.

**Effect op name shadowing Prelude built-in** — Declaring a user effect whose operation shared a name with a Prelude function (e.g. `println`) caused the Prelude function to be globally replaced by the effect dispatcher, breaking all non-effect call sites. The fix scopes effect dispatch strictly to interactions whose row annotation includes the owning effect.

**`readLine` buffer lifetime** — `readLine()` returned a pointer into a static buffer that was overwritten on the next call. It now returns a heap-allocated copy.

### VS Code extension v0.2.0

**Grammar** — Syntax highlighting now covers the full effect system: `effect` and `withHandler` keywords, `Handler`/`Result`/`Interaction` builtin types, `Ok`/`Err` constants, `>>=`/`>>`/`<$>`/`<*>` monadic operators, and `@derive`/`@[...]` attributes.

**LSP dynamic symbol index** — The language server now scans the standard library and all installed fir packages at startup and builds an in-memory module → symbols index:

- **Prelude** symbols (`println`, `intToString`, `arrayLength`, …) are always available in completions without an explicit import statement.
- **Other stdlib modules** (`Array`, `List`, `Vec`, `Option`, `Result`, …) appear in completions when an `import * "Module"` statement is present in the file.
- **Installed packages** (e.g. `import * "Base64"`) are auto-discovered from `~/.fir/cache/` — no manual configuration needed. New packages installed via `fir install` are picked up automatically on the next LSP restart.

---

## v0.7.1 — 2026-12-22

### Algebraic Effect Handlers (Phase 2)

v0.7.0 added effect row *annotations*. v0.7.1 adds effect *handlers*: pluggable, swappable implementations for every effect you declare.

**`Handler<E>` type** — For any declared effect `E`, the type `Handler<E>` is a record of closures, one per operation. Build one like any other record:

```first
effect Logger {
    logMsg(msg: String) -> Unit;
    logError(msg: String) -> Unit;
}

let console: Handler<Logger> = {
    logMsg:  function(msg: String) -> Unit { println("[LOG] " + msg); },
    logError: function(msg: String) -> Unit { println("[ERR] " + msg); }
};
```

**Explicit handler passing** — Pass the handler as a parameter for maximum transparency and testability:

```first
function runWithLogger(h: Handler<Logger>, name: String) -> String {
    h.logMsg("Hello, " + name + "!");
    return "done";
}
```

**`withHandler(h, body)`** — Install a handler for a region of code. The runtime dispatches any effect op call inside `body` to `h`'s closures:

```first
let result = withHandler(console, function() -> String {
    return processOrder("Alice");   // calls logMsg/logError inside
});
```

The handler is thread-local and scoped: it activates when `body` starts and is automatically removed when `body` returns.

**Handler stacking** — Nest `withHandler` calls to install multiple handlers for different effects simultaneously.

See [Chapter 29 — Effect Handlers](chapter-29-effect-handlers.md) for the full guide with I/O wrapping and SQLite examples.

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

# Chapter 28: Algebraic Effects and Effect Rows

## §1 — The Invisible Problem

Consider these two function signatures in a typical language:

```
calculateTax(amount: Float) -> Float
readLine() -> String
```

From the outside they look the same: take some arguments, return a value. But their *behaviour* is completely different. `calculateTax` does arithmetic and returns the same result every time. `readLine` reaches outside the program, blocks until the user types something, and returns something different every call.

A type like `Float -> Float` or `() -> String` says nothing about this. The side effect is *invisible in the type*. You cannot know from a signature alone whether a function touches the network, writes to disk, or quietly logs every call to a monitoring service.

This creates real problems:

- **Testing** requires mocking infrastructure or a live environment.
- **Reasoning** is difficult: calling `f(x)` might do anything.
- **Refactoring** breaks in surprising ways when a "pure" function turns out to reach the database.

Algebraic effects solve this by making the *capabilities* a function uses visible in its type.

---

## §2 — What Makes an Effect "Algebraic"?

The word *algebraic* here comes from abstract algebra, but the idea is accessible without a mathematics degree.

An **algebra** is two things: a *signature* (the names and types of operations) and an *interpretation* (what those operations actually do). The signature and the interpretation are kept separate.

Consider addition. The *signature* says: `add(a, b)` takes two values of the same type and returns one. The *interpretation* determines what "same type" and "add" mean: integers add by carrying bits; real numbers add on a continuous line; strings add by concatenating. Same signature, different interpretations.

**Algebraic effects work the same way.**

An *effect* is a named capability defined by a signature — a set of operations and their types. `IO` might declare `readLine() -> String` and `println(s: String) -> Unit`. These are the *operations*. What they *do* — read from stdin, write to stdout, read from a mock buffer — is determined by a *handler*, which is one interpretation of the signature.

The critical separation:

| Concept | What it is | Example |
|---|---|---|
| **Effect** | The signature — names and types of operations | `effect IO { readLine() -> String; println(s: String) -> Unit; }` |
| **Handler** | One interpretation of the signature | Console handler: calls real stdin/stdout. Test handler: reads from a string buffer. |
| **Row** | The set of effects a piece of code is allowed to use | `interaction<IO>` — may only use IO operations |

A function annotated with an effect row is making a *contractual statement*: "I will only use the operations listed here, and nothing else." The compiler enforces this contract.

This is powerful because:

1. **Business logic stays pure and portable.** The code that processes an order doesn't need to know whether its `logMsg` calls go to stdout, a file, a test buffer, or nowhere. It just calls `logMsg`.
2. **Testing becomes structural.** Swap one handler for another. No mocking framework needed.
3. **Reasoning is local.** If a function's row says `<IO>`, it cannot touch the database. The type says so, and the compiler guarantees it.

---

## §3 — Declaring an Effect

An `effect` block names a capability and declares its operations:

```first
effect IO {
    readLine() -> String;
    println(s: String) -> Unit;
}
```

Each line inside the block is an *operation signature*: the name, parameters, and return type. No body — the effect says *what* operations exist, not *how* they work. The implementation is provided by a handler (see Chapter 29).

You can declare as many effects as your program needs:

```first
effect DB {
    query(sql: String) -> String;
    execute(sql: String) -> Unit;
}

effect Metrics {
    increment(counter: String) -> Unit;
    record(name: String, value: Int) -> Unit;
}
```

Effects are purely declarative. Declaring an effect does not cause any code to run.

---

## §4 — Effect Rows on Interactions

Add an effect name in angle brackets between the `interaction` keyword and the function name to restrict what that interaction may do:

```first
effect IO {
    readLine() -> String;
    println(s: String) -> Unit;
}

// This interaction may only use operations from the IO effect.
interaction<IO> greet() -> Unit {
    println("What is your name?");   // OK — println is declared in IO
    let name = readLine();           // OK — readLine is declared in IO
    println("Hello, " + name + "!");
}
```

The annotation `<IO>` is not just documentation. The compiler checks every operation call inside the body. If `greet` tried to call `query`, which belongs to `DB`, the compiler rejects it immediately:

```first
effect IO { readLine() -> String; println(s: String) -> Unit; }
effect DB { query(sql: String) -> String; }

interaction<IO> leaky() -> Unit {
    println("ok");          // fine
    query("SELECT 1");      // ✗ compile error
}
```

```
error: Effect leak in 'leaky': 'query' belongs to effect 'DB' but row declares <IO>
```

The error happens at compile time, not at runtime. The mistake is caught before the program runs.

---

## §5 — Multiple Effects

A row can list more than one effect, separated by commas:

```first
interaction<IO, DB> lookupAndReport(userId: Int) -> Unit {
    let result = query("SELECT name FROM users WHERE id = " + intToString(userId));
    println("User: " + result);
}
```

The row `<IO, DB>` means: this interaction may use operations from *both* IO and DB, and nothing else. Add a third effect to the declaration and the compiler accepts calls to its operations; leave it out and the compiler rejects them.

This compositionality is where the word *algebraic* pays off. The row `<IO, DB>` is a *set union* of two capability sets. You build the row you need from the smallest individual pieces.

---

## §6 — The Three Levels of Enforcement

First's effect system has three levels. You choose the level that fits your codebase.

### Level 0 — Bare interactions (default)

An interaction without a row annotation is **unrestricted**. It may call any built-in or declared effect operation:

```first
// No row — the compiler does not check which effects this uses.
interaction fetchAndStore() -> Unit {
    let line = readLine();
    query("INSERT INTO log VALUES ('" + line + "')");
    println("stored");
}
```

This is the default for all existing First code. No changes are needed to adopt the effect system incrementally — start by annotating the interactions you care about most, leave the rest unrestricted.

### Level 1 — Annotated interactions (opt-in per function)

Add a row to any interaction you want the compiler to check:

```first
// Row declared — the compiler will reject calls to anything outside IO.
interaction<IO> greetUser() -> Unit {
    println("Hello!");
    // query("SELECT 1");  // would error — not in row
}
```

Annotation is voluntary and per-function. You can mix annotated and unannotated interactions in the same module. This lets you adopt the system gradually.

### Level 2 — `--force-effects` (project-wide enforcement)

Pass `--force-effects` to `firstc` to require that every interaction in the module declares a row:

```bash
firstc --force-effects MyModule.first -o MyModule
```

Under `--force-effects`, a bare interaction is a compile error:

```first
// Under --force-effects this is rejected:
interaction fetchAndStore() -> Unit {   // ✗ error: no effect row declared
    println("done");
}

// This is accepted:
interaction<IO> fetchAndStore() -> Unit {
    println("done");
}
```

Use `--force-effects` for library code and for projects that want a fully disciplined effect boundary throughout.

---

## §7 — Why Rows Beat Monads for Effects

You may have seen the *monad transformer* approach to effects in Haskell: stack `IO`, `ReaderT`, `WriterT`, `ExceptT` to describe what a computation does. Algebraic effects achieve the same goal with less machinery:

| Concern | Monad transformers | Effect rows (First) |
|---|---|---|
| Annotate a function's effects | Stack `m a` types in the return type | `interaction<E1, E2>` annotation |
| Reorder / combine effects | Requires careful `lift` and ordering | Row is a set — order doesn't matter |
| Test with a mock | Needs a newtype and a class instance | Build a different `Handler<E>` record |
| Read at a glance | Parse the transformer stack | Read the row in the signature |

Rows are sets. `<IO, DB>` and `<DB, IO>` are the same row, and no lifting is required to combine them.

---

## §8 — Summary

| Concept | Syntax | Meaning |
|---|---|---|
| Declare an effect | `effect IO { readLine() -> String; }` | Name a capability and its operations |
| Restrict an interaction | `interaction<IO> name(...)` | Only IO operations allowed; compiler enforces it |
| Multiple effects | `interaction<IO, DB> name(...)` | Union of both capability sets |
| Bare interaction | `interaction name(...)` | No enforcement (default) |
| Project-wide enforcement | `firstc --force-effects` | All interactions must declare a row |
| Effect leak error | `query` called in `<IO>` context | Compile error naming the wrong effect |

---

## §9 — Theorems About Effects

Effect rows connect directly to First's theorem prover. Two built-in functions bridge the gap between effectful code and pure proofs.

**`pureInteraction(x)`** — wraps a pure value so it can appear in an effectful context without performing any real operations.

**`simulate(action, handler)`** — runs an interaction against a *pure* (mock) handler and returns the result. Because the handler is a plain record of functions, `simulate` is a pure function that theorems can reason about.

The key axiom:

```first
// simulate(pureInteraction(x), h) = x  for any handler h
theorem simulate_pure(x: Int, h: Handler<IO>)
    -> Eq(simulate(pureInteraction(x), h), x) by {
    simp;
}
```

### Handler\<E\>

`Handler<E>` is the type of a pure (mock) implementation of effect `E`. Its fields match the operations declared in `effect E { ... }`. You write handlers as theorem parameters to reason *universally*: "for any handler `h` of type `Handler<IO>`".

### Pure values are handler-independent

Because `pureInteraction(x)` never calls any effect operation, the choice of handler does not matter:

```first
theorem simulate_pure_independent(x: Int, h1: Handler<IO>, h2: Handler<IO>)
    -> Eq(simulate(pureInteraction(x), h1), simulate(pureInteraction(x), h2)) by {
    simp;
}
```

This theorem captures an important guarantee: code that performs no effects produces the same result no matter which handler is installed. It is a formal statement of referential transparency at the effect level.

### What you can prove today

| Goal | Tactic |
|---|---|
| `simulate(pureInteraction(x), h) = x` | `simp` or `refl` |
| `simulate(pureInteraction(x), h1) = simulate(pureInteraction(x), h2)` | `simp` |
| Any `Eq` involving pure subexpressions | existing tactics |

### Phase 2: handler quantification (future)

Phase 2 will add resumable handlers. When an interaction calls effect operations, `simulate` will step through each call, delegating to the handler. This will enable theorems that reason about *what an interaction does* step by step, using induction over the effect trace.

---

*Next: [Chapter 29 — Effect Handlers: Pluggable Implementations](chapter-29-effect-handlers.md)*

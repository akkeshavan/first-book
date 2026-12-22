# Chapter 28: Algebraic Effect Rows

Side effects are a fact of life — reading a file, querying a database, writing
to the console.  Most languages let you call anything from anywhere, so the
*type* of a function tells you nothing about which side effects it might
perform.  First's **effect rows** fix that by making effects part of the type.

---

## Declaring an effect

An `effect` block names a set of operations that share a common purpose:

```first
effect IO {
    readLine() -> String;
    println(s: String) -> Unit;
}

effect DB {
    query(sql: String) -> String;
}
```

Each entry is an operation signature — no body, just the name, parameters and
return type.  Think of an effect as a named capability.

---

## Restricting an interaction

Add `<EffectName>` between the `interaction` keyword and the function name to
declare which effects the body is *allowed* to use:

```first
interaction<IO> greet() -> Unit {
    println("Hello!");   // OK — println is in the IO effect
}
```

If the body calls an operation from a *different* effect the compiler rejects
it immediately:

```first
interaction<IO> leaky() -> Unit {
    query("SELECT 1");   // ✗ error: 'query' belongs to DB, not IO
}
```

```
error: Effect leak in 'leaky': 'query' belongs to effect 'DB' but row declares <IO>
```

---

## Multiple effects

Separate multiple effect names with commas:

```first
interaction<IO, DB> doWork() -> Unit {
    let line = readLine();
    let result = query(line);
    println(result);
}
```

The row `<IO, DB>` means: this interaction may use operations from *both* IO
and DB, and nothing else.

---

## Unrestricted interactions

An interaction with no row annotation is **unrestricted** — it can call any
operation, the same as today's default behaviour.  Existing code is unaffected:

```first
interaction fetchAndLog() -> Unit {
    // may call IO ops, DB ops, anything — no enforcement
    println("done");
    query("SELECT count(*)");
}
```

Adding a row is opt-in.  You adopt it where the extra safety is worth the
annotation.

---

## Why effect rows?

| Without effect rows | With effect rows |
|---|---|
| Any interaction may do anything | Declared effects are enforced by the compiler |
| Callers cannot tell what a function does | Signature documents the capabilities |
| Bugs from wrong context (e.g. DB in a pure auth handler) are runtime surprises | Caught at compile time |

A function annotated `<IO>` can be called safely in a context that only has IO
access.  One annotated `<DB>` cannot silently do IO behind your back.  The
annotation is a contract, and First enforces it.

---

## Real-world example

```first
effect Auth {
    currentUser() -> String;
}

effect Storage {
    readFile(path: String) -> String;
    writeFile(path: String, content: String) -> Unit;
}

// Can only authenticate — no file access
interaction<Auth> whoAmI() -> String {
    return currentUser();
}

// Can only read/write files — no auth calls
interaction<Storage> loadConfig(path: String) -> String {
    return readFile(path);
}

// Combining: needs both Auth and Storage
interaction<Auth, Storage> saveUserData(data: String) -> Unit {
    let user = currentUser();
    writeFile("/data/" + user, data);
}
```

---

## Phase 1 — what is implemented now

Phase 1 ships effect **declaration** and **row enforcement** in the type
checker.  The compiler:

1. Accepts `effect Name { op(params) -> RetType; }` declarations.
2. Accepts `interaction<E1, E2> name(...)` syntax.
3. Rejects any call to an effect operation whose effect is not in the declared row.
4. Leaves unrestricted interactions (no `<...>`) unchanged.

Future phases will add effect handlers (the runtime mechanism for providing an
effect implementation) and effect polymorphism (functions parameterised over
their effect row).

---

## Summary

| Concept | Syntax |
|---|---|
| Declare an effect | `effect IO { readLine() -> String; }` |
| Restrict an interaction | `interaction<IO> name(...)` |
| Multiple effects | `interaction<IO, DB> name(...)` |
| Unrestricted (default) | `interaction name(...)` |

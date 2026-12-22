# Chapter 29: Effect Handlers — Pluggable Implementations for Effects

Chapter 28 showed you how to *declare* algebraic effects and *annotate* interactions with the effects they perform. Chapter 29 shows you what to do next: how to *implement* those effects so you can swap the implementation without changing business logic.

This is called **algebraic effect handling**, and it is one of the most powerful patterns in functional programming. By the end of this chapter you will understand:

- What a `Handler<E>` is and how to build one
- Explicit handler passing — the pure functional pattern
- `withHandler` — dynamic injection without changing call sites
- When to use each pattern
- How to test effectful code without mocking frameworks
- How to write packages that export effects and handlers

---

## The Core Problem

Imagine you have business logic that logs messages:

```first
// Works fine — but how do you test this? How do you swap to file logging?
interaction<Logger> processOrder(orderId: Int) -> String {
    logMsg("Processing order " + toString(orderId));
    let result = computeResult(orderId);
    if (result == "") {
        logError("Order " + toString(orderId) + " failed");
    }
    return result;
}
```

With traditional approaches you either:
- Pass a logger object everywhere (verbose, boilerplate)
- Use a global logger (hard to test, can't parallelize with different loggers)
- Mock the logger in tests (fragile, mock/prod divergence)

Effect handlers solve this cleanly. The business logic stays pure; the implementation is provided externally and can be swapped.

---

## Declaring an Effect

You already know this from Chapter 28:

```first
effect Logger {
    logMsg(msg: String) -> Unit;
    logError(msg: String) -> Unit;
}
```

This declares that `Logger` is an effect with two operations. Any interaction annotated `interaction<Logger>` can call `logMsg` and `logError` — but doesn't specify what they do. That's the handler's job.

---

## Handler\<E\> — The Handler Type

For any effect `E`, the type `Handler<E>` is automatically available. It is a **record of closures**, one per operation declared in `E`.

For the `Logger` effect above:

```first
// Handler<Logger> expands to:
// {
//   logMsg: function(msg: String) -> Unit,
//   logError: function(msg: String) -> Unit
// }
```

You build a handler by constructing that record:

```first
let consoleHandler: Handler<Logger> = {
    logMsg: function(msg: String) -> Unit {
        println("[LOG] " + msg);
    },
    logError: function(msg: String) -> Unit {
        println("[ERR] " + msg);
    }
};
```

Each field is a plain First lambda that implements the corresponding operation. No magic — just closures in a record.

---

## Pattern 1: Explicit Handler Passing

The simplest and most transparent pattern: pass the handler as a parameter.

```first
// Pure function — takes a handler explicitly.
// Can be called from tests with any handler, no mocking needed.
function runWithLogger(h: Handler<Logger>, name: String) -> String {
    h.logMsg("Hello, " + name + "!");
    h.logError("test error for " + name);
    return "done";
}
```

Call it like this:

```first
interaction main() -> Unit {
    let console: Handler<Logger> = {
        logMsg: function(msg: String) -> Unit { println("[LOG] " + msg); },
        logError: function(msg: String) -> Unit { println("[ERR] " + msg); }
    };

    let result = runWithLogger(console, "World");
    println(result);
}
```

### Advantages of explicit passing

- **Testable as a pure function.** `runWithLogger` doesn't need to be an interaction at all — it has no ambient effects, only the ones channelled through `h`.
- **Completely transparent.** Anyone reading `runWithLogger` immediately knows it uses `h.logMsg` and `h.logError`.
- **Easy to compose.** Pass different handlers to different call sites in the same run.

### When to use it

Use explicit handler passing when:
- The logic is relatively self-contained
- Testability is paramount
- The handler is used in a few known places

---

## Pattern 2: withHandler — Dynamic Injection

Sometimes you want to install a handler for a region of code without threading it through every call. This is what `withHandler` does.

```first
effect Logger {
    logMsg(msg: String) -> Unit;
    logError(msg: String) -> Unit;
}

// This interaction uses Logger ops — doesn't know or care which handler is installed
interaction<Logger> processOrder(name: String) -> String {
    logMsg("Processing order for " + name);
    logError("Sample error from " + name);
    return "done: " + name;
}

interaction main() -> Unit {
    let console: Handler<Logger> = {
        logMsg: function(msg: String) -> Unit { println("[LOG] " + msg); },
        logError: function(msg: String) -> Unit { println("[ERR] " + msg); }
    };

    // Install console handler for the duration of the lambda body
    let result = withHandler(console, function() -> String {
        return processOrder("Alice");
    });

    println("Result: " + result);
}
```

Output:
```
[LOG] Processing order for Alice
[ERR] Sample error from Alice
Result: done: Alice
```

### How withHandler works

`withHandler(handler, body)` does three things:
1. Pushes `handler` onto a thread-local handler stack
2. Calls `body()`
3. Pops the handler off the stack

When any effect op (like `logMsg`) is called inside `body`, the runtime looks up the top handler on the stack, finds the matching closure, and calls it.

This is **completely safe**: the handler is only active for the duration of `body`. After `body` returns, the previous handler (if any) is restored automatically.

### When to use withHandler

Use `withHandler` when:
- Business logic is spread across many functions and passing the handler explicitly would be verbose
- You want to install a handler for a region of code (e.g., a request handler in a web server)
- You want to override the default implementation in a test

---

## Real-World Example: Wrapping IO as an Effect

Standard First I/O functions (`readLine`, `println`) are global. You can wrap them in an effect to make them mockable:

```first
// Wrap standard IO as an effect
effect IO {
    readLine() -> String;
    writeLine(s: String) -> Unit;
}

// A console handler uses the real I/O functions
let consoleIO: Handler<IO> = {
    readLine: function() -> String {
        return readLine();
    },
    writeLine: function(s: String) -> Unit {
        println(s);
    }
};

// A test handler captures output and injects input
let testIO: Handler<IO> = {
    readLine: function() -> String {
        return "mock input";
    },
    writeLine: function(s: String) -> Unit {
        // In a real test: append to a captured list, etc.
        println("[TEST OUTPUT] " + s);
    }
};

// Business logic only knows about IO — doesn't know if it's real or mocked
interaction<IO> greet() -> Unit {
    writeLine("What is your name?");
    let name = readLine();
    writeLine("Hello, " + name + "!");
}

interaction main() -> Unit {
    println("--- Production run ---");
    withHandler(consoleIO, function() -> Unit {
        greet();
    });

    println("--- Test run ---");
    withHandler(testIO, function() -> Unit {
        greet();
    });
}
```

Production output:
```
--- Production run ---
What is your name?
[waits for user input: Alice]
Hello, Alice!
--- Test run ---
What is your name?
[TEST OUTPUT] Hello, mock input!
```

> **Key insight**: `greet()` is completely unaware of which handler is installed. The same code runs against both real I/O and test doubles.

---

## Real-World Example: Importing SQL from a Package

Packages can export effects and their default handlers. Here is how `first-sqlite` could look:

```first
// In first-sqlite/Sql.first (the package)
export effect SQL {
    query(sql: String) -> String;
    execute(sql: String) -> Unit;
}

// The default handler uses real SQLite
export function sqliteHandler(dbPath: String) -> Handler<SQL> {
    let db = sqlOpen(dbPath);
    return {
        query: function(sql: String) -> String {
            return sqlQuery(db, sql);
        },
        execute: function(sql: String) -> Unit {
            sqlExec(db, sql);
        }
    };
}
```

Your application code imports it and either uses the real handler or a mock:

```first
import "Sql";

// Business logic — pure, testable, doesn't depend on SQLite
interaction<SQL> getAllUsers() -> String {
    return query("SELECT name FROM users");
}

interaction main() -> Unit {
    // Production: real SQLite
    let realHandler = sqliteHandler("myapp.db");
    let result = withHandler(realHandler, function() -> String {
        return getAllUsers();
    });
    println("Users: " + result);
}
```

For testing, provide an in-memory mock:

```first
import "Sql";

let mockSQL: Handler<SQL> = {
    query: function(sql: String) -> String {
        return "[{\"name\": \"Alice\"}, {\"name\": \"Bob\"}]";
    },
    execute: function(sql: String) -> Unit {
        println("[MOCK SQL] " + sql);
    }
};

interaction testGetAllUsers() -> Unit {
    let result = withHandler(mockSQL, function() -> String {
        return getAllUsers();
    });
    println("Test result: " + result);
}
```

> **No mocking framework needed.** `Handler<SQL>` is just a record. Building a mock is building a record. It's plain First code.

---

## Compile-Time DI: Swapping Handlers via Import

For the most aggressive decoupling, you can use First's import system as a dependency injection mechanism. Write two modules:

**`SqlProd.first`**:
```first
import "Sql";
let defaultSQL: Handler<SQL> = sqliteHandler("prod.db");
```

**`SqlTest.first`**:
```first
import "Sql";
let defaultSQL: Handler<SQL> = {
    query: function(sql: String) -> String { return "[]"; },
    execute: function(sql: String) -> Unit { }
};
```

Your app imports `defaultSQL` from one or the other at compile time. The business logic never changes.

---

## Stacking Handlers

Handlers stack. `withHandler` for effect `A` followed by `withHandler` for effect `B` installs both — each operation dispatches to its own handler:

```first
interaction<Logger, SQL> complexWork() -> String {
    logMsg("Starting query");
    let result = query("SELECT 1");
    logMsg("Query done: " + result);
    return result;
}

interaction main() -> Unit {
    let logger: Handler<Logger> = {
        logMsg:  function(msg: String) -> Unit { println("[LOG] " + msg); },
        logError: function(msg: String) -> Unit { println("[ERR] " + msg); }
    };
    let sql: Handler<SQL> = {
        query:   function(sql: String) -> String { return "mock-result"; },
        execute: function(sql: String) -> Unit { }
    };

    // Install both handlers — order doesn't matter
    withHandler(logger, function() -> String {
        return withHandler(sql, function() -> String {
            return complexWork();
        });
    });
}
```

---

## Advantages Over Traditional Patterns

| Concern | Global/Singleton | Dependency Injection (OOP) | Effect Handlers (First) |
|---|---|---|---|
| Testability | Poor (needs mocking) | Good (interface + mock) | Excellent (plain record) |
| Verbosity | Low | High (DI wiring) | Low (`withHandler` or param) |
| Composability | Poor | Moderate | Excellent (stack handlers) |
| Explicit in types | No | Partial (interface) | Yes (`interaction<E>`) |
| Runtime overhead | Minimal | Moderate (vtable) | Minimal (hash lookup) |
| Compile-time safety | No | Partial | Full (effect row check) |

The key advantage of First's approach: **the type tells you everything**. `interaction<Logger, SQL> complexWork()` says exactly which effects this code uses. The compiler enforces it. You cannot accidentally add a new effect without updating the type.

---

## Summary

| Feature | Syntax | Use Case |
|---|---|---|
| Declare an effect | `effect E { op(args) -> T; }` | Define the effect's operations |
| Handler type | `Handler<E>` | Record of closures, one per op |
| Build a handler | `let h: Handler<E> = { op: function(...) {...}, ... }` | Implement an effect |
| Explicit passing | `function foo(h: Handler<E>, ...)` | Transparent, testable |
| Dynamic injection | `withHandler(h, function() -> T { ... })` | Region-scoped dispatch |
| Stack handlers | Nested `withHandler` calls | Multiple effects together |

Effect handlers are how First brings the purity and correctness of functional programming into contact with the real world — files, databases, networks — without compromising either.

---

*Next: [Appendix H — Effect Composition Patterns](appendix-H-effect-composition.md)*

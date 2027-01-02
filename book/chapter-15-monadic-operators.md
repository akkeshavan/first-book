# Chapter 15: Monadic Operators

A repeating pattern in functional programming is threading a value through a chain of steps where any step can fail, and when one fails the remaining steps should be skipped automatically. Without special support, this requires deeply nested `match` expressions or explicit early-return logic that buries the happy path.

First provides four **monadic operators** (`>>=`, `>>`, `<$>`, `<*>`) that handle this plumbing automatically. They work for `Option<T>`, `Result<T,E>`, and `Interaction<T>` without any changes to the operator syntax — the right behavior is chosen by the type of the left-hand operand.

---

## 1. The problem they solve

Consider parsing and validating user input through three stages:

```first
function parseInt(s: String) -> Option<Int>    { ... }
function requirePositive(n: Int) -> Option<Int> { ... }
function requireSmall(n: Int) -> Option<Int>    { ... }
```

Without operators, threading through three fallible stages looks like:

```first
function parseInt(s: String) -> Option<Int>    { ... }
function requirePositive(n: Int) -> Option<Int> { ... }
function requireSmall(n: Int) -> Option<Int>    { ... }
function requireEven(n: Int) -> Option<Int>     { ... }

function parseAndValidate(s: String) -> Option<Int> {
    return match parseInt(s) {
        None    => None(),
        Some(n) => match requirePositive(n) {
            None    => None(),
            Some(m) => match requireSmall(m) {
                None    => None(),
                Some(k) => requireEven(k)
            }
        }
    };
}
```

Every step does the same thing: if `Some`, continue; if `None`, propagate. Four stages means four levels of nesting. Add a fifth and the pyramid grows again. With `>>=`:

```first
function parseAndValidate(s: String) -> Option<Int> {
    return parseInt(s) >>= requirePositive >>= requireSmall >>= requireEven;
}
```

The compiler generates the same matching logic. What changes is where the programmer's attention goes: on the stages themselves, not on the plumbing between them.

---

## 2. What the operators desugar to

The parser rewrites each operator into a function call. Understanding the desugaring is the key to understanding when operators are correct to use.

### `>>=` — monadic bind

```
m >>= f   →   bind(m, f)
```

`bind` for `Option<A>` is:
- If `m` is `None`: return `None` immediately, `f` is never called.
- If `m` is `Some(v)`: call `f(v)` and return the result.

`bind` for `Result<T,E>`:
- If `m` is `Err(e)`: return `Err(e)` immediately.
- If `m` is `Ok(v)`: call `f(v)` and return the result.

This is the **short-circuit** property: once a stage fails, all later stages are skipped and the original failure is propagated unchanged to the end.

### `>>` — monadic sequence

```
a >> b   →   bind(a, function(_) { return b; })
```

The right-hand side `b` is wrapped in a lambda. This matters: `b` is not evaluated until `a` succeeds. If `a` is `None` or `Err(...)`, `b` is never constructed. This is correct behavior for effects too — `authenticate(user) >> deleteAccount(user)` only runs `deleteAccount` when authentication succeeds.

### `<$>` — functor map

```
f <$> m   →   fmap(f, m)
```

Apply a **pure** function `f` to the value inside a container, keeping the container type:
- `(x * 2) <$> Some(21)` → `Some(42)`
- `(x * 2) <$> None()` → `None()`
- `(x * 2) <$> Ok(21)` → `Ok(42)`
- `(x * 2) <$> Err("bad")` → `Err("bad")`

`f` takes a plain value, not an `Option` or `Result`. It has no way to fail or produce a new container — that's `>>=`.

### `<*>` — applicative apply

```
mf <*> ma   →   apply(mf, ma)
```

Apply a function that is itself inside a container to a value inside a container:
```first
// Both the function and the argument are in Option:
Some(function(x: Int) -> Int { return x * 2; }) <*> Some(21)
// → Some(42)

None() <*> Some(21)
// → None() — no function, nothing to apply
```

`<*>` is useful when combining two independent computations — when neither needs the result of the other to decide whether to proceed.

---

## 3. Purity rules

**Monadic operators are allowed in both `function` and `interaction` declarations. Purity is determined by the operand types, not by the operator itself.**

```first
// Pure — operands are Option<Int>, no I/O anywhere.
function validateInput(s: String) -> Option<Int> {
    return parseInt(s) >>= requirePositive >>= requireSmall;
}

// Also pure — operands are Result<Int, String>.
function parseAndCheck(s: String) -> Result<Int, String> {
    return parseIntResult(s) >>= requirePositiveResult;
}
```

The operators are syntax that the parser rewrites to `bind`/`fmap`/`apply` calls. The type checker sees those calls and applies the same purity rules as any other function call.

---

## 4. Option chains in depth

### Chaining independent validators

```first
function parseAge(s: String) -> Option<Int> {
    return parseInt(s)
        >>= function(n: Int) -> Option<Int> {
              return if (n >= 0 && n <= 150) { Some(n) } else { None() };
            };
}

function parseName(s: String) -> Option<String> {
    return if (s == "") { None() } else { Some(s) };
}

function parseEmail(s: String) -> Option<String> {
    return if (strIncludes(s, "@")) { Some(s) } else { None() };
}
```

Combining all three into a record:

```first
// Record type
record Person { name: String, age: Int, email: String }

function parsePerson(name: String, ageStr: String, email: String) -> Option<Person> {
    return parseName(name)
        >>= function(n: String) -> Option<Person> {
              return parseAge(ageStr)
                  >>= function(a: Int) -> Option<Person> {
                        return parseEmail(email)
                            >>= function(e: String) -> Option<Person> {
                                  return Some(Person { name: n, age: a, email: e });
                                };
                      };
            };
}
```

This is the standard nested `>>=` pattern. It works, but becomes pyramidal. A common style is to build the record at the end using `<$>` and `<*>`:

```first
function parsePerson2(name: String, ageStr: String, email: String) -> Option<Person> {
    // Build the constructor in applicative style: 
    // lift Person into Option, then apply each field.
    // (Requires a 3-argument curried Person constructor — see note below.)
    return parseName(name) >>= function(n: String) -> Option<Person> {
        return parseAge(ageStr) >>= function(a: Int) -> Option<Person> {
            return parseEmail(email) >>= function(e: String) -> Option<Person> {
                return Some(Person { name: n, age: a, email: e });
            };
        };
    };
}
```

The nested style is explicit about the dependency order. When stage 2 doesn't depend on stage 1's value, `<*>` is cleaner; when it does, `>>=` is correct.

### Using `<$>` to transform inside Option

```first
function doubleIfPresent(opt: Option<Int>) -> Option<Int> {
    return (function(x: Int) -> Int { return x * 2; }) <$> opt;
}

// Equivalent but more verbose:
function doubleIfPresentExplicit(opt: Option<Int>) -> Option<Int> {
    return match opt {
        None    => None(),
        Some(x) => Some(x * 2)
    };
}
```

`<$>` is useful when the transformation cannot fail — it always produces `Some`. When the transformation can fail (returns `Option`), use `>>=` instead.

---

## 5. Result error propagation

`>>=` on `Result<T,E>` works identically to `Option<T>`, except failures carry an error value.

```first
function parseInt(s: String) -> Result<Int, String> {
    let n = strToInt(s);
    return if (n == 0 && s != "0") {
        Err("not a number: " + s)
    } else {
        Ok(n)
    };
}

function requirePositive(n: Int) -> Result<Int, String> {
    return if (n > 0) { Ok(n) } else { Err("must be positive, got " + intToString(n)) };
}

function requireInRange(n: Int) -> Result<Int, String> {
    return if (n <= 100) { Ok(n) } else { Err("must be ≤ 100, got " + intToString(n)) };
}

// Three-stage validation — first failure stops the chain.
function validate(s: String) -> Result<Int, String> {
    return parseInt(s) >>= requirePositive >>= requireInRange;
}
```

```
validate("42")   → Ok(42)
validate("0")    → Err("must be positive, got 0")
validate("200")  → Err("must be ≤ 100, got 200")
validate("abc")  → Err("not a number: abc")
```

The error from the first failing stage is preserved as-is through the rest of the chain. The caller gets a single `Result<Int, String>` and can pattern-match on it.

### Mixing map and bind

Often a stage transforms a value without being able to fail. Use `<$>` for those:

```first
function processInput(s: String) -> Result<String, String> {
    return parseInt(s)
        >>= requirePositive         // can fail — use >>=
        >>= requireInRange          // can fail — use >>=
        <$> function(n: Int) -> String { return "processed: " + intToString(n * 2); };
        // cannot fail — use <$>
}
```

The chain reads left-to-right: parse, validate, validate, transform.

---

## 6. The `>>` operator — sequencing without binding

`>>` is for when you care that a computation succeeded but not about the value it produced.

```first
// Writing a log entry doesn't return a useful value, but we still want
// to short-circuit if writing fails.
function writeLogEntry(path: String, msg: String) -> Result<Unit, String> { ... }
function writeAuditEntry(path: String, msg: String) -> Result<Unit, String> { ... }

function logAction(logPath: String, auditPath: String, msg: String) -> Result<Unit, String> {
    return writeLogEntry(logPath, msg) >> writeAuditEntry(auditPath, msg);
}
```

If `writeLogEntry` fails, `writeAuditEntry` is never called. The `Err` from `writeLogEntry` is returned directly.

### Why `>>` is not `a; b`

A plain sequence `a; b` evaluates both `a` and `b` unconditionally. `a >> b` does not: `b` is in a lambda and only evaluated when `a` succeeds. This is essential for correctness:

```first
// WRONG if >> were eager:
// authenticate(user) >> deleteAccount(user)
// — deleteAccount could run even if auth failed

// CORRECT with >> as bind:
// bind(authenticate(user), function(_) { return deleteAccount(user); })
// — deleteAccount only runs if auth returns Some/Ok
```

---

## 7. Combining `|>` and `>>=`

`|>` and `>>=` compose naturally. Use `|>` for plain function application (no failure possible), `>>=` for steps that can fail.

```first
function clamp(lo: Int, hi: Int, n: Int) -> Int {
    return if (n < lo) { lo } else if (n > hi) { hi } else { n };
}

function double(n: Int) -> Int { return n * 2; }

function pipeline(s: String) -> Option<Int> {
    return parseInt(s)          // may fail — >>=
        >>= requirePositive     // may fail — >>=
        >>= function(n: Int) -> Option<Int> {
              // double and clamp can't fail — use |> inside >>= continuation
              return Some(n |> double |> clamp(0, 200));
            };
}
```

The `|>` chain lives inside a `>>=` continuation for the stages where there's nothing to short-circuit.

---

## 8. The Monad module — sequences and traversals

For running a list of fallible computations and collecting results, `import * "Monad"`:

```first
import * "Prelude"
import * "Monad"

// Run each computation; if any fails return None, otherwise return Some(all results).
function parseAll(inputs: Array<String>) -> Option<Array<Int>> {
    return sequenceOption(map(inputs, parseInt));
}

// Apply parseInt to each element, collect successes, stop on first failure.
function mapMOption_example(inputs: Array<String>) -> Option<Array<Int>> {
    return mapMOption(inputs, parseInt);
}
```

| Function | Type | Behavior |
|---|---|---|
| `sequenceOption` | `Array<Option<A>> -> Option<Array<A>>` | All must be `Some`; returns `None` on first `None` |
| `mapMOption` | `(Array<A>, A -> Option<B>) -> Option<Array<B>>` | Map then sequence; short-circuits on first `None` |
| `forMOption` | `(Array<A>, A -> Option<B>) -> Option<Array<B>>` | Like `mapMOption` with arguments flipped |
| `replicateMOption` | `(Int, Option<A>) -> Option<Array<A>>` | Run the same `Option` computation n times; `None` if the option is `None` |
| `whenOption` | `(Bool, Option<Unit>) -> Option<Unit>` | Run opt when condition is true; `Some(())` otherwise |
| `unlessOption` | `(Bool, Option<Unit>) -> Option<Unit>` | Run opt when condition is false; `Some(())` otherwise |
| `sequenceResult` | `Array<Result<A,E>> -> Result<Array<A>,E>` | All must be `Ok`; returns first `Err` |
| `mapMResult` | `(Array<A>, A -> Result<B,E>) -> Result<Array<B>,E>` | Map then sequence; short-circuits on first `Err` |
| `forMResult` | `(Array<A>, A -> Result<B,E>) -> Result<Array<B>,E>` | Like `mapMResult` with arguments flipped |

### Worked example: mapMOption short-circuit

```first
import * "Prelude";
import * "Monad";

function safeSqrt(n: Int) -> Option<Int> {
    return if (n < 0) { None() } else { Some(n * n) };
}

interaction main() -> Unit {
    // All elements pass: Some([0, 1, 4, 9])
    let xs1: Array<Int> = [0, 1, 2, 3];
    let r1 = mapMOption(xs1, safeSqrt);
    match r1 {
        Some(arr) => println("all pass: length = " + intToString(arrayLength(arr))),
        None      => println("unexpected None")
    };

    // -1 at index 1 short-circuits: None
    let xs2: Array<Int> = [1, -1, 2];
    let r2 = mapMOption(xs2, safeSqrt);
    match r2 {
        None      => println("short-circuited on -1: None"),
        Some(arr) => println("unexpected Some")
    };

    return;
}
```

### Implementation note: tail recursion, not loops

The `Monad` module functions are implemented using **tail recursion** rather than loops. In First, `loop` is restricted to `interaction` bodies, and `while(cond) { ... }` is not a loop keyword — it parses as a function call and executes the body only once. Pure `function` declarations that need to iterate must use tail recursion. If you are writing your own monad-style traversal, follow the same pattern:

```first
function myTraverseGo<A, B>(
  xs: Array<A>, f: function(A) -> Option<B>,
  i: Int, len: Int, acc: Array<B>
) -> Option<Array<B>> {
  return if (i >= len) {
    Some(acc)
  } else {
    match f(xs[i]) {
      None    => None(),
      Some(v) => myTraverseGo(xs, f, i + 1, len, arrayAppend(acc, v))
    }
  };
}
```

---

## 9. Additional operators

The four infix operators (`>>=`, `>>`, `<$>`, `<*>`) handle sequencing and mapping. The Prelude also exposes several named combinators for common patterns that don't warrant a custom operator but appear often enough to have names.

### `pure` — lifting a plain value into a monad

`pure(x)` wraps `x` in the monad, producing `Some(x)` for `Option` and `Ok(x)` for `Result`. It is the identity case — the starting point for a chain that begins with a known value:

```first
let x: Option<Int> = pure(42);     // Some(42)
let y: Result<Int, String> = pure(7);  // Ok(7)

// Useful as the base of a >>=  chain built from a literal:
function validateLiteral(n: Int) -> Option<Int> {
    return pure(n) >>= requirePositive >>= requireSmall;
}
```

### `<|>` — orElse (alternative)

`a <|> b` tries `a`; if it fails, it tries `b`. Both sides must have the same type. On success the first result is kept; `b` is only evaluated when `a` is `None` or `Err`.

```first
// Fall back to a default parser if the primary one fails
function parseInt(s: String) -> Option<Int>      { ... }
function parseHex(s: String) -> Option<Int>      { ... }

function parseNumber(s: String) -> Option<Int> {
    return parseInt(s) <|> parseHex(s);
}

None() <|> Some(42)     // Some(42)
Some(1) <|> Some(42)    // Some(1)  — first success wins
None()  <|> None()      // None()
```

For `Result`, the left error is discarded when the right side succeeds; if both fail, the right error is returned:

```first
parseIntResult(s) <|> parseHexResult(s)
// Err from parseIntResult is replaced by Err from parseHexResult if both fail
```

### `mapErr` — transform the error value

`mapErr(result, f)` applies `f` to the error inside an `Err`, leaving `Ok` unchanged. Use it to convert between error types or add context to error messages:

```first
function parseAndTag(s: String) -> Result<Int, String> {
    return mapErr(
        parseInt(s),
        function(e: String) -> String { return "parse error: " + e; }
    );
}

// Method-style (equivalent):
parseInt(s).mapErr(function(e: String) -> String { return "parse error: " + e; })
```

`mapErr` is dual to `<$>`: `<$>` transforms the success value, `mapErr` transforms the failure value.

### `getOrElse` — extract with a default

`getOrElse(opt, default)` returns the value inside `Some`, or `default` if the option is `None`. It converts an `Option<A>` into a plain `A`:

```first
let x: Int = getOrElse(Some(42), 0);   // 42
let y: Int = getOrElse(None(), 0);     // 0

// Method-style:
parseAge(s).getOrElse(18)
```

Unlike `>>=`, `getOrElse` terminates the chain — it produces a plain value, not a new `Option`. Use it at the end of a chain when you have a sensible default:

```first
function validatedAge(s: String) -> Int {
    return parseInt(s) >>= requirePositive >>= requireSmall
        |> function(opt: Option<Int>) -> Int { return getOrElse(opt, 0); };
}
```

### Full operator summary

| Operator / function | Type | Reason for existence |
|---|---|---|
| `>>=` | `M<A> → (A → M<B>) → M<B>` | Chain fallible steps; short-circuit on first failure |
| `>>` | `M<A> → M<B> → M<B>` | Sequence steps when the intermediate value is not needed |
| `<$>` | `(A → B) → M<A> → M<B>` | Apply a pure (infallible) function inside a container |
| `<*>` | `M<A→B> → M<A> → M<B>` | Combine two independent computations |
| `pure` | `A → M<A>` | Lift a plain value into the monad; the identity case |
| `<|>` | `M<A> → M<A> → M<A>` | Fallback: try the alternative when the primary fails |
| `mapErr` | `Result<A,E> → (E → F) → Result<A,F>` | Transform the error type without touching success |
| `getOrElse` | `Option<A> → A → A` | Exit the monad with a default; turns `Option` into a plain value |

---

## 11. Operator precedence and associativity

All four operators are **left-associative**. `a >>= f >>= g` groups as `(a >>= f) >>= g`:

```first
// These are equivalent:
parseInt(s) >>= requirePositive >>= requireInRange
((parseInt(s)) >>= requirePositive) >>= requireInRange
```

`<$>` and `<*>` have the same precedence as `>>=` and are also left-associative:
```first
f <$> Some(x) <*> Some(y)
// → apply(fmap(f, Some(x)), Some(y))
```

When mixing operators with arithmetic or comparison, use parentheses:
```first
parseInt(s) >>= function(n: Int) -> Option<Int> { return Some(n + 1); }
// is unambiguous — the lambda body is delimited by ;
```

---

## 12. Full worked example

A command-line tool that reads two numbers and reports their ratio, with full error handling:

```first
import * "Prelude"

function parseInt(s: String) -> Result<Int, String> {
    let n = strToInt(s);
    return if (n == 0 && s != "0") {
        Err("not a number: \"" + s + "\"")
    } else {
        Ok(n)
    };
}

function safeDivide(a: Int, b: Int) -> Result<Int, String> {
    return if (b == 0) { Err("division by zero") } else { Ok(a / b) };
}

// Pure pipeline — fully testable without I/O.
function computeRatio(aStr: String, bStr: String) -> Result<Int, String> {
    return parseInt(aStr)
        >>= function(a: Int) -> Result<Int, String> {
              return parseInt(bStr)
                  >>= function(b: Int) -> Result<Int, String> {
                        return safeDivide(a, b);
                      };
            };
}

interaction main() -> Unit {
    println("Enter numerator:");
    let aStr = readLine();
    println("Enter denominator:");
    let bStr = readLine();

    match computeRatio(aStr, bStr) {
        Ok(ratio) => println("Result: " + intToString(ratio)),
        Err(msg)  => println("Error: " + msg)
    };

    return;
}
```

The entire validation and computation logic sits in `computeRatio`, which is a pure function. The interaction owns only I/O. The chain short-circuits at the first failure — if `aStr` is not a number, `bStr` is not even parsed.

---

## 13. Prelude reference

After `import * "Prelude"`, the following are in scope. The compiler resolves the right overload from the first argument's type:

**Option overloads:**

| Name | Signature | Operator |
|---|---|---|
| `bind` | `(Option<A>, A → Option<B>) → Option<B>` | `>>=` |
| `fmap` | `(A → B, Option<A>) → Option<B>` | `<$>` |
| `apply` | `(Option<A→B>, Option<A>) → Option<B>` | `<*>` |

**Result overloads:**

| Name | Signature | Operator |
|---|---|---|
| `bind` | `(Result<T,E>, T → Result<U,E>) → Result<U,E>` | `>>=` |
| `fmap` | `(A → B, Result<A,E>) → Result<B,E>` | `<$>` |
| `apply` | `(Result<A→B,E>, Result<A,E>) → Result<B,E>` | `<*>` |
| `andThen` | `(Result<T,E>, T → Result<U,E>) → Result<U,E>` | alias for `bind` |
| `mapResult` | `(Result<T,E>, T → U) → Result<U,E>` | non-operator fmap |

**Interaction overloads** (see Chapter 16):

| Name | Signature | Operator |
|---|---|---|
| `bind` | `(Interaction<A>, A → Interaction<B>) → Interaction<B>` | `>>=` |
| `fmap` | `(A → B, Interaction<A>) → Interaction<B>` | `<$>` |

---

## 14. Quick-reference

| Operator / function | Desugaring | When to use |
|---|---|---|
| `>>=` | `bind(m, f)` | Each stage can fail; `f` needs the value from `m` |
| `>>` | `bind(m, function(_) { return n; })` | Each stage can fail; you don't need the value from `m` |
| `<$>` | `fmap(f, m)` | Transform the value inside; transformation cannot fail |
| `<*>` | `apply(mf, ma)` | Combine two independent computations |
| `pure(x)` | `Some(x)` / `Ok(x)` | Lift a plain value into the monad |
| `<\|>` | `orElse(a, b)` | Try `b` when `a` fails; both sides same type |
| `mapErr(r, f)` | — | Transform the error type; `Ok` unchanged |
| `getOrElse(opt, d)` | — | Exit the monad; returns inner value or `d` |

---

## Runnable examples

```bash
# Option chains, Result validation, mixed pipeline:
fir run examples/chapter-15-monadic-operators

# Mixed |> and >>=, dependency injection:
fir run examples/chapter-15b-mixed-pipelines
```

---

*Next: Chapter 16 introduces `Interaction<T>` — a type that makes interactions themselves into first-class values, enabling higher-order functions over effectful callbacks and controlled deferred execution.*

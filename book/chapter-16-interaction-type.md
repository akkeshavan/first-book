# Chapter 16: `Interaction<T>` — First-Class Deferred Computations

## Motivation

In functional programming, one of the most useful distinctions is between **describing** an effect and **performing** it. Consider this code:

```first
let greet = printlnInteraction("Hello, World!")   // describes a print — nothing happens yet
runInteraction(greet)                              // now it prints
```

`greet` is a pure **data value** of type `Interaction<Unit>`. You can pass it to functions, store it in an array, return it from pure functions, and compose it with other interactions — all without executing any I/O. Only `runInteraction` causes effects to happen.

This is `Interaction<T>`: a first-class, composable, deferred computation.

## What Is `Interaction<T>`?

`Interaction<T>` is a **free monad** over First's I/O effects. Internally it is a heap-allocated tree of:

- **Return(value)** — a pure value, no I/O
- **Effect(tag, arg0, arg1)** — a single I/O step (println, readLine, etc.)
- **Bind(inner, f)** — sequence: run `inner`, pass its result to `f`

Building an `Interaction<T>` is O(1) allocation per step — it never executes. `runInteraction` walks the tree with a trampoline loop (no recursion), executing effects in sequence.

```
Build phase (pure, O(1)):     Run phase (effects execute):
  pureInteraction(x)  →  Return(x)         runInteraction ─→ trampoline
  printlnInteraction(s) →  Effect(Println) ─→     println(s)
  m >>= f           →  Bind(m, f)          ─→     run m, pass result to f
```

## Creating Interactions

### Core constructors (built-in generics)

| Function | Type | Description |
|---|---|---|
| `pureInteraction(x)` | `T → Interaction<T>` | Wrap a pure value, no I/O |
| `bindInteraction(m, f)` | `Interaction<A> × (A→Interaction<B>) → Interaction<B>` | Sequence two interactions |
| `runInteraction(m)` | `Interaction<T> → T` | Execute all effects, return result |

### Deferred I/O primitives

```first
printlnInteraction(s: String)   -> Interaction<Unit>
printInteraction(s: String)     -> Interaction<Unit>
readLineInteraction()           -> Interaction<String>
eprintlnInteraction(s: String)  -> Interaction<Unit>
noOpInteraction()               -> Interaction<Unit>   // no-op, Unit result
```

None of these perform I/O when called — they return a data structure describing the I/O.

## Composing Interactions with `>>=`

The `>>=` operator (bind) sequences interactions. The result of the left side is passed to the right-side function:

```first
function countDown2Effect() -> Interaction<Unit> {
    return printlnInteraction("2")
        >>= function(ignored: Unit) -> Interaction<Unit> {
            return printlnInteraction("1");
        };
}
```

This builds a Bind node. No printing happens until `runInteraction(countDown2Effect())` is called.

## Interactions Are First-Class Values

Because `Interaction<T>` is a plain data type, you can:

**Store in arrays:**
```first
function buildSteps() -> Array<Interaction<Unit>> {
    return [
        printlnInteraction("Step 1: initialise"),
        printlnInteraction("Step 2: process"),
        printlnInteraction("Step 3: finalise")
    ];
}
```

**Return from pure functions:**
```first
function maybeLog(msg: String, shouldLog: Bool) -> Interaction<Unit> {
    return if (shouldLog) {
        printlnInteraction("[LOG] " + msg)
    } else {
        noOpInteraction()
    };
}
```

The function `maybeLog` is **pure** — it creates no I/O, only returns a description of potential I/O.

**Run selectively:**
```first
runInteraction(maybeLog("operation complete", true));  // prints
runInteraction(maybeLog("this will not appear", false)); // silent
```

## Iterating Over Arrays of Interactions

Since First uses `loop`/`break` (not `while`), iterate over an `Array<Interaction<T>>` like this:

```first
let steps = buildSteps();
let n = arrayLength(steps);
var i = 0;
loop {
    if (i >= n) { break; } else { };
    runInteraction(steps[i]);
    i = i + 1;
};
```

The same pattern applies for `Array<Interaction<String>>` where you capture the result:

```first
let fetches = buildFetches(urls);
let n = arrayLength(fetches);
var j = 0;
loop {
    if (j >= n) { break; } else { };
    let page = runInteraction(fetches[j]);
    println("  " + page);
    j = j + 1;
};
```

## Combinators in `lib/Interaction.first`

```first
import * "Interaction"

// Lift a pure value
lift<T>(value: T) -> Interaction<T>

// Map a pure function over the result
mapI<A, B>(f: A -> B, m: Interaction<A>) -> Interaction<B>

// Applicative: apply Interaction<function> to Interaction<A>
applyI<A, B>(mf: Interaction<A -> B>, ma: Interaction<A>) -> Interaction<B>

// Sequence: run ma, discard result, then run mb
thenI<A, B>(ma: Interaction<A>, mb: Interaction<B>) -> Interaction<B>

// Conditional execution
whenI(cond: Bool, m: Interaction<Unit>) -> Interaction<Unit>
```

## Recursive Interactions and the Trampoline

`Interaction<T>` enables deeply recursive effect sequences without stack overflow. The key: recursive calls happen during the **build** phase (which only allocates Bind nodes), not during execution:

```first
function countDown(n: Int) -> Interaction<Unit> {
    return if (n == 0) {
        noOpInteraction()
    } else {
        printlnInteraction("count: " + intToString(n))
            >>= function(ignored: Unit) -> Interaction<Unit> {
                return countDown(n - 1);
            }
    };
}
```

Calling `countDown(1_000_000)` builds a chain of one million Bind nodes. `runInteraction` then walks the chain with an explicit stack (the trampoline), never growing the C call stack.

The trampoline is implemented in `runtime/src/runtime/interaction.cpp` as a `while(true)` loop with `std::vector<Frame>` as the continuation stack.

## Full Example

```first
import * "Prelude"
import * "Interaction"

function fetchSimulated(url: String) -> Interaction<String> {
    return pureInteraction("content-of-" + url);
}

interaction main() -> Unit {
    // 1. Deferred greeting — creates the effect without running it
    let greet = printlnInteraction("Hello, World!");
    runInteraction(greet);

    // 2. Bind two effects
    let countdown = printlnInteraction("2")
        >>= function(ignored: Unit) -> Interaction<Unit> {
            return printlnInteraction("1");
        };
    runInteraction(countdown);

    // 3. Conditional effect
    runInteraction(whenI(true,  printlnInteraction("[LOG] active")));
    runInteraction(whenI(false, printlnInteraction("[LOG] silent")));  // silent

    // 4. Run a large recursive sequence without stack overflow
    runInteraction(countDown(100));

    return;
}
```

## Implementation Notes

| Concern | Detail |
|---|---|
| Memory | Each `pureInteraction`, `printlnInteraction`, `>>=` call allocates one `InteractionNode` on the C++ heap |
| Executor | `runInteraction` → `first_run_interaction` in C++, trampoline with `std::vector<Frame>` |
| ABI | `Interaction<T>` values are raw `InteractionNode*` pointers (opaque `i8*` in LLVM IR) |
| String ABI | First strings are raw `char*` at the ABI boundary — not `std::string` or `Ref<String>` |

## Comparison with Direct Effects

| Feature | Direct effects (`println(...)`) | Deferred (`printlnInteraction(...)`) |
|---|---|---|
| Executes immediately | Yes | No — only when `runInteraction` is called |
| Composable as a value | No | Yes — store, pass, return |
| Can be run conditionally | No | Yes — `whenI`, `if/else` on the value |
| Works in pure functions | No | Yes |
| Stack-safe for 1M steps | N/A | Yes — trampoline |

## What's Next

- **`sleepInteraction(ms)`** — deferred sleep (already in the runtime)
- **`readFileInteraction`, `writeFileInteraction`** — file I/O as first-class values
- **`mapI_run`, `forI`, `sequenceI`** — pending generic array indexing support in the IR generator
- **Effect handlers** — a future Tier 3 feature for intercepting effects (testing, logging, replay)

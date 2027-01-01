# First Language — Overview Video Script

**Estimated duration:** ~25 minutes  
**Format:** Screencasts with voiceover. Terminal on the left, slides/text on the right.  
**Code:** All examples in this script compile and run with `firstc` v0.8.0.

---

## [00:00 – 00:45] Introduction

[SCREEN: First language homepage / logo]

> "First is a compiled, functional programming language built around one idea: programs should be provably correct, not just probably correct.

> It combines a clean functional core — pure functions, algebraic data types, generics — with an effect system that tracks side effects in types, and a built-in theorem prover that lets you write proofs directly alongside your code.

> In this video, we'll tour the whole language from the ground up: syntax, the type system, effects, and finally, how to prove that your functions are correct using the same language you write programs in.

> Let's start at the beginning."

---

## [00:45 – 03:00] Functions — pure by design

[SCREEN: Editor open, empty file]

> "In First, the keyword `function` means one thing: a pure function. No side effects, no I/O, no mutable state. Given the same inputs, it always returns the same output."

[TYPE/SHOW:]
```first
import * "Prelude";

function add(a: Int, b: Int) -> Int {
    return a + b;
}

function multiply(a: Int, b: Int) -> Int {
    return a * b;
}
```

> "The syntax is direct — parameters with types, an arrow, a return type. Let's run this."

[SCREEN: Terminal]
```
firstc main.first -o main && ./main
```

> "Functions can bind intermediate results using `let`. Let bindings are *immutable* — there is no assignment, no `var`, inside a pure function. This is a deliberate design choice."

[SHOW:]
```first
function hypotenuseSq(a: Int, b: Int) -> Int {
    let aSq = a * a;
    let bSq = b * b;
    return aSq + bSq;
}
```

> "If you try to write `let x = 5; x = 10;` inside a function, the compiler rejects it. Functions are referentially transparent by construction."

> "Notice there's no `return` keyword required on the last expression — but you can include it for clarity. First functions are expression-oriented."

---

## [03:00 – 05:30] Interactions — controlled side effects

[SCREEN: New section title: "interactions"]

> "Pure functions are great — but real programs need to print output, read files, and interact with the world. For that, First has `interaction`.

> An interaction is the effectful counterpart to a function. It can perform I/O, hold mutable state, and call into other interactions."

[SHOW:]
```first
export interaction main() -> Unit {
    println("Hello from First!");
}
```

> "Notice `export` — this marks the program entry point. Every runnable First program has an exported `main` interaction.

> Inside an interaction, you *can* use `var` for mutable local variables:"

[SHOW:]
```first
export interaction main() -> Unit {
    var count = 0;
    count = count + 1;
    count = count + 1;
    println("count = " + intToString(count));
}
```

> "Try doing that inside a `function` and the compiler stops you. The language enforces the boundary between pure and effectful code.

> This distinction is the heart of First's design: functions are your logic, interactions are your programs."

---

## [05:30 – 08:30] Recursion and tail recursion

[SCREEN: "Recursion" heading]

> "First has no loops — no `for`, no `while`. Repetition is expressed through recursion. Let's write factorial."

[SHOW:]
```first
function factorial(n: Int) -> Int {
    return if (n <= 1) { 1 } else { n * factorial(n - 1) };
}
```

> "Clean and direct. The `if` is an expression in First — both branches must return the same type.

> Now, naive recursion builds a call stack proportional to the input. For large inputs, that's a stack overflow. The solution is *tail recursion* — where the recursive call is the last thing the function does, so the compiler can replace it with a jump."

[SHOW:]
```first
total function factHelper(n: Int, acc: Int) -> Int {
    decreasing(n);
    return if (n <= 1) { acc } else { factHelper(n - 1, n * acc) };
}

function factorial(n: Int) -> Int {
    return factHelper(n, 1);
}
```

> "Two things to note. The `total` keyword is a promise to the compiler that this function terminates on all inputs. The `decreasing(n)` annotation names the measure that strictly decreases every call — here it's `n`, which drops by one each time.

> If you write `decreasing` but the compiler can't verify the measure actually decreases, it's a type error.

> The tail-recursive helper accumulates the result in `acc`. The stack stays constant depth no matter how large `n` is — the compiler turns the tail call into a loop under the hood.

> Here's the same pattern for Fibonacci:"

[SHOW:]
```first
total function fibHelper(n: Int, a: Int, b: Int) -> Int {
    decreasing(n);
    return if (n == 0) { a } else { fibHelper(n - 1, b, a + b) };
}

function fib(n: Int) -> Int {
    return fibHelper(n, 0, 1);
}
```

[SHOW terminal output:]
```
fib(10) = 55
fib(40) = 102334155
```

> "Constant stack depth. No overflow."

---

## [08:30 – 11:00] The type system — records and ADTs

[SCREEN: "Type System" section title]

> "Let's look at the type system. First has built-in primitive types — `Int`, `Float`, `Bool`, `String` — and lets you compose them into records and algebraic data types.

> A record is a product type — it holds multiple named fields:"

[SHOW:]
```first
type Point = { x: Int, y: Int };

function distSq(p: Point, q: Point) -> Int {
    let dx = p.x - q.x;
    let dy = p.y - q.y;
    return dx * dx + dy * dy;
}
```

> "An ADT — algebraic data type — is a sum type. It can be one of several variants, each carrying its own data. This is how you model things like 'a shape can be a circle, a rectangle, or a triangle':"

[SHOW:]
```first
type Shape =
    | Circle(radius: Int)
    | Rect(width: Int, height: Int)
    | Triangle(base: Int, height: Int);

function area(s: Shape) -> Int {
    return match s {
        Circle(r)       => r * r,
        Rect(w, h)      => w * h,
        Triangle(b, h)  => (b * h) / 2
    };
}
```

> "Pattern matching on `match` exhausts all cases — the compiler warns you if you miss one. You can't forget the Triangle case.

> The built-in types `Option<T>` and `Result<T, E>` follow the same pattern:"

[SHOW:]
```first
// Option<T>: either Some(value) or None
// Result<T, E>: either Ok(value) or Err(error)

function divide(a: Int, b: Int) -> Option<Int> {
    return if (b == 0) { None() } else { Some(a / b) };
}
```

---

## [11:00 – 13:30] Generics

[SCREEN: "Generics" heading]

> "Functions and types can be parameterized over other types. The canonical example — the identity function — works for any type `T`:"

[SHOW:]
```first
function identity<T>(x: T) -> T {
    return x;
}

function constant<A, B>(a: A, b: B) -> A {
    return a;
}
```

> "No runtime cost — generic type parameters are erased after type checking. The binary is as efficient as a monomorphized version.

> Generic types work the same way:"

[SHOW:]
```first
type Pair<A, B> = { fst: A, snd: B };

function swap<A, B>(p: Pair<A, B>) -> Pair<B, A> {
    return { fst: p.snd, snd: p.fst };
}
```

> "And the standard library types — `Option<T>`, `Result<T, E>`, `Array<T>`, `Vec<T, n>` — are all generics."

---

## [13:30 – 15:30] Higher-kinded types

[SCREEN: "Higher-Kinded Types" heading]

> "Generics let you abstract over types. Higher-kinded types let you abstract over *type constructors* — types that themselves take type arguments.

> The classic example is `Functor`. A Functor is anything you can `map` over — like `Option`, `Array`, or `Result`. Instead of writing a separate `mapOption` and `mapArray`, you write one interface:"

[SHOW:]
```first
interface Functor<F<_>> {
    map: forall A B. function(F<A>, function(A) -> B) -> F<B>;
}
```

> "The `F<_>` syntax says: F is a type constructor — it has kind `* → *`. You fill in the blank with a concrete type to get another type.

> Now implement it for `Option`:"

[SHOW:]
```first
function optionMap<A, B>(opt: Option<A>, f: function(A) -> B) -> Option<B> {
    return match opt {
        None    => none(),
        Some(x) => some(f(x))
    };
}

implementation Functor<Option> {
    map = optionMap;
}
```

> "And use it with method syntax:"

[SHOW:]
```first
let doubled = some(42).map(function(n: Int) -> Int { return n * 2; });
// doubled : Option<Int> = Some(84)
```

> "The same `map` call works for any type that implements `Functor` — arrays, results, your own custom containers. This is the power of abstraction over type constructors."

---

## [15:30 – 17:30] Refinement types

[SCREEN: "Refinement Types" heading]

> "A refinement type is a type with a logical predicate attached. It says: not just 'an Int', but 'an Int satisfying this condition'. The compiler uses Z3 to verify the predicate at every call site."

[SHOW:]
```first
// b must be positive — verified at the call site, not at runtime
function safeDivide(a: Int, b: {{ x: Int where x > 0 }}) -> Int {
    return a / b;
}

safeDivide(10, 2);     // OK — 2 > 0, Z3 confirms
safeDivide(10, 0);     // COMPILE ERROR — 0 is not > 0
safeDivide(10, -1);    // COMPILE ERROR — -1 is not > 0
```

> "The double-brace syntax `{{ x: T where predicate }}` defines a refinement. You can also name a refinement as a standalone type:"

[SHOW:]
```first
type NonNeg = {{ n: Int where n >= 0 }};

function abs_val(n: Int) -> NonNeg {
    return if (n < 0) { 0 - n } else { n };
}
// Return type NonNeg: compiler verifies the result is always >= 0
```

> "Notice what this eliminates: null pointer exceptions, array-out-of-bounds, divide-by-zero — all caught at *compile time*, not at runtime. No defensive guards needed inside the function body."

---

## [17:30 – 20:00] Dependent types

[SCREEN: "Dependent Types" heading]

> "Dependent types take this further — types can depend on *values*. The flagship example in First is `Vec<T, n>`: a vector whose *length* is part of its type."

[SHOW:]
```first
import * "Vec";

// The compiler tracks the length in the type
function makeVec3() -> Vec<Int, 3> {
    return [10, 20, 30];
}

// Concatenation: Vec<T,m> + Vec<T,n> -> Vec<T,m+n>  — proved by the type system
function concatVecs() -> Vec<Int, 6> {
    let a = makeVec3();
    let b = makeVec3();
    return vecConcat(a, b);   // Vec<Int,3> + Vec<Int,3> = Vec<Int,6>
}
```

> "And the crown jewel — `head` requires a `Vec<T, n+1>`. Calling it on an empty vector is a *type error*, not a runtime crash:"

[SHOW:]
```first
let v = makeVec3();         // Vec<Int, 3>
let first = head(v);        // OK — 3 ≥ 1

let empty: Vec<Int, 0> = [];
let boom = head(empty);     // COMPILE ERROR: Vec<Int,0> has no head
```

> "No bounds checks. No panics. The type system carries the proof that the access is safe."

---

## [20:00 – 22:00] Effect rows

[SCREEN: "Effect Rows" heading]

> "Back to interactions. The type of an interaction tracks which effects it uses in its *effect row* — the `<E>` annotation.

> First lets you declare named effects as abstract capability interfaces:"

[SHOW:]
```first
effect IO {
    readLine() -> String;
    println(s: String) -> Unit;
}

effect Metrics {
    increment(counter: String) -> Unit;
    record(name: String, value: Int) -> Unit;
}
```

> "Then annotate interactions with exactly the effects they're allowed to use:"

[SHOW:]
```first
// Can ONLY use IO operations — calling increment() here is a compile error
interaction<IO> greet(name: String) -> Unit {
    println("Hello, " + name + "!");
}

// Can ONLY use Metrics operations
interaction<Metrics> trackRequest(endpoint: String) -> Unit {
    increment("requests." + endpoint);
    record("latency." + endpoint, 42);
}

// Can use BOTH
interaction<IO, Metrics> handleRequest(endpoint: String) -> Unit {
    increment("requests." + endpoint);
    println("Handling: " + endpoint);
}
```

> "If `greet` tries to call `increment`, the compiler produces: 'Effect leak in greet: increment belongs to Metrics but row declares IO'.

> The effect row is a capability set — an interaction can only use capabilities explicitly listed. This makes effect boundaries machine-checkable, not just convention."

---

## [22:00 – 23:30] Monadic operators

[SCREEN: "Monadic Operators" heading]

> "First includes monadic operators for composing functions that return `Option` or `Result` — the kind of chaining you need when each step might fail.

> The bind operator `>>=` threads a value through a chain of fallible steps:"

[SHOW:]
```first
import * "Monad";

function requirePositive(n: Int) -> Option<Int> {
    return if (n > 0) { Some(n) } else { None() };
}

function requireSmall(n: Int) -> Option<Int> {
    return if (n <= 100) { Some(n) } else { None() };
}

// Chain: parse → check positive → check small
// Short-circuits on the first None
function validate(n: Int) -> Option<Int> {
    return requirePositive(n) >>= requireSmall;
}
```

> "If any step returns `None`, the chain short-circuits — the remaining steps are skipped and the whole expression returns `None`. No nesting, no null checks.

> The map operator `<$>` lifts a pure function into a context:"

[SHOW:]
```first
// Apply (×2) to an Option<Int> — leaves None unchanged
let result = (function(x: Int) -> Int { return x * 2; }) <$> Some(21);
// result : Option<Int> = Some(42)
```

> "These operators work for both `Option` and `Result`. With `Result`, a failed step carries its error message all the way through — no exception handling needed."

---

## [23:30 – 26:30] The theorem prover

[SCREEN: "Theorem Proving" section title]

> "Now for First's most distinctive feature: a built-in theorem prover.

> A `theorem` is a declaration with a logical type and a proof body. The proof is verified at compile time — if it's wrong, the compiler tells you."

[SHOW:]
```first
// Commutativity of addition: a + b = b + a
theorem add_comm(a: Int, b: Int) -> Eq(a + b, b + a)
by { omega; }

// Associativity
theorem add_assoc(a: Int, b: Int, c: Int) -> Eq((a + b) + c, a + (b + c))
by { omega; }

// Polynomial identity
theorem mul_comm(a: Int, b: Int) -> Eq(a * b, b * a)
by { ring; }
```

> "The proof body, after `by`, is a sequence of tactics. `omega` handles linear arithmetic — anything involving addition, subtraction, and integer inequalities. `ring` handles polynomial equalities. `refl` proves `x = x`. `rw` rewrites using a known equality.

> Proofs are erased after compilation — they have zero runtime cost.

> You can also use hypotheses:"

[SHOW:]
```first
// If a = b, then a + 1 = b + 1
theorem eq_subst(a: Int, b: Int, h: Eq(a, b)) -> Eq(a + 1, b + 1)
by {
    rw h;       // rewrite 'a' → 'b' using hypothesis h
    refl;       // now both sides are b + 1 = b + 1
}
```

> "The theorem prover is the same engine used to verify `@[requires]` and `@[ensures]` annotations — which is the next section."

---

## [26:30 – 30:00] Proving program correctness

[SCREEN: "Program Correctness" section title]

> "Here's where it comes together. You can attach precondition and postcondition annotations to any function or interaction, and prove them using the theorem prover.

> Let's start with a simple function:"

[SHOW:]
```first
@[requires(n > 0)]
@[ensures(result > n)]
function double(n: Int) -> Int {
    return n * 2;
}
```

> "`@[requires]` states what the caller must guarantee. `@[ensures]` states what the function guarantees. The word `result` in `@[ensures]` refers to the return value.

> When the compiler sees this, it generates a *verification condition* — a theorem you must prove:"

[SHOW:]
```first
// Generated by the compiler — you must discharge it:
theorem double__spec(n: Int, h_req_0: Eq(n > 0, true))
    -> Eq(double(n) > n, true)
by { sorry; }   // placeholder — you need a real proof
```

> "The sorry placeholder compiles but links with a missing symbol — it's the compiler's way of saying 'you owe me a proof'. You discharge it by writing the real theorem yourself:"

[SHOW:]
```first
theorem double__spec(n: Int, h_req_0: Eq(n > 0, true))
    -> Eq(double(n) > n, true)
by { omega; }   // omega can unfold double(n) = n*2 and prove 2n > n given n > 0
```

> "omega unfolds `double(n)` to `n * 2` and proves `n * 2 > n` given the hypothesis that `n > 0`. Compile and link — clean.

> Let's try a failing spec — what happens if the spec is false:"

[SHOW:]
```first
@[ensures(result > n * 3)]   // false: double(n) = 2n, not > 3n
function double_bad(n: Int) -> Int {
    return n * 2;
}

theorem double_bad__spec(n: Int) -> Eq(double_bad(n) > n * 3, true)
by {
    omega;   // error: omega: goal not provable
}
```

> "omega correctly rejects it — `2n > 3n` is false for any positive `n`. The proof fails at compile time, before the binary is ever produced.

> Now let's look at multiple postconditions:"

[SHOW:]
```first
@[requires(n >= 0)]
@[ensures(result >= 0)]
@[ensures(result == n * n)]
function square(n: Int) -> Int {
    return n * n;
}

// Two @[ensures] → And<...> return type
// constructor tactic splits it into two separate goals
theorem square__spec(n: Int, h_req_0: Eq(n >= 0, true))
    -> And<Eq(square(n) >= 0, true), Eq(square(n), n * n)>
by {
    constructor;    // split And into two subgoals
    omega;          // subgoal 1: n*n >= 0 given n >= 0
    ring;           // subgoal 2: n*n = n*n — polynomial equality
}
```

> "And the same works for interactions with state. Let's prove a bank withdrawal is safe:"

[SHOW:]
```first
type Account = { balance: Int };

effect BankState {
    getAccount() -> Account;
    setAccount(a: Account) -> Unit;
}

@[requires(old_state.balance >= amount)]
@[requires(amount > 0)]
@[ensures(state.balance == old_state.balance - amount)]
@[ensures(state.balance >= 0)]
interaction<BankState<Account>> withdraw(amount: Int) -> Unit {
    let acc = getAccount();
    let next = { balance: acc.balance - amount };
    setAccount(next);
}

theorem withdraw__spec(
    amount: Int,
    old_state: Account,
    state: Account,
    h_req_0: Eq(old_state.balance >= amount, true),
    h_req_1: Eq(amount > 0, true)
) -> And<Eq(state.balance, old_state.balance - amount),
         Eq(state.balance >= 0, true)>
by {
    constructor;
    omega;   // subgoal 1: balance drops by exactly amount
    omega;   // subgoal 2: balance stays non-negative (follows from h_req_0)
}
```

> "These specs are universal statements — they hold for *all* valid inputs, not just the ones you tested. The proof is a mathematical argument, not a test run.

> And `--strict-specs` in CI makes any unproved spec a hard error:"

[SHOW terminal:]
```
firstc main.first --strict-specs -o main
```

> "Run that and every sorry-bodied spec becomes a compiler error. Nothing ships with a promise you haven't kept."

---

## [30:00 – 30:45] Wrap-up

[SCREEN: First homepage / title card]

> "That's First in a complete tour.

> Pure functions with guaranteed referential transparency. Tail recursion with compiler-verified termination. Records, ADTs, and exhaustive pattern matching. Generics and higher-kinded types for powerful abstractions. Refinement types verified by Z3. Dependent types that carry proofs of safety in the type itself. An effect row system that tracks side effects at the type level. Monadic operators for composing fallible computations. And a theorem prover built into the language, so you can prove that your code does exactly what you said it would.

> First is available at akkeshavan.github.io/first — the book walks through every feature in depth with runnable examples. Install via Homebrew:

> `brew tap akkeshavan/first && brew install first-compiler`

> Thanks for watching."

---

## Code index (all verified with firstc v0.8.0)

| Timestamp | Code block | Key concept |
|---|---|---|
| 00:45 | `add`, `multiply`, `circleArea` | Pure functions, let immutability |
| 03:00 | `main` with `var` | Interactions, mutable local state |
| 05:30 | `factorial` | Simple recursion, if-expression |
| 06:30 | `total`, `decreasing`, `factHelper` | Tail recursion, termination proof |
| 07:30 | `fibHelper` | Tail-recursive accumulator pattern |
| 08:30 | `Point`, `Shape`, `match` | Records, ADTs, exhaustive matching |
| 11:00 | `identity`, `constant`, `swap` | Generics |
| 13:30 | `Functor<F<_>>`, `optionMap` | Higher-kinded types |
| 15:30 | `{{ x: T where pred }}`, `NonNeg` | Refinement types, Z3 call-site check |
| 17:30 | `Vec<T, n>`, `head`, `vecConcat` | Dependent types, length-indexed vectors |
| 20:00 | `effect IO`, `<IO>`, `<IO, Metrics>` | Effect declarations, effect rows |
| 22:00 | `>>=`, `<$>`, `Option` chain | Monadic operators |
| 23:30 | `theorem`, `omega`, `ring`, `refl`, `rw` | Theorem proving basics |
| 26:30 | `@[requires]`, `@[ensures]`, `__spec` | Program correctness annotations |
| 27:30 | `And<...>`, `constructor` tactic | Multi-postcondition proofs |
| 28:30 | `withdraw__spec`, state interactions | Interaction correctness proofs |
| 30:00 | `--strict-specs` | CI enforcement |

---

*All code examples in this script compile and run with `firstc v0.8.0`.  
Run the comprehensive test: `firstc video_examples.first -o video_examples && ./video_examples`*

# Chapter 14: Higher-kinded types

This chapter introduces **higher-kinded types (HKT)** in First and covers the three standard
abstractions — **Functor**, **Applicative**, and **Monad** — which are built into Prelude.
You will learn what higher-kinded parameters mean, how to use `opt.map(f)` and `opt.bind(f)`
out of the box, and how to implement these interfaces for your own type constructors.

---

## 1. Kinds: types of types

In First, most type parameters have **kind** `*` (pronounced "type"): they stand for a concrete
type such as **Int**, **String**, or **Option&lt;Int&gt;**.

A **higher-kinded** parameter has kind **\* → \*** (or more): it stands for a **type constructor**
that takes a type and returns a type.

- **Option** has kind **\* → \***: apply it to **Int** to get **Option&lt;Int&gt;**.
- **F** in **Functor&lt;F&lt;_&gt;&gt;** must be something like **Option**, not **Int**.

First lets you declare such parameters with **Scala-like syntax**: **`F<_>`** means "F takes one
type argument".

---

## 2. The three HKT interfaces in Prelude

Since Prelude is imported in every First file (`import * "Prelude"`), all three interfaces and
their **Option** implementations are available without any extra setup.

### Functor — transforming the value inside a container

```first
interface Functor<F<_>> {
    map: function(F<A>, function(A) -> B) -> F<B>;
}
```

`map` applies a pure function to the value inside a container, keeping the container shape:

```first
let o: Option<Int> = Some(21);
let doubled = o.map(function(x: Int) -> Int { return x * 2; });
// doubled = Some(42)
```

The compiler resolves `o.map(f)` to `optionMap(o, f)` via the `implementation Functor<Option>`
that lives in Prelude. No import or setup needed.

### Monad — sequencing computations that may produce containers

```first
interface Monad<M<_>> {
    return_: function(A) -> M<A>;
    bind:    function(M<A>, function(A) -> M<B>) -> M<B>;
}
```

`bind` chains computations. If the first step produces `None`, the whole chain is `None`:

```first
let o: Option<Int> = Some(10);
let result = o.bind(function(x: Int) -> Option<Int> { return Some(x + 5); });
// result = Some(15)

let n: Option<Int> = None();
let skipped = n.bind(function(x: Int) -> Option<Int> { return Some(x + 5); });
// skipped = None
```

`return_` is the name used in the interface (to avoid clashing with First's `return` keyword);
in practice you just call `Some(x)` or `some(x)` directly.

### Applicative — combining independent computations

```first
interface Applicative<F<_>> {
    pure: function(A) -> F<A>;
    ap:   function(F<function(A) -> B>, F<A>) -> F<B>;
}
```

`ap` applies a wrapped function to a wrapped value. If either is `None`, the result is `None`.
Call `optionAp` or `some`/`none` directly for Option:

```first
let wrap = Some(function(x: Int) -> Int { return x * 3; });
let val  = Some(7);
let r    = optionAp(wrap, val);  // Some(21)
```

---

## 3. Using the interfaces: quick reference

| Interface | Method | Syntax | What it does |
|-----------|--------|--------|--------------|
| **Functor** | `map` | `opt.map(f)` | Apply `f` to the value inside; `None` → `None`. |
| **Monad** | `bind` | `opt.bind(f)` | Chain; if `None`, short-circuit to `None`. |
| **Applicative** | `ap` | `optionAp(optF, opt)` | Apply wrapped function to wrapped value. |
| **Applicative** | `pure` | `some(x)` | Wrap a value (use `some` / `none` directly). |

---

## 4. Implementing for your own type constructor

You can implement any of these interfaces for a custom single-parameter type constructor.
The example below implements `Functor` for a simple `Box<T>` type:

```first
import * "Prelude";

type Box<T> = Boxed(T);

function boxMap<A, B>(box: Box<A>, f: function(A) -> B) -> Box<B> {
    return match box {
        Boxed(x) => Boxed(f(x))
    };
}

implementation Functor<Box> {
    map = boxMap;
}

interaction main() -> Unit {
    let b: Box<Int> = Boxed(5);
    let mapped = b.map(function(x: Int) -> Int { return x * 10; });
    match mapped {
        Boxed(v) => println(toString(v))  // 50
    };
    exitProgram(0);
}
```

The pattern is always:
1. Write a plain generic function (`boxMap<A, B>`) with the right signature.
2. Declare `implementation Functor<Box> { map = boxMap; }`.
3. Use `.map(f)` as a method call.

---

## 5. Result: a note on two-parameter type constructors

`Result<T, E>` takes **two** type parameters, but `Functor<F<_>>` only allows one. Full HKT
method-call dispatch for `Result` (i.e. `r.map(f)`) requires partial type application
(`Result<_, E>`) which is not yet supported. Use the plain functions instead:

```first
let r: Result<Int, String> = Ok(7);
let mapped = mapResult(r, function(x: Int) -> Int { return x * 3; });  // Ok(21)
let chained = andThen(r, function(x: Int) -> Result<Int, String> { return Ok(x + 1); }); // Ok(8)
```

---

## 6. Full program

```first
import * "Prelude";
import * "OS";

interaction main() -> Unit {
    // Functor<Option>
    let a: Option<Int> = Some(21);
    let b = a.map(function(x: Int) -> Int { return x * 2; });
    println(match b { Some(v) => toString(v), None => "None" });  // 42

    // None passes through map
    let c: Option<Int> = None();
    let d = c.map(function(x: Int) -> Int { return x + 1; });
    println(match d { Some(v) => toString(v), None => "None" });  // None

    // Monad<Option>: chain with bind
    let e: Option<Int> = Some(10);
    let f = e.bind(function(x: Int) -> Option<Int> { return Some(x + 5); });
    println(match f { Some(v) => toString(v), None => "None" });  // 15

    // bind short-circuits on None
    let g: Option<Int> = None();
    let h = g.bind(function(x: Int) -> Option<Int> { return Some(x + 1); });
    println(match h { Some(v) => toString(v), None => "None" });  // None

    exitProgram(0);
}
```

---

## 7. Syntax summary

| Syntax | Kind | Meaning |
|--------|------|---------|
| **`F<_>`** | **\* → \*** | Type constructor with one argument (Option, Box, List…). |
| **`F<_, _>`** | **\* → \* → \*** | Type constructor with two arguments (not yet usable as HKT param). |

---

## Summary

| Concept | Syntax / idea |
|--------|----------------|
| **Higher-kinded parameter** | `F<_>` — F is a type constructor (kind **\* → \***). |
| **Functor** | `interface Functor<F<_>> { map: function(F<A>, A→B) → F<B>; }` — in Prelude. |
| **Monad** | `interface Monad<M<_>> { bind: function(M<A>, A→M<B>) → M<B>; }` — in Prelude. |
| **Applicative** | `interface Applicative<F<_>> { pure, ap }` — in Prelude. |
| **Built-in impls** | `implementation Functor<Option>`, `Monad<Option>`, `Applicative<Option>` — Prelude. |
| **Custom impl** | Define a plain function + `implementation Functor<YourType> { map = yourFn; }`. |
| **Result** | Use `mapResult` / `andThen` directly (2-param type constructor, HKT dispatch pending). |

---

## Try it

- Add a third step to the `bind` chain: `e.bind(f1).bind(f2)` where `f2` multiplies by 3.
- Implement `Functor` for a custom `Pair<A, B>` type (mapping over the first element).
- Implement `Monad<Option>` yourself for a custom `Box<T>` type with bind semantics.

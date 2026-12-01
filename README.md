# First Programming Language — Book & Examples

> **Full documentation, install guide, and 24-chapter book:**
> **[akkeshavan.github.io/first-book](https://akkeshavan.github.io/first-book)**

---

**First** is a compiled, functional-first programming language with a built-in theorem prover. Write pure functions, prove them correct, and compile to native binaries — all in the same source file, with no external proof tool.

## Highlights

- **Native performance** — compiles to optimised LLVM IR; proofs are erased at compile time, zero runtime overhead
- **Built-in theorem prover** — `ring`, `omega`, `linarith`, `simp`, `induction`, `cases`, `calc` tactics built into the language
- **Refinement types** — `{x: T | predicate}` constraints checked at call sites by Z3; no runtime assertions needed
- **Dependent types** — length-indexed `Vec<T, n>`, `Fin<n>`, sigma types, universe polymorphism
- **Effects made explicit** — pure `function` vs side-effecting `interaction` enforced by the type system; no monads, no discipline required
- **Higher-kinded types** — `Functor<F<_>>`, `Monad<M<_>>` and friends
- **Type class inheritance** — `class Monoid<A> extends Semigroup<A>`; ancestor chain resolved automatically
- **Custom infix notation** — `infixl 70 ||| := orElse`
- **Classical logic** — `funext`, `propext`, `classical_em`, `by_contradiction` in `Classical.first`
- **AI-powered errors** — `--ai-errors` flag explains type errors in plain English via Claude, GPT-4o, DeepSeek, or Kimi
- **Package manager** — `fir new`, `fir build`, `fir run`, `fir install`

## Install

**macOS (Homebrew)**
```bash
brew tap akkeshavan/first
brew install first-compiler
```

**Linux (x86_64 / arm64)**
```bash
curl -sSfL https://raw.githubusercontent.com/akkeshavan/first/main/scripts/install-linux.sh | bash
```

Verify:
```bash
firstc --version   # first compiler 0.3.2
fir new hello && cd hello && fir run
```

## Quick example

```first
// Pure function
function factorial(n: Int) -> Int {
  return if (n <= 0) { 1 } else { n * factorial(n - 1) };
}

// Prove it correct — same language, same file
theorem factorial_pos(n: Int) -> Eq(factorial(n) > 0, true) by {
  induction n;
  ring;
}

// Refinement type: division can't take zero
function safeDivide(a: Float, b: {x: Float | x != 0.0}) -> Float {
  return a / b;
}
```

## This repository

| Path | Contents |
|------|----------|
| `book/` | 24 chapters + 6 appendices (Markdown source) |
| `examples/` | Runnable `fir` projects for each chapter |
| `index.html` | GitHub Pages landing page |

## Book contents

**Part I — First as a Programming Language** (chapters 1–15)
Getting started, functions, modules, types, control flow, records, generics, recursion, interfaces, arrays, date/math, dependent types, refinement types, higher-kinded types, building libraries.

**Part II — First as a Theorem Prover** (chapters 16–24)
Intro to theorem proving, basic tactics, advanced tactics, proving programs, axioms, math stdlib, type classes in proofs, contributing to first-mathlib, termination and total functions.

**Appendices A–F**: math functions, ArrayBuf, monadic operators, type reference, concurrency/async, JSON parser case study.

## Ecosystem

| Repo | Description |
|------|-------------|
| [akkeshavan/first](https://github.com/akkeshavan/first) | Compiler, standard library, `fir` package manager |
| [akkeshavan/first-book](https://github.com/akkeshavan/first-book) | This repo — book source and examples |
| [akkeshavan/first-mathlib](https://github.com/akkeshavan/first-mathlib) | Formally stated mathematics (20+ domains) |
| [akkeshavan/first-examples](https://github.com/akkeshavan/first-examples) | Standalone example applications |

## More information

[**akkeshavan.github.io/first-book**](https://akkeshavan.github.io/first-book) — full language description, interactive install guide, and complete book table of contents.

# Appendix I: Standard Library Reference

A complete reference for every built-in function and stdlib module in First, with one example snippet per function. Built-ins need no import. Everything else is imported by module name.

---

## 1. Built-in functions (no import needed)

These functions are always in scope. No `import` statement is required.

### 1.1 Output

**`println(s: String) -> Unit`** — write a line to stdout.

```first
interaction main() -> Unit {
  println("Hello, First!");
  println("Value: " + intToString(42));
}
```

### 1.2 Type conversions

**`intToString(n: Int) -> String`** — convert an integer to its decimal string.

```first
interaction main() -> Unit {
  let s = intToString(42);
  println(s); // "42"
}
```

**`floatToString(x: Float) -> String`** — convert a float to its string representation.

```first
interaction main() -> Unit {
  let s = floatToString(3.14);
  println(s); // "3.14"
}
```

**`stringToInt(s: String) -> Int`** — parse a decimal string to `Int`. Returns `0` on failure.

```first
interaction main() -> Unit {
  let n = stringToInt("123");
  println(intToString(n)); // 123
}
```

**`stringToFloat(s: String) -> Float`** — parse a string to `Float`. Returns `0.0` on failure.

```first
interaction main() -> Unit {
  let x = stringToFloat("2.718");
  println(floatToString(x)); // 2.718
}
```

**`boolToString(b: Bool) -> String`** — `"true"` or `"false"`.

```first
interaction main() -> Unit {
  println(boolToString(1 == 1)); // "true"
}
```

### 1.3 Array built-ins

**`arrayLength(arr: Array<T>) -> Int`** — number of elements in the array.

```first
interaction main() -> Unit {
  let xs = [10, 20, 30];
  println(intToString(arrayLength(xs))); // 3
}
```

**`insertAt(arr: Array<T>, value: T, index: Int) -> Option<Array<T>>`** — return a new array with `value` inserted at `index`. Returns `None` if `index` is out of bounds.

```first
interaction main() -> Unit {
  let xs = [1, 2, 3];
  match insertAt(xs, 99, 1) {
    Some(ys) => println(intToString(ys[1])), // 99
    None     => println("out of bounds")
  }
}
```

**`deleteAt(arr: Array<T>, index: Int) -> Option<Array<T>>`** — return a new array with the element at `index` removed. Returns `None` if out of bounds.

```first
interaction main() -> Unit {
  let xs = [1, 2, 3];
  match deleteAt(xs, 1) {
    Some(ys) => println(intToString(arrayLength(ys))), // 2
    None     => println("out of bounds")
  }
}
```

**`filter(arr: Array<T>, pred: function(T) -> Bool) -> Array<T>`** — keep only elements satisfying `pred`.

```first
interaction main() -> Unit {
  let evens = filter([1,2,3,4,5], function(x: Int) -> Bool { return x % 2 == 0; });
  println(intToString(arrayLength(evens))); // 2
}
```

**`reduce(arr: Array<T>, init: U, f: function(U, T) -> U) -> U`** — left fold.

```first
interaction main() -> Unit {
  let sum = reduce([1,2,3,4,5], 0, function(acc: Int, x: Int) -> Int { return acc + x; });
  println(intToString(sum)); // 15
}
```

**`reduceRight(arr: Array<T>, init: U, f: function(U, T) -> U) -> U`** — right fold (processes from last element to first).

```first
interaction main() -> Unit {
  let rev = reduceRight([1,2,3], [], function(acc: Array<Int>, x: Int) -> Array<Int> {
    match insertAt(acc, x, arrayLength(acc)) {
      Some(a) => a,
      None    => acc
    }
  });
  println(intToString(rev[0])); // 3
}
```

**`arrayTake(arr: Array<T>, n: Int) -> Array<T>`** — first `n` elements (or all if `n >= length`).

```first
interaction main() -> Unit {
  let xs = arrayTake([1,2,3,4,5], 3);
  println(intToString(arrayLength(xs))); // 3
}
```

**`arrayDrop(arr: Array<T>, n: Int) -> Array<T>`** — all elements after the first `n`.

```first
interaction main() -> Unit {
  let xs = arrayDrop([1,2,3,4,5], 2);
  println(intToString(xs[0])); // 3
}
```

---

## 2. Prelude (auto-imported)

`Prelude` is imported automatically. It defines `Option<T>`, `Result<T,E>`, refined types `Nat` and `Pos`, and the monadic operator helpers.

### 2.1 Refined types

**`type Nat = {{ n: Int where n >= 0 }}`** — non-negative integer, checked by Z3 at compile time.

**`type Pos = {{ n: Int where n > 0 }}`** — strictly positive integer.

```first
function factorial(n: Nat) -> Nat {
  return if (n == 0) { 1 } else { n * factorial(n - 1) };
}
```

### 2.2 Option\<T\>

**`some<T>(x: T) -> Option<T>`** / **`none<T>() -> Option<T>`** — construct an `Option`.

```first
function divide(a: Int, b: Int) -> Option<Int> {
  return if (b == 0) { none() } else { some(a / b) };
}
```

**`isSome<T>(opt: Option<T>) -> Bool`** / **`isNone<T>(opt: Option<T>) -> Bool`**

```first
interaction main() -> Unit {
  let v = some(42);
  println(boolToString(isSome(v))); // "true"
  println(boolToString(isNone(v))); // "false"
}
```

**`unwrapOr<T>(opt: Option<T>, default: T) -> T`** — extract the value or return `default`.

```first
interaction main() -> Unit {
  let n = unwrapOr(none(), 0);
  println(intToString(n)); // 0
}
```

**`optionMap<A,B>(opt: Option<A>, f: function(A) -> B) -> Option<B>`** — transform the wrapped value if present.

```first
interaction main() -> Unit {
  let doubled = optionMap(some(21), function(x: Int) -> Int { return x * 2; });
  println(intToString(unwrapOr(doubled, 0))); // 42
}
```

**`optionBind<A,B>(opt: Option<A>, f: function(A) -> Option<B>) -> Option<B>`** — chain Option-returning functions.

```first
function safeSqrt(x: Int) -> Option<Float> {
  return if (x < 0) { none() } else { some(x) };
}

interaction main() -> Unit {
  let result = optionBind(some(4), safeSqrt);
  println(boolToString(isSome(result))); // "true"
}
```

### 2.3 Result\<T, E\>

**`ok<T,E>(value: T) -> Result<T,E>`** / **`err<T,E>(error: E) -> Result<T,E>`**

```first
function parse(s: String) -> Result<Int, String> {
  let n = stringToInt(s);
  return if (n == 0 && s != "0") { err("not a number") } else { ok(n) };
}
```

**`isOk<T,E>(r: Result<T,E>) -> Bool`** / **`isErr<T,E>(r: Result<T,E>) -> Bool`**

```first
interaction main() -> Unit {
  let r = ok(42);
  println(boolToString(isOk(r)));  // "true"
  println(boolToString(isErr(r))); // "false"
}
```

**`unwrapOrResult<T,E>(r: Result<T,E>, default: T) -> T`**

```first
interaction main() -> Unit {
  let n = unwrapOrResult(err("oops"), -1);
  println(intToString(n)); // -1
}
```

**`mapResult<T,U,E>(r: Result<T,E>, f: function(T) -> U) -> Result<U,E>`** — transform the `Ok` value.

```first
interaction main() -> Unit {
  let r = mapResult(ok(21), function(x: Int) -> Int { return x * 2; });
  println(intToString(unwrapOrResult(r, 0))); // 42
}
```

**`andThen<T,U,E>(r: Result<T,E>, f: function(T) -> Result<U,E>) -> Result<U,E>`** — chain Result-returning functions (alias: `bindResult`).

```first
function double(n: Int) -> Result<Int, String> {
  return ok(n * 2);
}

interaction main() -> Unit {
  let r = andThen(ok(21), double);
  println(intToString(unwrapOrResult(r, 0))); // 42
}
```

---

## 3. Array module

```first
import * "Array"
```

**`map<T,U>(arr: Array<T>, f: function(T) -> U) -> Array<U>`**

```first
interaction main() -> Unit {
  import * "Array"
  let doubled = map([1,2,3], function(x: Int) -> Int { return x * 2; });
  println(intToString(doubled[2])); // 6
}
```

**`flatMap<T,U>(arr: Array<T>, f: function(T) -> Array<U>) -> Array<U>`** — map then flatten one level.

```first
interaction main() -> Unit {
  import * "Array"
  let pairs = flatMap([1,2], function(x: Int) -> Array<Int> { return [x, x * 10]; });
  println(intToString(arrayLength(pairs))); // 4
}
```

**`find<T>(arr: Array<T>, pred: function(T) -> Bool) -> Option<T>`** — first element matching `pred`.

```first
interaction main() -> Unit {
  import * "Array"
  let r = find([1,2,3,4], function(x: Int) -> Bool { return x > 2; });
  println(intToString(unwrapOr(r, 0))); // 3
}
```

**`any<T>(arr: Array<T>, pred: function(T) -> Bool) -> Bool`** — `true` if any element matches.

```first
interaction main() -> Unit {
  import * "Array"
  println(boolToString(any([1,2,3], function(x: Int) -> Bool { return x == 2; }))); // "true"
}
```

**`all<T>(arr: Array<T>, pred: function(T) -> Bool) -> Bool`** — `true` if every element matches.

```first
interaction main() -> Unit {
  import * "Array"
  println(boolToString(all([2,4,6], function(x: Int) -> Bool { return x % 2 == 0; }))); // "true"
}
```

**`concat<T>(a: Array<T>, b: Array<T>) -> Array<T>`** — append `b` to `a`.

```first
interaction main() -> Unit {
  import * "Array"
  let xs = concat([1,2], [3,4]);
  println(intToString(arrayLength(xs))); // 4
}
```

**`reverse<T>(arr: Array<T>) -> Array<T>`**

```first
interaction main() -> Unit {
  import * "Array"
  let rev = reverse([1,2,3]);
  println(intToString(rev[0])); // 3
}
```

**`take<T>(arr: Array<T>, n: Int) -> Array<T>`** / **`drop<T>(arr: Array<T>, n: Int) -> Array<T>`**

```first
interaction main() -> Unit {
  import * "Array"
  let first3 = take([1,2,3,4,5], 3);
  let rest   = drop([1,2,3,4,5], 3);
  println(intToString(arrayLength(first3))); // 3
  println(intToString(arrayLength(rest)));   // 2
}
```

**`zip<T,U>(a: Array<T>, b: Array<U>) -> Array<{ first: T, second: U }>`** — pair elements up to the shorter length.

```first
interaction main() -> Unit {
  import * "Array"
  let pairs = zip([1,2,3], ["a","b","c"]);
  println(intToString(pairs[0].first));  // 1
  println(pairs[1].second);             // "b"
}
```

**`sortBy<T>(arr: Array<T>, cmp: function(T,T) -> Int) -> Array<T>`** — stable sort; `cmp(a,b) < 0` means `a` comes before `b`.

```first
interaction main() -> Unit {
  import * "Array"
  let sorted = sortBy([3,1,4,1,5], function(a: Int, b: Int) -> Int { return a - b; });
  println(intToString(sorted[0])); // 1
}
```

**`indexOf<T : Eq>(arr: Array<T>, val: T) -> Option<Int>`** — index of first occurrence.

```first
interaction main() -> Unit {
  import * "Array"
  let idx = indexOf([10,20,30], 20);
  println(intToString(unwrapOr(idx, -1))); // 1
}
```

---

## 4. Strings module

```first
import * "Strings"
```

**`length(s: String) -> Int`**

```first
interaction main() -> Unit {
  import * "Strings"
  println(intToString(length("hello"))); // 5
}
```

**`substring(s: String, start: Int, end: Int) -> String`** — half-open range `[start, end)`.

```first
interaction main() -> Unit {
  import * "Strings"
  println(substring("hello world", 6, 11)); // "world"
}
```

**`trim(s: String) -> String`** / **`trimLeft(s: String) -> String`** / **`trimRight(s: String) -> String`**

```first
interaction main() -> Unit {
  import * "Strings"
  println(trim("  hi  "));      // "hi"
  println(trimLeft("  hi  "));  // "hi  "
  println(trimRight("  hi  ")); // "  hi"
}
```

**`toUpper(s: String) -> String`** / **`toLower(s: String) -> String`**

```first
interaction main() -> Unit {
  import * "Strings"
  println(toUpper("hello")); // "HELLO"
  println(toLower("WORLD")); // "world"
}
```

**`startsWith(s: String, prefix: String) -> Bool`** / **`endsWith(s: String, suffix: String) -> Bool`**

```first
interaction main() -> Unit {
  import * "Strings"
  println(boolToString(startsWith("hello", "he")));  // "true"
  println(boolToString(endsWith("hello", "lo")));    // "true"
}
```

**`indexOf(s: String, sub: String) -> Option<Int>`** — first position of `sub` in `s`.

```first
interaction main() -> Unit {
  import * "Strings"
  let pos = indexOf("hello world", "world");
  println(intToString(unwrapOr(pos, -1))); // 6
}
```

**`split(s: String, sep: String) -> Array<String>`**

```first
interaction main() -> Unit {
  import * "Strings"
  let parts = split("a,b,c", ",");
  println(parts[1]); // "b"
}
```

**`replace(s: String, from: String, to: String) -> String`** — first occurrence only.  
**`replaceAll(s: String, from: String, to: String) -> String`** — all occurrences.

```first
interaction main() -> Unit {
  import * "Strings"
  println(replace("aabbcc", "bb", "XX"));    // "aaXXcc"
  println(replaceAll("ababab", "ab", "XY")); // "XYXYXY"
}
```

**`joinWith(parts: Array<String>, sep: String) -> String`** — join with a separator.

```first
interaction main() -> Unit {
  import * "Strings"
  println(joinWith(["a","b","c"], "-")); // "a-b-c"
}
```

**`lines(s: String) -> Array<String>`** — split on newlines.

```first
interaction main() -> Unit {
  import * "Strings"
  let ls = lines("line1\nline2\nline3");
  println(intToString(arrayLength(ls))); // 3
}
```

---

## 5. Math module

```first
import * "Math"
```

See **Appendix A** for the full Math reference with examples. Quick summary:

| Function | Signature | Note |
|---|---|---|
| `sin`, `cos`, `tan` | `Float -> Float` | radians |
| `sqrt` | `Float -> Float` | |
| `pow` | `(Float, Float) -> Float` | |
| `exp`, `log`, `log10` | `Float -> Float` | natural/base-10 |
| `abs`, `floor`, `ceil`, `round`, `sign` | `Float -> Float` | |
| `min`, `max` | `(Float, Float) -> Float` | |
| `minInt`, `maxInt` | `(Int, Int) -> Int` | |
| `pi`, `e` | `() -> Float` | constants |

---

## 6. IO module

```first
import * "IO"
```

**`readFile(path: String) -> String`** — read entire file; panics if not found.  
**`readFileSafe(path: String) -> Result<String, String>`** — safe variant.

```first
interaction main() -> Unit {
  import * "IO"
  match readFileSafe("config.txt") {
    Ok(contents) => println(contents),
    Err(msg)     => println("Error: " + msg)
  }
}
```

**`writeFile(path: String, content: String) -> Unit`** — overwrite or create file.  
**`writeFileSafe(path: String, content: String) -> Result<Unit, String>`**

```first
interaction main() -> Unit {
  import * "IO"
  match writeFileSafe("out.txt", "hello") {
    Ok(_)    => println("written"),
    Err(msg) => println("Error: " + msg)
  }
}
```

**`appendFile(path: String, content: String) -> Unit`** — append to file.  
**`appendFileSafe(path: String, content: String) -> Result<Unit, String>`**

```first
interaction main() -> Unit {
  import * "IO"
  appendFile("log.txt", "new line\n");
}
```

**`fileExists(path: String) -> Bool`**

```first
interaction main() -> Unit {
  import * "IO"
  if (fileExists("config.txt")) {
    println("found");
  }
}
```

**`deleteFile(path: String) -> Unit`** — remove a file; panics if not found.  
**`deleteFileSafe(path: String) -> Result<Unit, String>`**

```first
interaction main() -> Unit {
  import * "IO"
  match deleteFileSafe("tmp.txt") {
    Ok(_)    => println("deleted"),
    Err(msg) => println(msg)
  }
}
```

**`listDir(path: String) -> Array<String>`** — list directory entries.  
**`listDirSafe(path: String) -> Result<Array<String>, String>`**

```first
interaction main() -> Unit {
  import * "IO"
  match listDirSafe(".") {
    Ok(entries) => println(intToString(arrayLength(entries))),
    Err(msg)    => println(msg)
  }
}
```

---

## 7. Stdio module

```first
import * "Stdio"
```

**`readLine() -> String`** — read one line from stdin (strips trailing newline).

```first
interaction main() -> Unit {
  import * "Stdio"
  let name = readLine();
  println("Hello, " + name + "!");
}
```

**`readInt() -> Int`** — read a line and parse it as an integer.

```first
interaction main() -> Unit {
  import * "Stdio"
  let n = readInt();
  println("Got: " + intToString(n));
}
```

**`readFloat() -> Float`** — read a line and parse it as a float.

```first
interaction main() -> Unit {
  import * "Stdio"
  let x = readFloat();
  println("Got: " + floatToString(x));
}
```

**`eprintln(s: String) -> Unit`** — write a line to stderr.

```first
interaction main() -> Unit {
  import * "Stdio"
  eprintln("debug: starting");
}
```

---

## 8. Date module

```first
import * "Date"
```

Dates are `Int` handles representing Unix timestamps in seconds (UTC). `0` is treated as invalid.

**`now() -> Int`** — current UTC timestamp.

```first
interaction main() -> Unit {
  import * "Date"
  let d = now();
  println(format(d, "%Y-%m-%d")); // e.g. "2026-12-27"
}
```

**`format(d: Int, fmt: String) -> String`** — strftime-style formatting.

| Format code | Meaning |
|---|---|
| `%Y` | 4-digit year |
| `%m` | month 01–12 |
| `%d` | day 01–31 |
| `%H` | hour 00–23 |
| `%M` | minute 00–59 |
| `%S` | second 00–59 |

```first
interaction main() -> Unit {
  import * "Date"
  let d = parse("2026-01-15");
  println(format(d, "%d/%m/%Y")); // "15/01/2026"
}
```

**`parse(s: String) -> Int`** — parse `"YYYY-MM-DD"` or `"YYYY-MM-DDTHH:MM:SS"`. Returns `0` on failure.

```first
interaction main() -> Unit {
  import * "Date"
  let d = parse("2026-06-15T12:00:00");
  println(intToString(getYear(d)));  // 2026
  println(intToString(getHours(d))); // 12
}
```

**`getYear(d: Int) -> Int`** · **`getMonth(d: Int) -> Int`** (1–12) · **`getDay(d: Int) -> Int`** (1–31)  
**`getHours(d: Int) -> Int`** (0–23) · **`getMinutes(d: Int) -> Int`** (0–59) · **`getSeconds(d: Int) -> Int`** (0–59)

```first
interaction main() -> Unit {
  import * "Date"
  let d = parse("2026-03-15T09:30:00");
  println(intToString(getYear(d)));    // 2026
  println(intToString(getMonth(d)));   // 3
  println(intToString(getDay(d)));     // 15
  println(intToString(getHours(d)));   // 9
  println(intToString(getMinutes(d))); // 30
}
```

**`addSeconds(d: Int, seconds: Int) -> Int`** — add (or subtract) seconds.

```first
interaction main() -> Unit {
  import * "Date"
  let d     = parse("2026-01-01");
  let dPlus = addSeconds(d, 86400); // +1 day
  println(intToString(getDay(dPlus))); // 2
}
```

---

## 9. HashMap module

```first
import * "HashMap"
```

`HashMap<K, V>` is represented as an `Int` handle. Use `newMap()` to create one. The underlying type is untyped at runtime — the type parameters are enforced by the compiler only. Use `String` keys with `mapInsert(m, key, value)` where the key is passed as an `Int` handle from `strHash` (see note below), or just use string keys directly with the typed wrappers.

> **Note:** The current HashMap is a low-level primitive. For string-keyed maps, keys and values are passed as `Int` handles. See Chapter 10 for a typed wrapper pattern.

**`newMap() -> Int`** — allocate a new empty map.

**`mapInsert(m: Int, key: Int, value: Int) -> Unit`** — insert or overwrite a key.

**`mapGet(m: Int, key: Int) -> Int`** — look up a key; returns `0` if absent.

**`mapContains(m: Int, key: Int) -> Bool`** — test for key presence without retrieving value.

**`mapRemove(m: Int, key: Int) -> Unit`** — delete a key (no-op if absent).

**`mapSize(m: Int) -> Int`** — number of entries.

**`mapKeys(m: Int) -> Array<Int>`** / **`mapValues(m: Int) -> Array<Int>`** — arrays of raw handles.

**`mapFree(m: Int) -> Unit`** — release the map's memory.

```first
interaction main() -> Unit {
  import * "HashMap"
  let m = newMap();
  mapInsert(m, 1, 100);
  mapInsert(m, 2, 200);
  println(intToString(mapGet(m, 1)));       // 100
  println(boolToString(mapContains(m, 2))); // "true"
  println(intToString(mapSize(m)));         // 2
  mapRemove(m, 1);
  println(intToString(mapSize(m)));         // 1
  mapFree(m);
}
```

---

## 10. Vec module

```first
import * "Vec"
```

`Vec<T, n>` is an array whose length `n` is part of the type, checked at compile time. At runtime it is identical to `Array<T>`.

**`head<T>(v: Vec<T, n>) -> T`** — first element; requires `n >= 1` (enforced by type checker).

```first
function firstOf<T>(v: Vec<T, 3>) -> T {
  import * "Vec"
  return head(v);
}
```

**`tail<T>(v: Vec<T, n>) -> Array<T>`** — all but the first element.

```first
interaction main() -> Unit {
  import * "Vec"
  let xs: Vec<Int, 3> = [1, 2, 3];
  let rest = tail(xs);
  println(intToString(rest[0])); // 2
}
```

**`vecConcat<T, m, n>(a: Vec<T, m>, b: Vec<T, n>) -> Vec<T, m+n>`**

```first
interaction main() -> Unit {
  import * "Vec"
  let a: Vec<Int, 2> = [1, 2];
  let b: Vec<Int, 3> = [3, 4, 5];
  let c = vecConcat(a, b);
  println(intToString(arrayLength(c))); // 5
}
```

**`vzip<T,U>(a: Vec<T, n>, b: Vec<U, n>) -> Array<{ first: T, second: U }>`** — both Vecs must have the same length (enforced by the type checker).

```first
interaction main() -> Unit {
  import * "Vec"
  let xs: Vec<Int, 3>    = [1, 2, 3];
  let ys: Vec<String, 3> = ["a", "b", "c"];
  let pairs = vzip(xs, ys);
  println(pairs[0].second); // "a"
}
```

**`replicate<T>(n: Int, x: T) -> Vec<T, n>`** — create a Vec of length `n` filled with `x`.

```first
interaction main() -> Unit {
  import * "Vec"
  let zeros = replicate(5, 0);
  println(intToString(arrayLength(zeros))); // 5
}
```

**`singleton<T>(x: T) -> Vec<T, 1>`**

```first
interaction main() -> Unit {
  import * "Vec"
  let v = singleton(42);
  println(intToString(v[0])); // 42
}
```

**`safeGet<T>(v: Array<T>, i: Int) -> Option<T>`** — bounds-checked index (returns `None` instead of panicking).

```first
interaction main() -> Unit {
  import * "Vec"
  let xs = [10, 20, 30];
  match safeGet(xs, 5) {
    Some(v) => println(intToString(v)),
    None    => println("out of bounds") // prints this
  }
}
```

---

## 11. Option module (extended)

```first
import * "Option"
```

The `Option` module extends the Prelude `Option<T>` with more combinators.

**`map<A,B>(opt: Option<A>, f: function(A) -> B) -> Option<B>`** — same as `optionMap` in Prelude but shorter name.

**`flatMap<A,B>(opt: Option<A>, f: function(A) -> Option<B>) -> Option<B>`** — same as `optionBind`.

**`filter<T>(opt: Option<T>, pred: function(T) -> Bool) -> Option<T>`** — `None` if pred is false.

```first
interaction main() -> Unit {
  import * "Option"
  let even = filter(some(4), function(x: Int) -> Bool { return x % 2 == 0; });
  let odd  = filter(some(3), function(x: Int) -> Bool { return x % 2 == 0; });
  println(boolToString(isSome(even))); // "true"
  println(boolToString(isSome(odd)));  // "false"
}
```

**`zip<A,B>(a: Option<A>, b: Option<B>) -> Option<(A, B)>`** — `Some((a, b))` only if both are `Some`.

```first
interaction main() -> Unit {
  import * "Option"
  let r = zip(some(1), some("hello"));
  println(boolToString(isSome(r))); // "true"
}
```

**`orElse<T>(opt: Option<T>, alternative: Option<T>) -> Option<T>`** — return `opt` if `Some`, else `alternative`.

```first
interaction main() -> Unit {
  import * "Option"
  let r = orElse(none(), some(42));
  println(intToString(unwrapOr(r, 0))); // 42
}
```

**`sequence<T>(opts: Array<Option<T>>) -> Option<Array<T>>`** — `Some(arr)` if all elements are `Some`; `None` if any is `None`.

```first
interaction main() -> Unit {
  import * "Option"
  let all  = sequence([some(1), some(2), some(3)]);
  let some_ = sequence([some(1), none(), some(3)]);
  println(boolToString(isSome(all)));   // "true"
  println(boolToString(isSome(some_))); // "false"
}
```

---

## 12. Result module (extended)

```first
import * "Result"
```

**`mapErr<T,E,F>(r: Result<T,E>, f: function(E) -> F) -> Result<T,F>`** — transform the `Err` value.

```first
interaction main() -> Unit {
  import * "Result"
  let r = mapErr(err("oops"), function(s: String) -> Int { return strLength(s); });
  // r is now Err(4)
  println(boolToString(isErr(r))); // "true"
}
```

**`orElse<T,E,F>(r: Result<T,E>, f: function(E) -> Result<T,F>) -> Result<T,F>`** — recover from an error.

```first
interaction main() -> Unit {
  import * "Result"
  let r = orElse(err("bad"), function(e: String) -> Result<Int, String> { return ok(0); });
  println(intToString(unwrapOrResult(r, -1))); // 0
}
```

**`fromOption<T,E>(opt: Option<T>, error: E) -> Result<T,E>`** — convert `Option` to `Result`.

```first
interaction main() -> Unit {
  import * "Result"
  let r = fromOption(none(), "no value");
  println(boolToString(isErr(r))); // "true"
}
```

**`toOption<T,E>(r: Result<T,E>) -> Option<T>`** — discard the error.

```first
interaction main() -> Unit {
  import * "Result"
  let opt = toOption(ok(42));
  println(intToString(unwrapOr(opt, 0))); // 42
}
```

**`sequenceResult<T,E>(rs: Array<Result<T,E>>) -> Result<Array<T>,E>`** — `Ok(arr)` if all are `Ok`; first `Err` otherwise.

```first
interaction main() -> Unit {
  import * "Result"
  let all  = sequenceResult([ok(1), ok(2), ok(3)]);
  let fail = sequenceResult([ok(1), err("bad"), ok(3)]);
  println(boolToString(isOk(all)));   // "true"
  println(boolToString(isErr(fail))); // "true"
}
```

---

## 13. Nat module

```first
import * "Nat"
```

Peano natural numbers for theorem proving. `Zero` is 0, `Succ(n)` is `n + 1`. Useful for structural induction proofs.

**`natToInt(n: Nat) -> Int`** / **`intToNat(n: Int) -> Nat`**

```first
interaction main() -> Unit {
  import * "Nat"
  let three = Succ(Succ(Succ(Zero)));
  println(intToString(natToInt(three))); // 3
  let back = intToNat(5);
  println(intToString(natToInt(back)));  // 5
}
```

**`add(n: Nat, m: Nat) -> Nat`** · **`mul(n: Nat, m: Nat) -> Nat`** · **`sub(n: Nat, m: Nat) -> Nat`** (saturating)

```first
function demo() -> Unit {
  import * "Nat"
  let two   = intToNat(2);
  let three = intToNat(3);
  let sum   = add(two, three);
  let prod  = mul(two, three);
  println(intToString(natToInt(sum)));  // 5
  println(intToString(natToInt(prod))); // 6
}
```

**`pred(n: Nat) -> Nat`** — predecessor; `pred(Zero) = Zero`.

**`leq(n: Nat, m: Nat) -> Bool`** / **`eq(n: Nat, m: Nat) -> Bool`**

```first
function demo() -> Unit {
  import * "Nat"
  let two   = intToNat(2);
  let three = intToNat(3);
  println(boolToString(leq(two, three))); // "true"
  println(boolToString(eq(two, two)));    // "true"
}
```

---

## 15. Path module

Pure path string manipulation — all exports are `function` (no I/O, no effects).

```first
function demo(p: String) -> Unit {
  import * "Path"
  println(basename(p));                    // "app.rs"
  println(dirname(p));                     // "/home/user/projects"
  println(extension(p));                   // "rs"
  println(stem(p));                        // "app"
  println(toString(isAbsolute(p)));        // "true"
  println(pathJoin(["a", "b", "c"]));     // "a/b/c"
  println(pathNormalize("/a/b/../c"));     // "/a/c"
}
```

**`basename(path: String) -> String`** — last component (strips trailing slashes).  
**`dirname(path: String) -> String`** — parent directory.  
**`extension(path: String) -> String`** — extension without dot; `""` if none.  
**`stem(path: String) -> String`** — basename without extension.  
**`isAbsolute(path: String) -> Bool`** — `true` if path starts with `/`.  
**`pathJoin(parts: Array<String>) -> String`** — join segments with `/`.  
**`pathNormalize(path: String) -> String`** — resolve `.` and `..` components.

---

## 16. FS module

Filesystem interactions. All mutating functions return `Result<T, String>` with an OS error on failure.

```first
interaction main() -> Unit {
  import * "FS"

  // Current directory
  match getCwd() {
    Ok(d) => println("cwd: " + d),
    Err(e) => println("error: " + e)
  };

  // Create / remove directories
  match makeDir("/tmp/myapp") {
    Ok(_) => println("created"),
    Err(e) => println(e)
  };
  match removeDirAll("/tmp/myapp") {
    Ok(_) => println("removed"),
    Err(e) => println(e)
  };

  // File metadata
  match statFile("/etc/hosts") {
    Ok(h) => {
      println("size: " + intToString(fileInfoSize(h)));
      println("isFile: " + boolToString(fileInfoIsFile(h)));
    }
    Err(e) => println(e)
  };

  // Temp files
  match createTempFile("myapp") {
    Ok(path) => println("temp: " + path),
    Err(e)   => println(e)
  };

  // Glob
  let headers = globPaths("/usr/include/*.h");
  println("headers: " + intToString(arrayLength(headers)));
}
```

**Directory**  
`getCwd() -> Result<String, String>` · `setCwd(path) -> Result<Unit, String>`  
`makeDir(path) -> Result<Unit, String>` — creates all parent directories.  
`removeDir(path) -> Result<Unit, String>` — empty directory only.  
`removeDirAll(path) -> Result<Unit, String>` — recursive delete.  
`walkDir(path) -> Array<String>` · `walkDirMaxDepth(path, maxDepth: Nat) -> Array<String>`

**Files**  
`renameFile(src, dst) -> Result<Unit, String>` · `copyFile(src, dst) -> Result<Unit, String>`  
`truncateFile(path, size: Nat) -> Result<Unit, String>` · `realPath(path) -> Result<String, String>`  
`createTempFile(prefix) -> Result<String, String>` · `createTempDir(prefix) -> Result<String, String>`

**Symlinks**  
`createSymlink(target, link) -> Result<Unit, String>` · `readSymlink(path) -> Result<String, String>`

**Refined types**  
`type FileInfo = Int` — opaque handle returned by `statFile`/`lstatFile`.  
`type UnixMode = {{ m: Int where m >= 0 && m <= 511 }}` — permission bits (0–511, i.e. octal 0–0o777).

**Metadata**  
`statFile(path) -> Result<FileInfo, String>` · `lstatFile(path) -> Result<FileInfo, String>`  
`fileInfoSize(h: FileInfo) -> Nat` · `fileInfoIsFile(h: FileInfo) -> Bool` · `fileInfoIsDir(h: FileInfo) -> Bool`  
`fileInfoIsSymlink(h: FileInfo) -> Bool` · `fileInfoPermissions(h: FileInfo) -> UnixMode`  
`fileInfoModifiedAt(h: FileInfo) -> Nat` · `fileInfoAccessedAt(h: FileInfo) -> Nat` (Unix timestamps)

**Permissions**  
`isReadable(path) -> Bool` · `isWritable(path) -> Bool` · `isExecutable(path) -> Bool`  
`setPermissions(path, mode: UnixMode) -> Result<Unit, String>` — `mode` checked in range 0–511 at compile time

**Glob**  
`globPaths(pattern) -> Array<String>` — shell glob with `~` and `{a,b}` expansion; returns matching paths.

---

## 17. OS module (extended)

```first
interaction main() -> Unit {
  import * "OS"

  // Safe env access
  match getEnvSafe("HOME") {
    Ok(h)  => println("home: " + h),
    Err(e) => println(e)
  };

  // Set / unset
  match setEnv("MY_VAR", "hello") {
    Ok(_)  => println("set"),
    Err(e) => println(e)
  };
  match unsetEnv("MY_VAR") {
    Ok(_)  => println("unset"),
    Err(e) => println(e)
  };

  // Home directory
  match homeDir() {
    Ok(h)  => println(h),
    Err(e) => println(e)
  };
}
```

**`getEnv(key) -> String`** — returns `""` if not set (unsafe).  
**`getEnvSafe(key) -> Result<String, String>`** — `Err` if not set.  
**`setEnv(key, val) -> Result<Unit, String>`** · **`unsetEnv(key) -> Result<Unit, String>`**  
**`homeDir() -> Result<String, String>`** — reads `$HOME`.

---

## 18. Net module (extended)

TCP and UDP socket I/O with safe wrappers.

```first
interaction main() -> Unit {
  import * "Net"

  // DNS
  match resolveDns("example.com") {
    Ok(ip) => println("IP: " + ip),
    Err(e) => println(e)
  };

  // TCP connect (safe)
  match connectSafe("example.com", 80) {
    Ok(fd) => {
      match sendAll(fd, "GET / HTTP/1.0\r\n\r\n") {
        Ok(_)  => println("sent"),
        Err(e) => println(e)
      };
      closeStream(fd);
    }
    Err(e) => println(e)
  };

  // UDP
  match udpBind("0.0.0.0", 9999) {
    Ok(sock) => {
      match udpRecv(sock) {
        Ok(msg) => println("got: " + msg),
        Err(e)  => println(e)
      }
    }
    Err(e) => println(e)
  };
}
```

**Type aliases**: `TcpStream = Int`, `TcpListener = Int`, `UdpSocket = Int`

**Refined type**  
`type Port = {{ p: Int where p >= 1 && p <= 65535 }}` — valid TCP/UDP port number, checked at compile time.

**Unsafe TCP** (original)  
`connect(host, port: Port) -> TcpStream` · `sendStr(stream, data) -> Int` · `recvStr(stream) -> String`  
`closeStream(stream) -> Unit` · `bindListen(host, port: Port) -> TcpListener` · `acceptConn(listener) -> TcpStream`

**Safe TCP**  
`connectSafe(host, port: Port) -> Result<TcpStream, String>`  
`sendStrSafe(stream, data) -> Result<Int, String>` · `recvStrSafe(stream) -> Result<String, String>`  
`acceptSafe(listener) -> Result<TcpStream, String>`

**Socket options**  
`setTimeout(stream, ms: Nat) -> Result<Unit, String>`  
`sendAll(stream, data) -> Result<Unit, String>` — loops until all bytes sent  
`setNoDelay(stream) -> Result<Unit, String>` — disables Nagle algorithm  
`localAddr(stream) -> Result<String, String>` · `peerAddr(stream) -> Result<String, String>` — `"ip:port"` strings

**DNS / host**  
`hostname() -> Result<String, String>` · `resolveDns(host) -> Result<String, String>`

**UDP**  
`udpBind(host, port: Port) -> Result<UdpSocket, String>`  
`udpSend(sock, host, port: Port, data) -> Result<Int, String>`  
`udpRecv(sock) -> Result<String, String>`

---

## 19. Http module (extended)

```first
interaction main() -> Unit {
  import * "Http"

  // Simple GET
  let h = get("http://httpbin.org/get");
  println("status: " + intToString(respStatus(h)));
  println("body: " + respBody(h));

  // Safe GET (errors on non-2xx)
  match getSafe("http://httpbin.org/get") {
    Ok(h)  => println("ok: " + intToString(respStatus(h))),
    Err(e) => println("fail: " + e)
  };

  // POST / PUT / PATCH / DELETE
  let p = post("http://httpbin.org/post", "{\"key\":\"val\"}", "application/json");
  let pu = put("http://httpbin.org/put", "data", "text/plain");
  let d = deleteReq("http://httpbin.org/delete");
  let pa = patch("http://httpbin.org/patch", "x", "text/plain");
  println("put status: " + intToString(respStatus(pu)));

  // Header lookup
  let ct = respHeader(h, "Content-Type");
  println("Content-Type: " + ct);
}
```

**`get(url) -> HttpHandle`** · **`getSafe(url) -> Result<HttpHandle, String>`**  
**`post(url, body, contentType) -> HttpHandle`** · **`postSafe(...) -> Result<HttpHandle, String>`**  
**`put(url, body, contentType) -> HttpHandle`** · **`patch(url, body, contentType) -> HttpHandle`**  
**`deleteReq(url) -> HttpHandle`** · **`request(method, url, body) -> HttpHandle`**  
**`respStatus(h) -> Int`** · **`respBody(h) -> String`** · **`respHeadersJson(h) -> String`**  
**`respHeader(h, name) -> String`** — look up a single response header by name.  
**`ok(h) -> Bool`** — true if status is 2xx.

---

## 14. Quick-reference table

| Module | Import | Key functions |
|---|---|---|
| *(built-in)* | none | `println`, `intToString`, `floatToString`, `stringToInt`, `arrayLength`, `insertAt`, `deleteAt`, `filter`, `reduce`, `reduceRight`, `arrayTake`, `arrayDrop` |
| `Prelude` | auto | `Option<T>`, `Result<T,E>`, `some`, `none`, `ok`, `err`, `unwrapOr`, `andThen`, `mapResult` |
| `Array` | `import * "Array"` | `map`, `flatMap`, `find`, `any`, `all`, `concat`, `reverse`, `take`, `drop`, `zip`, `sortBy`, `indexOf` |
| `Strings` | `import * "Strings"` | `length`, `substring`, `trim`, `toUpper`, `toLower`, `startsWith`, `endsWith`, `indexOf`, `split`, `replace`, `replaceAll`, `joinWith`, `lines` |
| `Math` | `import * "Math"` | `sin`, `cos`, `sqrt`, `pow`, `exp`, `log`, `abs`, `floor`, `ceil`, `round`, `min`, `max`, `pi`, `e` |
| `IO` | `import * "IO"` | `readFile`, `writeFile`, `appendFile`, `fileExists`, `deleteFile`, `listDir` + `*Safe` variants |
| `Stdio` | `import * "Stdio"` | `readLine`, `readInt`, `readFloat`, `eprintln` |
| `Date` | `import * "Date"` | `now`, `format`, `parse`, `getYear`…`getSeconds`, `addSeconds` |
| `HashMap` | `import * "HashMap"` | `newMap`, `mapInsert`, `mapGet`, `mapContains`, `mapRemove`, `mapSize`, `mapFree` |
| `Vec` | `import * "Vec"` | `head`, `tail`, `vecConcat`, `vzip`, `replicate`, `singleton`, `safeGet` |
| `Option` | `import * "Option"` | `map`, `flatMap`, `filter`, `zip`, `orElse`, `sequence` |
| `Result` | `import * "Result"` | `mapErr`, `orElse`, `fromOption`, `toOption`, `sequenceResult` |
| `Nat` | `import * "Nat"` | `natToInt`, `intToNat`, `add`, `mul`, `sub`, `pred`, `leq`, `eq` |
| `Path` | `import * "Path"` | `basename`, `dirname`, `extension`, `stem`, `isAbsolute`, `pathJoin`, `pathNormalize` (all pure `function`) |
| `FS` | `import * "FS"` | `getCwd`, `makeDir`, `removeDir`, `walkDir`, `statFile` → `Result<FileInfo,String>`; `fileInfoSize` → `Nat`; `fileInfoPermissions` → `UnixMode`; `setPermissions(path, UnixMode)`; `truncateFile(path, Nat)`; `glob`, `createTempFile` |
| `OS` | `import * "OS"` | `getEnvSafe`, `setEnv`, `unsetEnv`, `homeDir` |
| `Net` | `import * "Net"` | `type Port`; `connectSafe(host, Port)`, `bindListen(host, Port)`, `udpBind(host, Port)`, `udpSend(..., Port, ...)`; `setTimeout(stream, Nat)`; `sendAll`, `recvStrSafe`, `hostname`, `resolveDns` |
| `Http` | `import * "Http"` | `get`, `post`, `put`, `patch`, `deleteReq`, `getSafe`, `postSafe`, `respBody`, `respHeader` |

# Chapter 15: Building Libraries and Packages

Part I ends here — you now know the full First language: functions, types, generics, interfaces, type classes, dependent types, and refinements. This chapter covers how to **package** that knowledge into libraries others can install, and how to **consume** libraries others have built. First's package manager is called **fir**.

---

## fir — the First package manager

`fir` ships alongside `firstc`. It manages projects, dependencies, and binary artefacts.

```bash
fir new mylib      # create a new library project
fir build          # compile
fir run            # build + run (for executables)
fir install        # install all deps listed in fir.json
fir install <dep>  # add a named package from the registry (or a path/URL)
fir publish        # bundle current package into a .fpkg archive
fir registry list  # list all packages in the official registry
```

---

## Project layout

```
mylib/
  fir.json         # manifest
  first.lock       # pinned dependency versions (commit)
  src/
    MyLib.first    # library root module (PascalCase filename = module name)
  c/               # optional: C glue code for FFI packages
  test/
    test_mylib.first
```

> **Module names are case-sensitive on Linux.** Use `import * "MyLib"` and name the file `MyLib.first` — both must match exactly.

### fir.json

```json
{
  "name": "mylib",
  "version": "0.2.0",
  "main": "src/MyLib.first",
  "dependencies": {
    "first-rand": {
      "path": "/Users/you/.fir/cache/akkeshavan/first-packages/first-rand"
    }
  }
}
```

After running `fir install first-rand`, the dep is resolved automatically — you don't write the path by hand.

### first.lock

After running `fir install`, a `first.lock` file is generated that pins every dependency to an exact git commit. Commit `first.lock` to source control so every developer and CI run gets exactly the same dependency versions.

---

## Writing a library

A library exports public API and keeps implementation details private.

```first
// src/MyLib.first
import * "Prelude";

// Private helper — not exported
function factHelper(n: Int, acc: Int) -> Int {
    return if (n <= 1) { acc } else { factHelper(n - 1, n * acc) };
}

// Public API
export function factorial(n: Int) -> Int {
    return factHelper(n, 1);
}

export function choose(n: Int, k: Int) -> Int {
    return factorial(n) / (factorial(k) * factorial(n - k));
}
```

Only `export`ed symbols are visible to importers.

---

## Depending on a library

```first
// your_project/src/main.first
import * "Prelude";
import * "MyLib";

interaction main() -> Unit {
    println(intToString(factorial(10)));
}
```

### Registry package

The official registry is at `github.com/akkeshavan/first-packages`. Install any listed package by name:

```bash
fir install first-rand      # adds first-rand as a dep in fir.json
fir install first-sqlite    # FFI package (needs libsqlite3 installed separately)
```

### Local path dependency

During development, before publishing:

```bash
fir install ../mylib    # resolves and adds as a local path dep
```

### Git dependency

```bash
fir install https://github.com/yourname/mylib@v0.1.0
```

---

## Installing dependencies

```bash
fir install
```

`fir install` does the following:
1. Reads `fir.json` and resolves all dependencies
2. For registry deps: clones `akkeshavan/first-packages` into `~/.fir/cache/`, walks to the package subdir
3. For git deps: clones into `~/.fir/cache/<owner>/<repo>/` if not already cached
4. For path deps: resolves the local path
5. Writes / updates `fir.json` with the resolved paths

---

## Building and running

```bash
fir build      # compile; artefact in build/
fir run        # build + execute the main interaction
```

---

## Multi-path projects

```bash
firstc main.first \
    --lib-path ./lib \
    --lib-path ~/.fir/cache/akkeshavan/first-packages/first-rand/src \
    -o main
```

`fir` does this for you automatically based on `fir.json`.

---

## Contributing a pure First library to first-packages

A pure First library contains only `.first` source files — no C code, no system libraries. These are the simplest to write and review.

### Step 1 — Create the package directory

Your package lives as a subdirectory of `akkeshavan/first-packages` (fork it on GitHub first):

```
first-packages/
  first-mylib/
    fir.json
    src/
      MyLib.first
    README.md
```

`fir.json` for a pure First library:

```json
{
  "name": "first-mylib",
  "version": "0.1.0",
  "description": "One-line description shown in the registry",
  "author": "yourname",
  "license": "MIT",
  "main": "src/MyLib.first",
  "dependencies": {}
}
```

If your library depends on another first-packages package (e.g. `first-rand`), list it:

```json
"dependencies": {
  "first-rand": "^0.1.0"
}
```

### Step 2 — Write PascalCase module files

The file name sets the module name consumers use in `import * "MyLib"`:

```first
// src/MyLib.first
import * "Prelude";

export function greet(name: String) -> String {
    return "Hello, " + name + "!";
}
```

**Linux note:** `import * "MyLib"` resolves to `MyLib.first`. If you name the file `mylib.first` it will work on macOS (case-insensitive filesystem) but fail on Linux CI. Always use PascalCase filenames.

### Step 3 — Build and test locally

```bash
cd first-packages/first-mylib
fir build
```

Write a small test project to verify the public API works end-to-end before submitting:

```bash
mkdir ../../packages-tests/test-mylib
cd ../../packages-tests/test-mylib
```

`fir.json`:
```json
{ "name": "test-mylib", "version": "0.1.0", "main": "src/main.first", "dependencies": {} }
```

```bash
fir install ../../first-packages/first-mylib   # local path install
fir run                                        # should print PASS lines
```

This is exactly the pattern used by the `packages-tests` sandbox in this repo.

### Step 4 — Build a .fpkg for each platform

```bash
fir publish --platform darwin-arm64    # on macOS
```

For Linux, either use a CI job or run Docker locally:

```bash
docker run --rm \
  -v $(pwd)/first-packages:/workspace \
  ubuntu:22.04 \
  bash -c 'apt-get update -qq && apt-get install -y -qq curl && \
    curl -fsSL https://github.com/akkeshavan/first/releases/download/v0.5.6/first-compiler-0.5.6-Linux-x86_64.tar.gz | tar -xz -C /usr/local --strip-components=1 && \
    cd /workspace/first-mylib && fir publish --platform linux-x86_64'
```

### Step 5 — Add to packages.json and open a PR

Add an entry to `first-packages/packages.json`:

```json
"first-mylib": {
  "version": "0.1.0",
  "description": "One-line description",
  "repo": "akkeshavan/first-packages",
  "subdir": "first-mylib",
  "docs": "https://github.com/akkeshavan/first-packages/tree/main/first-mylib",
  "main": "first-mylib/src/MyLib.first",
  "dependencies": {}
}
```

Open a PR to `akkeshavan/first-packages`. The maintainer runs the CI workflow on your tag before merging.

### Step 6 — Add a CI release workflow

Copy `.github/workflows/release-first-rand.yml` and customise the `name:` and tag pattern. The workflow builds both platforms automatically and attaches `.fpkg` artifacts to a GitHub release.

---

## Writing a C wrapper library (FFI)

Some system libraries are written in C and have no First port. You can wrap them with a thin C glue layer and expose a clean First API. `first-sqlite` is the reference implementation.

### fir.json for FFI packages

```json
{
  "name": "first-mydb",
  "version": "0.1.0",
  "main": "src/MyDB.first",
  "linkLibs": ["mydb"],
  "cSources": ["c/first_mydb.c"],
  "systemDeps": {
    "darwin": "brew install mydb",
    "linux-ubuntu": "apt install libmydb-dev"
  },
  "dependencies": {}
}
```

| Field | Purpose |
|-------|---------|
| `linkLibs` | System libraries passed as `-l<lib>` to the linker |
| `cSources` | C files compiled to `.o` before linking; paths relative to the package root |
| `systemDeps` | Human-readable install instructions per platform (not automated) |

### Writing the C glue

First's runtime uses these C type mappings:

| First type | C type |
|-----------|--------|
| `Int` | `long long` (64-bit signed) |
| `Bool` | `long long` (0 = false, 1 = true) |
| `String` | `const char*` (null-terminated UTF-8 heap pointer) |
| `Unit` return | `void` |
| `Array<String>` | opaque — build from First via `first_array_new` helpers |

```c
// c/first_mydb.c
#include <mydb.h>
#include <stdlib.h>
#include <string.h>

// first_mydb_open(path: String) -> Int
// Returns a handle index >= 0 on success, -1 on failure.
long long first_mydb_open(const char* path) {
    MyDB* db = mydb_open(path);
    if (!db) return -1;
    return register_handle(db);   // store in a handle table, return index
}

// first_mydb_exec(handle: Int, sql: String) -> Bool
long long first_mydb_exec(long long handle, const char* sql) {
    MyDB* db = get_handle(handle);
    if (!db) return 0;
    return mydb_exec(db, sql) == MYDB_OK ? 1 : 0;
}
```

### Writing the First side

Bodyless `interaction` declarations become `declare external` LLVM calls. The function name in First is the C symbol name, without the `first_` prefix if you define a wrapper:

```first
// src/MyDB.first
import * "Prelude";

// No body = extern; name must match the C symbol exactly.
interaction first_mydb_open(path: String) -> Int;
interaction first_mydb_exec(handle: Int, sql: String) -> Bool;
interaction first_mydb_close(handle: Int) -> Unit;

export interaction dbOpen(path: String) -> Option<Int> {
    let h = first_mydb_open(path);
    if (h < 0) { return None; } else { return Some(h); };
}

export interaction dbExec(h: Int, sql: String) -> Bool {
    return first_mydb_exec(h, sql);
}

export interaction dbClose(h: Int) -> Unit {
    first_mydb_close(h);
}
```

### Platform CI for FFI packages

Your release workflow must install the system library before building.
Copy `.github/workflows/release-first-sqlite.yml` and add your library's apt/brew deps:

```yaml
- name: Install system deps (Linux)
  if: matrix.os == 'ubuntu-22.04'
  run: |
    sudo apt-get update -qq
    sudo apt-get install -y build-essential libmydb-dev

- name: Install system deps (macOS)
  if: startsWith(matrix.os, 'macos')
  run: brew install mydb
```

The `build-essential` package is required on Linux to compile the C glue file (`cc` / `gcc` must be available).

---

## Testing packages: the packages-tests pattern

Before publishing or submitting a PR, verify each package works from a consumer's perspective — not just that it compiles, but that its API does what it advertises.

Create a sibling `packages-tests/` directory. For each package, one test project:

```
packages-tests/
  test-rand/
    fir.json         # {dependencies: {}} — fir install adds the dep
    src/main.first   # interaction main() that prints PASS/FAIL lines
  test-sqlite/
    fir.json
    src/main.first
  ...
```

Install the dep via local path (avoids registry cache issues during development):

```bash
cd packages-tests/test-rand
fir install ../first-packages/first-rand
fir run      # should print only PASS lines
```

Run all tests at once with a shell script:

```bash
FIR=fir
for pkg in test-rand test-base64 test-hash test-log test-cli \
           test-collections test-parsec test-regex test-sqlite \
           test-check test-process test-uuid; do
  echo "=== $pkg ==="
  cd packages-tests/$pkg
  fir run 2>&1 | grep -v "^ld:"   # strip harmless linker warnings
done
```

Run the same script in Docker before pushing to CI:

```bash
docker run --rm \
  -v /path/to/first-packages:/packages \
  -v /path/to/packages-tests:/tests \
  ubuntu:22.04 \
  bash /path/to/run-tests.sh
```

macOS volumes mounted into Docker are **case-insensitive** (APFS/HFS+), so they will not catch Linux filename case-sensitivity bugs. Always run Linux tests natively in Docker with a real ext4 filesystem (`ubuntu:22.04` default).

---

## Writing proof libraries

Libraries can export theorems as well as functions:

```first
// mymath/src/MyMath.first
import * "Prelude";

export theorem square_nonneg(n: Int) -> Eq(n * n >= 0, true) by {
    ring;
}

@[simp]
export theorem add_zero_right(n: Int) -> Eq(n + 0, n) by {
    ring;
}
```

---

## first-mathlib

**first-mathlib** is the community mathematics library — analogous to Lean's Mathlib. It contains lemmas about `Nat`, `Int`, `Real`, `Rat`, `Complex`, `Bool`, `Set`, `List`, and more.

Part II of this book covers how to use first-mathlib for theorem proving, and Chapter 23 explains how to contribute new lemmas.

---

## Community packages

Install any package by name: `fir install <name>`

| Package | Description | Type |
|---------|-------------|------|
| **first-rand** | Random numbers: `seedRand`, `nextInt`, `nextRange`, `nextBool`, `choiceStr` | Pure First |
| **first-base64** | RFC 4648 Base64 `encode` / `decode` | Pure First |
| **first-hash** | `sha256sum`, `djb2`, `sdbm` hash functions | Pure First |
| **first-log** | Structured logging: `info`, `warn`, `logError`, `logField`, `logFields` | Pure First |
| **first-cli** | CLI argument parsing: flags, `--key=value` pairs, positionals | Pure First |
| **first-collections** | Immutable BST Map (`DMap`) and Set | Pure First |
| **first-parsec** | Parser combinators: `pInt`, `pChar`, `pMany`, `pAlt`, `runParser` | Pure First |
| **first-regex** | Regex: `matches`, `search`, `replace`, `findSpan` | Pure First |
| **first-process** | `getCwd`, `getPid`, `sleepMs`, `makeDir` | Pure First |
| **first-uuid** | UUID v4: `uuidV4`, `isValidUUID` | Pure First (deps: first-rand) |
| **first-check** | Property-based testing: `genInt`, `genBool`, `genString`, `checkReport` | Pure First (deps: first-rand) |
| **first-sqlite** | SQLite3 bindings: `dbOpen`, `dbExec`, `dbQuery`, `dbClose` | C FFI |

All packages ship `darwin-arm64` and `linux-x86_64` `.fpkg` artifacts and are tested in the `packages-tests` sandbox.

---

## Summary

- `fir.json` — declare project name, version, main module, and dependencies
- `fir install <name>` — install a named package from the registry
- `fir install <path>` — install a local path dependency
- `fir build` / `fir run` — compile; build + execute
- `fir publish --platform <p>` — bundle a `.fpkg` for the given platform
- Module filenames must be PascalCase on Linux (case-sensitive filesystem)
- FFI packages add `linkLibs`, `cSources`, and optionally `systemDeps` to `fir.json`
- Extern interactions have no body — they resolve to C symbols at link time
- Always test with Docker Linux before CI to catch case-sensitivity issues
- Proof libraries export theorems alongside functions; `@[simp]` theorems are applied automatically

---

This is the end of Part I. Part II begins with **Introduction to Theorem Proving** — using First as a proof assistant.

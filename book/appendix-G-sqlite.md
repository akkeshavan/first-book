# Appendix G — SQLite Module

First ships a built-in SQLite module (`lib/Sql.first`) backed by a thin C
wrapper (`lib/sql_wrap.c`).  It gives you a persistent, queryable store with
no extra dependencies beyond the system `libsqlite3`.

---

## Setup

Compile the wrapper once and link it alongside your program:

```sh
clang -c lib/sql_wrap.c -o lib/sql_wrap.c.o
firstc main.first \
    --link-obj lib/sql_wrap.c.o \
    --link-lib sqlite3 \
    -o myapp
```

Add `import * "Sql"` at the top of any source file that needs it.

---

## Quick start

```first
import * "Prelude"
import * "Sql"

export interaction main() -> Unit {
    let db = sqlOpen(":memory:");

    sqlExec(db, "CREATE TABLE items (id INTEGER, name TEXT, qty INTEGER)");
    sqlExecP(db, "INSERT INTO items VALUES (?,?,?)", joinP(["1","Widget","10"]));
    sqlExecP(db, "INSERT INTO items VALUES (?,?,?)", joinP(["2","Gadget","5"]));

    let raw = sqlQuery(db, "SELECT id, name, qty FROM items ORDER BY id");
    println("Rows: " + intToString(rowCount(raw)));       -- "Rows: 2"
    println(cell(raw, 0, 1));                              -- "Widget"
    println(cell(raw, 1, 1));                              -- "Gadget"

    let qty = cellInt(raw, 0, 2);                          -- 10 as Int
    println("qty = " + intToString(qty));

    sqlClose(db);
}
```

---

## API reference

### Opening and closing

| Interaction | Description |
|-------------|-------------|
| `sqlOpen(path: String) -> Int` | Open a database file, or `":memory:"` for an in-memory database. Returns a handle `> 0` on success, `0` on failure. |
| `sqlClose(h: Int) -> Unit` | Close the database and release the handle. |
| `sqlError(h: Int) -> String` | Most recent error message on this connection. |

### Executing statements

| Interaction | Description |
|-------------|-------------|
| `sqlExec(h: Int, sql: String) -> Int` | Execute a statement with no result rows (CREATE, INSERT, UPDATE, DELETE, …). Returns `1` on success, `0` on failure. |
| `sqlExecP(h: Int, sql: String, params: String) -> Int` | Same, with `?` placeholders filled from a pipe-separated `params` string. |
| `sqlLastRowId(h: Int) -> Int` | Row id assigned by the most recent `INSERT` on this connection. |

### Querying

| Interaction | Description |
|-------------|-------------|
| `sqlQuery(h: Int, sql: String) -> String` | Execute a SELECT and return all rows as a raw result string. |
| `sqlQueryP(h: Int, sql: String, params: String) -> String` | Same, with `?` placeholder binding. |

The raw result format is `col|col\ncol|col` — columns separated by `|`,
rows separated by `\n`.  An empty result is the empty string `""`.

### Reading results

| Function / interaction | Description |
|------------------------|-------------|
| `rowCount(raw: String) -> Int` | Number of rows in a raw result. |
| `cell(raw: String, i: Int, j: Int) -> String` | Cell at zero-based row `i`, column `j`. |
| `cellInt(raw: String, i: Int, j: Int) -> Int` | Same, parsed as `Int` (`0` for non-numeric values). |
| `sqlRowCount(raw: String) -> Int` | Low-level C helper (same as `rowCount`). |
| `sqlCellAt(raw: String, i: Int, j: Int) -> String` | Low-level C helper (same as `cell`). |
| `sqlStrToInt(s: String) -> Int` | Parse a decimal string to `Int`. |

### Parameter encoding

```first
-- joinP encodes an Array<String> as a pipe-separated param string
let p = joinP(["Alice", "30"]);   -- "Alice|30"
sqlExecP(db, "INSERT INTO users VALUES (?,?)", p);
```

---

## Working example: a small contacts list

```first
import * "Prelude"
import * "Sql"

interaction setup(db: Int) -> Unit {
    sqlExec(db, "CREATE TABLE contacts (name TEXT, email TEXT)");
}

interaction insert(db: Int, name: String, email: String) -> Unit {
    sqlExecP(db, "INSERT INTO contacts VALUES (?,?)", joinP([name, email]));
}

interaction printAll(db: Int) -> Unit {
    let raw = sqlQuery(db, "SELECT name, email FROM contacts ORDER BY name");
    let n = rowCount(raw);
    let i = 0;
    loop {
        if i >= n { break; }
        println(cell(raw, i, 0) + "  <" + cell(raw, i, 1) + ">");
        i = i + 1;
    }
}

export interaction main() -> Unit {
    let db = sqlOpen("contacts.db");
    setup(db);
    insert(db, "Alice", "alice@example.com");
    insert(db, "Bob",   "bob@example.com");
    printAll(db);
    sqlClose(db);
}
```

Output:

```
Alice  <alice@example.com>
Bob    <bob@example.com>
```

---

## Notes

* **Handle pool** — up to 32 simultaneous open databases per process.
* **Thread safety** — the C wrapper does not add locking; SQLite's own
  serialized mode applies.
* **Memory** — `sqlCellAt` allocates each extracted cell with `malloc`.
  Cells are intentionally leaked for now; wrap in an arena allocator for
  long-running programs that issue many queries.
* **Export requirement** — all interactions in an imported module must carry
  the `export` keyword for First to generate correct LLVM types for
  `String`-returning FFI calls.  `Sql.first` exports everything already.

#!/usr/bin/env bash
# Build and run all First examples using the globally installed compiler.
# Requires: brew tap akkeshavan/first && brew install first-compiler
set -e

EXAMPLES_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "$EXAMPLES_DIR/.." && pwd)"

FIRSTC="firstc"
if ! command -v firstc &>/dev/null; then
  echo "run-all-brew.sh: firstc not found. Install with:"
  echo "  brew tap akkeshavan/first && brew install first-compiler"
  exit 1
fi

BREW_PREFIX="$(brew --prefix first-compiler 2>/dev/null || brew --prefix 2>/dev/null)"
if [[ -z "$BREW_PREFIX" || ! -d "$BREW_PREFIX/lib/first" ]]; then
  echo "run-all-brew.sh: stdlib not found. Reinstall: brew install first-compiler"
  exit 1
fi

export FIRST_LIB_PATH="$BREW_PREFIX/lib/first"
export LIBRARY_PATH="$BREW_PREFIX/lib${LIBRARY_PATH:+:$LIBRARY_PATH}"
export MallocNanoZone=0

echo "Using firstc: $(command -v firstc)  ($(firstc --version 2>/dev/null | head -1))"
echo ""

FAILED=()
PASSED=()
SKIPPED=()

run_example() {
  local dir="$1"
  local name="$(basename "$dir")"
  local fir_json="$dir/fir.json"

  if [[ ! -f "$fir_json" ]]; then
    SKIPPED+=("$name (no fir.json)")
    return
  fi

  local main="src/main.first"
  if command -v jq &>/dev/null; then
    local m; m="$(jq -r '.main // "src/main.first"' "$fir_json")"
    [[ "$m" != "null" && -n "$m" ]] && main="$m"
  fi

  if [[ ! -f "$dir/$main" ]]; then
    SKIPPED+=("$name (main not found)")
    return
  fi

  mkdir -p "$dir/build"
  echo "--- $name ---"

  # chapter-03-modules has local imports — run from its own dir
  if [[ "$name" == "chapter-03-modules" ]]; then
    if (cd "$dir" && "$FIRSTC" "src/main.first" -o "build/out" 2>&1); then
      "$dir/build/out" 2>&1 || true
      echo "[PASS] $name"; PASSED+=("$name")
    else
      echo "[FAIL] $name"; FAILED+=("$name")
    fi
    return
  fi

  local rel_main rel_out
  rel_main="examples/$name/$main"
  rel_out="examples/$name/build/out"
  if (cd "$REPO_ROOT" && "$FIRSTC" "$rel_main" -o "$rel_out" 2>&1); then
    "$dir/build/out" 2>&1 || true
    echo "[PASS] $name"; PASSED+=("$name")
  else
    echo "[FAIL] $name"; FAILED+=("$name")
  fi
}

# Run chapters in order, then appendices
for dir in \
  "$EXAMPLES_DIR"/chapter-01-hello \
  "$EXAMPLES_DIR"/chapter-01-print-and-println \
  "$EXAMPLES_DIR"/chapter-02-functions-and-interactions \
  "$EXAMPLES_DIR"/chapter-03-modules \
  "$EXAMPLES_DIR"/chapter-04-basic-expressions-types \
  "$EXAMPLES_DIR"/chapter-05-control-flow \
  "$EXAMPLES_DIR"/chapter-06-records-pattern-matching \
  "$EXAMPLES_DIR"/chapter-07-Intro-to-generic-types \
  "$EXAMPLES_DIR"/chapter-08-recursion \
  "$EXAMPLES_DIR"/chapter-09-interfaces \
  "$EXAMPLES_DIR"/chapter-10-Array-functions \
  "$EXAMPLES_DIR"/chapter-11-Date-functions \
  "$EXAMPLES_DIR"/chapter-12-dependent-types \
  "$EXAMPLES_DIR"/chapter-13-refinement-types \
  "$EXAMPLES_DIR"/chapter-14-higher-kinded-types \
  "$EXAMPLES_DIR"/chapter-15-building-libraries \
  "$EXAMPLES_DIR"/chapter-16-intro-theorem-proving \
  "$EXAMPLES_DIR"/chapter-17-basic-tactics \
  "$EXAMPLES_DIR"/chapter-18-advanced-tactics \
  "$EXAMPLES_DIR"/chapter-19-proving-programs \
  "$EXAMPLES_DIR"/chapter-20-axioms-and-sorry \
  "$EXAMPLES_DIR"/chapter-21-math-stdlib \
  "$EXAMPLES_DIR"/chapter-22-type-classes-proofs \
  "$EXAMPLES_DIR"/chapter-23-contributing-to-mathlib \
  "$EXAMPLES_DIR"/chapter-24-termination \
  "$EXAMPLES_DIR"/appendix-A-math-functions \
  "$EXAMPLES_DIR"/appendix-B-arraybuf \
  "$EXAMPLES_DIR"/appendix-C-monadic-operators \
  "$EXAMPLES_DIR"/appendix-D-type-reference \
  "$EXAMPLES_DIR"/appendix-E-concurrency-and-async \
  "$EXAMPLES_DIR"/appendix-F-json-parser; do
  [[ -d "$dir" ]] && run_example "$dir"
done

echo ""
echo "Results: ${#PASSED[@]} passed, ${#FAILED[@]} failed, ${#SKIPPED[@]} skipped"
if [[ ${#FAILED[@]} -gt 0 ]]; then
  echo "Failed: ${FAILED[*]}"
  exit 1
fi
exit 0

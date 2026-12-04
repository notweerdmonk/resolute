#!/usr/bin/env bash
# Offline test runner for resolute.
# Usage: ./test/run.sh

set -u

TEST_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

# Absolute repository root: the single source of truth for every fixture, so
# the checkout can live anywhere. An externally supplied value wins.
RESOLUTE_ROOT="${RESOLUTE_ROOT:-$(cd "$TEST_DIR/.." && pwd)}"
export RESOLUTE_ROOT

TMP_DIR="/tmp/avr-tests"
mkdir -p "$TMP_DIR"
mkdir -p "$RESOLUTE_ROOT/scratch/tmp_testrepo"

fail=0
for t in "$TEST_DIR"/test_*.vim; do
  name="$(basename "$t" .vim)"
  out="$TMP_DIR/${name}.log"
  rm -f "$TMP_DIR/${name}.txt"
  if ! vim -Nu NONE -n -es -S "$t" -c 'qa!' < /dev/null > "$out" 2>&1; then
    echo "FAIL $name (vim exited non-zero; see $out)"
    cat "$out"
    fail=1
    continue
  fi
  if [[ ! -f "$TMP_DIR/${name}.txt" ]] || ! grep -q '^PASS$' "$TMP_DIR/${name}.txt"; then
    echo "FAIL $name"
    cat "$out"
    fail=1
  fi
done

PY_TESTS="$TEST_DIR/py/test_shim.py"
for t in "$TEST_DIR"/py/test_*.py; do
  name="$(basename "$t" .py)"
  if command -v python3 >/dev/null 2>&1 && [[ -f "$t" ]]; then
    if ! python3 "$t" -q; then
      echo "FAIL python $name tests"
      fail=1
    fi
  else
    echo "SKIP python $name tests (missing python3 or $t)"
  fi
done

BATS_BIN="$TEST_DIR/tools/bats/bin/bats"
BATS_FILE="$TEST_DIR/bats/git-resolve-conflicts.bats"
if [[ -x "$BATS_BIN" && -f "$BATS_FILE" ]]; then
  if ! "$BATS_BIN" "$BATS_FILE"; then
    echo "FAIL bats (see above)"
    fail=1
  fi
else
  echo "SKIP bats suite (missing $BATS_BIN or $BATS_FILE)"
fi

if [[ $fail -ne 0 ]]; then
  echo "TESTS FAILED"
  exit 1
fi
echo "ALL TESTS PASSED"
exit 0

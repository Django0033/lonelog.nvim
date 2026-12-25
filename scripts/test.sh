#!/usr/bin/env bash
# Run the lonelog.nvim test suite.
#
# This is the project's "applicable checks" command: every test file is a
# standalone Lua script that exits non-zero when it fails. The script runs
# them all, reports every failing suite, and exits non-zero if any failed.
#
# Usage:
#   bash scripts/test.sh                        # every suite in tests/
#   bash scripts/test.sh tests/test_dice.lua    # one or more specific suites
#
# Requires the `lua` interpreter on PATH.

set -uo pipefail

cd "$(dirname "$0")/.." || { echo "test suite: cannot enter the project root" >&2; exit 1; }

if ! command -v lua >/dev/null 2>&1; then
  echo "test suite: the 'lua' interpreter is not installed" >&2
  exit 127
fi

if [ "$#" -gt 0 ]; then
  suites=("$@")
else
  shopt -s nullglob
  suites=(tests/test_*.lua)
fi

if [ "${#suites[@]}" -eq 0 ]; then
  echo "test suite: no test suites found in tests/" >&2
  exit 1
fi

# A suite is a file path: an option-like argument could succeed without one.
for suite in "${suites[@]}"; do
  case "$suite" in
    -*) echo "test suite: '$suite' looks like an option, suites are file paths" >&2; exit 2 ;;
  esac
done

runner=(lua)
command -v timeout >/dev/null 2>&1 && runner=(timeout 300 lua)

failed=()
for suite in "${suites[@]}"; do
  if ! "${runner[@]}" "$suite"; then
    failed+=("$suite")
  fi
done

if [ "${#failed[@]}" -gt 0 ]; then
  echo
  echo "test suite: FAIL (${#failed[@]} of ${#suites[@]} suites failed)"
  for suite in "${failed[@]}"; do
    echo "  - $suite"
  done
  exit 1
fi

echo "test suite: OK (${#suites[@]} suites)"

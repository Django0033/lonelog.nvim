#!/usr/bin/env bash
# Run the lonelog.nvim test suite.
#
# This is the project's "applicable checks" command: every test file is a
# standalone Lua script that exits non-zero when it fails. The script runs
# them all, reports every failing suite, and exits non-zero if any failed.
#
# Usage:
#   bash scripts/test.sh          # run everything
#   bash scripts/test.sh tests/test_dice.lua   # run one suite (extra args are passed through)

set -uo pipefail

cd "$(dirname "$0")/.."

if [ "$#" -gt 0 ]; then
  suites=("$@")
else
  suites=(tests/test_*.lua)
fi

failed=()
for suite in "${suites[@]}"; do
  if ! lua "$suite"; then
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

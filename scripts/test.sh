#!/usr/bin/env bash
# Run the lonelog.nvim test suite.
#
# This is the project's "applicable checks" command: every test file is a
# standalone Lua script that exits non-zero when it fails. The script runs
# them all, reports every failing suite, and exits non-zero if any failed.
#
# Usage:
#   bash scripts/test.sh                        # every suite matching tests/test_*.lua
#   bash scripts/test.sh tests/test_dice.lua    # one or more specific suites
#
# Requires a Lua interpreter on PATH (lua, luajit or lua5.x). The command
# takes no options, and a relative suite path is resolved against the project
# root rather than the caller's working directory.

set -uo pipefail

cd "$(dirname "$0")/.." || { echo "test suite: cannot enter the project root" >&2; exit 1; }

lua_bin=""
for candidate in lua luajit lua5.1 lua5.4; do
  if command -v "$candidate" >/dev/null 2>&1; then
    lua_bin="$candidate"
    break
  fi
done
if [ -z "$lua_bin" ]; then
  echo "test suite: no Lua interpreter found (tried lua, luajit, lua5.1, lua5.4)" >&2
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
    -*) echo "test suite: this command takes no options, suites are file paths" >&2; exit 2 ;;
  esac
  if [ ! -f "$suite" ]; then
    echo "test suite: no such suite file: $suite" >&2
    exit 1
  fi
done

runner=("$lua_bin")
if command -v timeout >/dev/null 2>&1; then
  # 300s per suite: long enough for a slow suite, short enough that a hung
  # one cannot hold the check command forever.
  runner=(timeout 300 "$lua_bin")
else
  echo "test suite: no 'timeout' command available, suites have no time limit" >&2
fi

failed=()
for suite in "${suites[@]}"; do
  "${runner[@]}" "$suite"
  status=$?
  if [ "$status" -ne 0 ]; then
    if [ "$status" -eq 124 ]; then
      echo "test suite: $suite timed out after 300s" >&2
    fi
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

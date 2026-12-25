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
# Needs a Lua interpreter on PATH that understands Lua 5.2 syntax: plain
# Lua 5.1 cannot parse the goto idiom some modules use. The command takes
# no options, and a relative suite path is resolved against the project
# root rather than the caller's working directory.

set -uo pipefail

cd "$(dirname "$0")/.." || { echo "test suite: cannot enter the project root" >&2; exit 1; }

# Pick the first interpreter that can parse Lua 5.2 syntax, not merely the
# first one named lua: a Lua 5.1 build cannot load this repository.
interpreter_candidates=(lua luajit lua5.4 lua5.3 lua5.2)
lua_bin=""
for candidate in "${interpreter_candidates[@]}"; do
  if command -v "$candidate" >/dev/null 2>&1 && printf 'goto c\n::c::\n' | "$candidate" - >/dev/null 2>&1; then
    lua_bin="$candidate"
    break
  fi
done
if [ -z "$lua_bin" ]; then
  echo "test suite: no Lua interpreter with Lua 5.2 syntax found (tried ${interpreter_candidates[*]})" >&2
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

runner=("$lua_bin")
have_timeout=0
if command -v timeout >/dev/null 2>&1; then
  # 300s per suite: long enough for a slow suite, short enough that a hung
  # one cannot hold the check command forever.
  runner=(timeout 300 "$lua_bin")
  have_timeout=1
else
  echo "note: no 'timeout' command available, suites run without a time limit" >&2
fi

failed=()
for suite in "${suites[@]}"; do
  if [ ! -e "$suite" ]; then
    echo "test suite: no such suite file: $suite" >&2
    failed+=("$suite")
    continue
  fi
  if [ ! -f "$suite" ]; then
    echo "test suite: not a regular file: $suite" >&2
    failed+=("$suite")
    continue
  fi
  "${runner[@]}" "$suite"
  status=$?
  if [ "$status" -ne 0 ]; then
    case "$status" in
      124)
        if [ "$have_timeout" -eq 1 ]; then
          echo "test suite: $suite exceeded the 300s limit or exited 124" >&2
        else
          echo "test suite: $suite exited 124" >&2
        fi
        ;;
      125 | 126 | 127) echo "test suite: $suite could not be executed (status $status)" >&2 ;;
    esac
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

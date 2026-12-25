# Verification Report — Lonelog v1.7 Tag State

**Status**: PASS ✅

## Executive Summary

The change makes the plugin read Lonelog v1.7 tags the way the specification defines
them. Before it, the plugin matched the text between the pipes with patterns, so it
could not tell a category from a plain value that contains a colon, a count from a
numeric field, or a removal from a value that starts with a dash. It had no notion of
what an element currently was: the cache kept the tags of the first mention and the
number of mentions, so a character whose health changed or a thread that moved from
Open to Closed still showed its original values, and the deprecated shapes of
Appendix E were not read at all.

The change delivers three capabilities: a pure value model, a pure resolver, and the
wiring that serves the resolved state to the cache, the progress command and the
completion. All 29 test suites pass with 940 assertions and 0 failures.

## Spec Scenario Coverage

### tag-value (27 scenarios)

| # | Scenario | Status | Evidence |
|---|----------|--------|----------|
| 1 | Plain value | ✅ | `plain value` |
| 2 | Plain addition | ✅ | `plain addition` |
| 3 | Removal | ✅ | `removal` |
| 4 | Replacement in both arrow forms | ✅ | `replacement with the greater-than arrow` / `unicode arrow` / `ascii arrow` |
| 5 | Category value, addition and removal | ✅ | `category value` / `category addition` / `category removal` |
| 6 | Numeric field set and adjustment | ✅ | `numeric field set` / `adjustment up` / `adjustment down` |
| 7 | Count set and adjustment | ✅ | `count fixed` / `count adjusted up` / `count adjusted down` |
| 8 | Unknown value is read as a plain value | ✅ | `unknown value is read as a plain value` |
| 9-11 | Category members | ✅ | `category with one member` / `several members` / `member keeps its own spelling` |
| 12-15 | Numeric fields | ✅ | `numeric field set` / `adjusted by a negative amount` / `with a maximum` / `field identity does not depend on position` |
| 16-17 | Counts | ✅ | `count fixed` / `count adjusted` |
| 18-23 | Deprecated shapes carried by a name | ✅ | `count in the name` / `arithmetic in the name` / `wealth arithmetic in the name` / `wealth total without an owner` / `party total without an owner` |
| 24 | Plain value where a category is now expected | ✅ | `plain value where a category is now expected` |
| 25 | Repeated thread state | ✅ | `repeated thread state` |
| 26 | Positional room values | ✅ | `positional room values` |
| 27 | Labelled number after a plain value | ✅ | `labelled number after a plain value` |

### tag-state (36 scenarios)

| # | Scenario group | Status | Evidence |
|---|----------------|--------|----------|
| 1-2 | State shape and occurrence metadata | ✅ | `the state of an element` / `the state carries the occurrence metadata` |
| 3 | A thread carries a single state | ✅ | `a thread carries a single state` |
| 4-6 | A later tag adds, removes, replaces | ✅ | `a later tag adds a value` / `removes a value` / `replaces a value` |
| 7 | A later tag replaces the value of a category | ✅ | `a later tag replaces the value of a category` |
| 8-9 | Numeric field and count adjustments | ✅ | `a later tag adjusts a numeric field` / `adjusts a count` |
| 10 | Order matters | ✅ | `order matters` |
| 11 | A plain value is added once | ✅ | `a plain value is added once` |
| 12-14 | Category value, addition, removal | ✅ | `a category value replaces the category` / `a category addition keeps the previous members` / `a category removal takes one member out` |
| 15-18 | Numeric set and adjustment, count set and adjustment | ✅ | `a numeric set fixes the field` / `a numeric adjustment from an unknown field counts from zero` / `a count set fixes the count` / `a count adjustment from an unknown count counts from zero` |
| 19-21 | Removing and replacing unknown values | ✅ | `removing an unknown value changes nothing` / `replacing an unknown value adds the new one` / `replacing a category member` |
| 22 | The deprecated sequence replaces the value | ✅ | `the deprecated sequence replaces the value` |
| 23 | The accumulation case still adds | ✅ | `the accumulation case still adds` |
| 24 | An explicit addition adds even in the slot case | ✅ | `an explicit addition adds even in the slot case` |
| 25 | An explicit category ends the slot | ✅ | `an explicit category ends the slot` |
| 26-29 | Counters | ✅ | `an absolute counter` / `a timer counter` / `a relative counter adjusts the current value` / `a relative counter from zero` |
| 30-32 | The cache serves the states | ✅ | `tests/test_cache.lua`: the states list, the state on the entity entry, the progress built from the resolved counter |
| 33-34 | A deprecated shape and an unknown value resolve | ✅ | `a deprecated shape resolves` / `an unknown value resolves` |

### tag-notation (21 scenarios)

| # | Scenario | Status | Evidence |
|---|----------|--------|----------|
| 1 | A tag of every core type | ✅ | `test_tags`: eight type cases |
| 2 | The name is mandatory | ✅ | `an empty name yields no tag` |
| 3 | An unknown type is still a tag | ✅ | `an unknown type is still a tag` |
| 4 | A reference tag | ✅ | `[#N:Jonah]` in the type table |
| 5-7 | An event, a clock, the deprecated event-with-counter | ✅ | `an event carries no counter` / `a clock carries a counter` / `the deprecated event with a counter is a clock` |
| 8 | The two types are not merged in the cache | ✅ | `test_cache`: `the event is not a progress element` |
| 9-11 | Absolute and relative progress | ✅ | the counter cases |
| 12 | The relative form is resolved against the previous value | ✅ | `test_cache`: `progress: Sospecha current 4 / max 6` |
| 13-14 | The progress command resolves through the state | ✅ | `test_progress`: `clock increments from the resolved state` / `increments through a relative record` |
| 15-17 | The thread state | ✅ | `the thread state is set` / `is changed` / `the deprecated repeated state` |
| 18-19 | The deprecated count in the name, a count as a value | ✅ | `the deprecated count in the name` / `a count written as a value` |
| 20-21 | Completion of the values | ✅ | `test_completion`: `the plain values of the element are offered` / `the categories of the element are offered` / `the name position still completes names` |

## Test Results

| Test File | Type | Tests | Pass | Fail |
|-----------|------|-------|------|------|
| `tests/test_tag_value.lua` | Unit (new) | 34 | 34 | 0 |
| `tests/test_tag_state.lua` | Unit (new) | 41 | 41 | 0 |
| `tests/test_tags.lua` | Unit (extended) | 44 | 44 | 0 |
| `tests/test_cache.lua` | Integration (extended) | 194 | 194 | 0 |
| `tests/test_progress.lua` | Unit (extended) | 32 | 32 | 0 |
| `tests/test_completion.lua` | Unit (new) | 4 | 4 | 0 |
| `tests/test_spec_conformance.lua` | Conformance | 127 checks | 127 | 0 |
| All other suites | Regression | 468 | 468 | 0 |
| **Total** | | **940** | **940** | **0** |

## Behavioral Changes

Intentional and required by the specification:

1. **An event and a clock are different types.** An event carries no counter; a clock
   and a track carry `X/Y`; a timer carries `X`. An event that carries a counter is the
   deprecated clock shape and is read as a clock.
2. **The deprecated shapes of Appendix E are read with their current meaning**, not
   rejected: the count in the name, the arithmetic in the name, the missing owner, the
   plain value where a category is now expected, the repeated thread state, the
   positional room values.
3. **A plain value accumulates**, except when the element's known plain values come
   only from the deprecated single-value shape, where the later value replaces the
   earlier one. An explicit addition always accumulates.
4. **The cache serves the resolved state** of every element, as a list and on each
   entity entry, and the progress array is built from the resolved counters, so an
   element whose counter was only recorded relatively is visible.
5. **The progress command reads the current value from the resolved state** instead of
   matching the line, so the relative forms work.
6. **The completion offers the values known for the element**, not only the names.

## Deviations from Spec (per apply-progress)

The value model and the name splitter take an optional context, because three of the
deprecated shapes of Appendix E are only distinguishable by the type of the tag. The
value object carries `max`. `plain_add` is the plugin's own convention, carried over so
the tags already written keep their meaning. The deprecated slot is scoped by the
deprecated shape rather than by the shape of the tags. The counter shape is
`{current, max}`, with no `relative` key. Two files outside the phase were touched for
compatibility: the session summary and one integration expectation.

None of these is a breaking change for the plugin's public API.

## Open Findings Carried Forward

- The interpreter probe of the test runner accepts the first interpreter that parses a
  `goto` chunk, which is a proxy rather than a check against the repository's own
  sources. It was verified that LuaJIT 2.1 parses them.
- `state.single_value_slot` is a public field whose meaning changed with the slot
  scope. A consumer comparing a state deeply must tolerate it.

## Artifacts

| Artifact | Path | Role |
|----------|------|------|
| Value model | `lua/lonelog/parsers/tag_value.lua` | One tag value → one kind |
| Resolver | `lua/lonelog/parsers/tag_state.lua` | The tags of one element → its state |
| Tag parser | `lua/lonelog/parsers/tags.lua` | Types, counters, deprecated shapes |
| Cache | `lua/lonelog/cache/init.lua` | Serves the resolved states |
| Progress | `lua/lonelog/commands/progress.lua` | Increments through the resolved state |
| Completion | `lua/lonelog/completion.lua` | Completes the known values |
| Tests | `tests/test_tag_value.lua`, `tests/test_tag_state.lua`, `tests/test_tags.lua`, `tests/test_cache.lua`, `tests/test_progress.lua`, `tests/test_completion.lua` | 349 cases |

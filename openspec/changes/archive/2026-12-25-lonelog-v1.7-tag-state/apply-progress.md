# Apply Progress — Lonelog v1.7 Tag State

## Mode

Strict TDD (`openspec/config.yaml`: `strict_tdd: true`, custom standalone Lua runner).

## Delivery

| Item | Value |
|------|-------|
| Strategy | `ask-on-risk` → user chose **feature-branch-chain** |
| Tracker | `feat/lonelog-v1.7-roll-lines-tracker` |
| Slice branches | `s6-tag-value`, `s7-tag-state`, `s8-tag-notation` |
| Review budget | 400 changed lines per PR |
| Size exception | **Approved by the maintainer for the value-model slice** (571 lines). The resolver slice landed at 589 and the integration slice at 917 |

## Files Changed

| File | Action | What Was Done |
|------|--------|---------------|
| `lua/lonelog/parsers/tag_value.lua` | Created | Pure value model: one tag value → one kind (plain, plain addition, removal, replacement, category, category addition and removal, numeric field set and adjustment, count set and adjustment). Deprecated shapes carried by a name are split out; deprecated shapes carried by a value are reported with the shape they were |
| `tests/test_tag_value.lua` | Created | 34 cases, no mocks |
| `lua/lonelog/parsers/tag_state.lua` | Created | Pure resolver: the ordered tags of one element → its state (plain values, categories, numeric fields, counts, counter, thread state) plus the occurrence metadata |
| `tests/test_tag_state.lua` | Created | 41 cases, no mocks |
| `lua/lonelog/parsers/tags.lua` | Modified | `E` and `Clock` are distinct; the deprecated event-with-counter is a clock; the name splitter is wired; the counter is exposed in a normalised form and kept visible in the values list |
| `lua/lonelog/cache/init.lua` | Modified | Resolves the states on refresh, serves `data.states`, attaches `state` to every entity entry, builds `data.progress` from the resolved counters |
| `lua/lonelog/commands/progress.lua` | Modified | The increment reads the current value from the resolver and writes the counter in the element's own form |
| `lua/lonelog/completion.lua` | Modified | The value position completes the values known for the element |
| `lua/lonelog/commands/summary/init.lua` | Modified | Compatibility: the summary accepts the new progress type names |
| `tests/test_tags.lua`, `tests/test_cache.lua`, `tests/test_progress.lua`, `tests/test_completion.lua` | Modified / Created | Scenario coverage for the integration |
| `tests/test_integration.lua` | Modified | A clock written in the deprecated event form now resolves as a clock |

## TDD Cycle Evidence

| Task | Test File | Layer | Safety Net | RED | GREEN | TRIANGULATE | REFACTOR |
|------|-----------|-------|------------|-----|-------|-------------|----------|
| 1.1-1.6 value model | `tests/test_tag_value.lua` | Unit | ✅ 867 green (baseline) | ✅ 4 RED groups: module absent · categories not recognised · numeric and count kinds not recognised · deprecated shapes not recognised | ✅ 34/34 | ✅ 27 spec scenarios | ✅ table-driven cases, branches merged |
| 2.1-2.6 resolver | `tests/test_tag_state.lua` | Unit | ✅ baseline green | ✅ **one rule broken at a time, by mutation**, with the mutation reverted: accumulation · numeric base · the slot · the counters | ✅ 41/41 | ✅ 34 spec scenarios + 7 regressions | ✅ the shape pre-analysis removed; the flag is now maintained by the values themselves |
| 3.1-3.8 integration | `tests/test_tags.lua`, `tests/test_cache.lua`, `tests/test_progress.lua`, `tests/test_completion.lua` | Unit + Integration | ✅ baseline green | ✅ 4 RED groups: types and counters · the states served · the increment through the state · the value completion | ✅ 29 suites green | ✅ 21 spec scenarios | ✅ the tag parser's `parse_lines` extracted as a pure function |
| Correction | `tests/test_tag_state.lua` | Unit | ✅ 29 suites green | ✅ `values length: got 1, expected 2` for a location and for a player character | ✅ 41/41 | ✅ the location and character cases added | ✅ the deprecated shape replaces the shape pre-analysis |

### Test Summary

- **Total suites**: 29 (28 before this change, plus the completion suite)
- **Assertions passing**: 940, 0 failed
- **Layers used**: Unit (value model, resolver, tags, progress, completion), Integration (cache, integration suite)

## Deviations from Design

1. **The value model and the name splitter take an optional context.** Three of the eight deprecated shapes of Appendix E §E.3 are carried by a value whose syntax alone cannot be recognised — a thread's state, a room's first value, an NPC's state are only distinguishable by the type of the tag — and two more have identical syntax with different meanings (`[Inv:Torch-1]` is a count, `[Wealth:Gold+15]` is a numeric field).
2. **The value object carries `max`**, which the design's class does not list but the resolver algorithm reads for `N/M`.
3. **`plain_add` is the plugin's own convention, not a source requirement.** The sources define `+` and `-` for category members only; the plugin's existing parser and its tag-update keymap already treat `+captured` as an addition, so the syntax was carried over rather than changing the meaning of the tags already written.
4. **The deprecated single-value slot is scoped by the deprecated shape**, not by the shape of the tags. Appendix E §E.3 shows that shape on an NPC, and the core writes the current form of an NPC's traits as one tag with several values, so a single plain value of another type stays a trait and accumulates.
5. **The counter shape is `{current, max}`**, with no `relative` key; whether a counter is relative is inferable from the tag.
6. **Two files outside the phase were touched for compatibility**: the session summary, which has to accept the new progress type names, and the integration expectation of a clock written in the deprecated event form.
7. **The legacy `M.find_in_lines` matcher is kept as public API** but is no longer on the increment path.

## Post-Verification Corrections

Two defects were found by the orchestrator while reviewing the first implementation rounds and
fixed in a second TDD round each:

1. **The value model flagged the first plain value of any NPC tag as deprecated**, which
   reported the core's own current form `[N:Jonah|friendly|wounded]` as deprecated. The flag
   is now set only when the tag carries exactly one plain value and no category.
2. **The deprecated slot was scoped by the shape of the tags**, so a location whose traits
   were written in two tags lost the first one. The slot is now scoped by the deprecated
   shape itself, which is what Appendix E §E.3 describes.

A third defect was in the spec itself: the cache scenario and the single-value-slot
requirement contradicted each other. The spec was corrected, and the resolver follows it.

## Status

3/3 phases complete (tasks 0.1-0.4 of the master plan are the fixture phase; this change
covers the value model, the resolver and the integration). Verification passed: 29 suites,
940 assertions, 0 failures. Ready for archive.

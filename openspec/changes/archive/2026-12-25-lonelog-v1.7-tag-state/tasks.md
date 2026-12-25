# Tasks: Lonelog v1.7 Tag State

Each task is one work unit: it names the files it touches, and it is
completed with an explicit RED-then-GREEN TDD cycle. The review budget of
this repository is about 400 changed lines per phase; the estimate at the head
of each phase is the planned size of that phase.

## Phase 1 — Value model (tag-value capability) — ≈380 changed lines

- [ ] 1.1 RED: create `tests/test_tag_value.lua` — one case per value kind of
      Appendix D §D.5.4 (plain, removal, replacement in both arrow forms,
      category, category add, category remove, numeric set, numeric adjust,
      count set, count adjust) and one case for a value that matches no
      syntax, which MUST be read as a plain value. Run
      `lua tests/test_tag_value.lua` and confirm it fails because
      `lonelog.parsers.tag_value` does not exist.
- [ ] 1.2 GREEN: create `lua/lonelog/parsers/tag_value.lua` — pure module
      exporting `parse_value(raw)` and `parse_values(raw)`, returning the
      value objects described in `design.md`. No Neovim API, no mocks.
- [ ] 1.3 RED/GREEN: categories and their members — a case for
      `[PC:Jonah|trait:friendly,curious]` (one category, two members) and one
      for `[N:Guardia|status:alert]`; the member MUST NOT keep the category
      prefix. RED first, then the implementation in `tag_value.lua`.
- [ ] 1.4 RED/GREEN: numeric fields and counts — cases for `HP 8`, `HP+3`,
      `HP-2`, `cargas 2/5` (field with a maximum) and `×6`, `×+2`, `×-1`;
      the field MUST be identified by its label and not by its position.
- [ ] 1.5 RED/GREEN: deprecated shapes carried by the name — cases for
      `[N:Bandits×6]`, `[Inv:Torch-1]`, `[Wealth:Gold+15]`, `[Wealth:Gold 45]`
      and `[Party:Gold 150]`; add `split_deprecated_name(name)` to
      `tag_value.lua` and have `parsers/tags.lua` call it for the name.
- [ ] 1.6 RED/GREEN: deprecated shapes carried by a value — cases for
      `[N:Guard|alert]` (a plain value), `[Thread:Escape|Closed]` (the thread
      state) and `[R:3|cleared|library]` (status first, then a plain value);
      the value MUST report `deprecated = true` and the shape it came from.

## Phase 2 — State resolver (tag-state capability) — ≈390 changed lines

- [ ] 2.1 RED: create `tests/test_tag_state.lua` — the shape of the state and
      the occurrence metadata (`first_seen`, `last_seen`, `mention_count`,
      `lines`), and the keying by type **and** name, so `[N:Jonah]` and
      `[PC:Jonah]` are two elements. Run `lua tests/test_tag_state.lua` and
      confirm it fails because `lonelog.parsers.tag_state` does not exist.
- [ ] 2.2 GREEN: create `lua/lonelog/parsers/tag_state.lua` — `resolve(tags)`
      and `apply_value(state, value)`, pure functions over tables, no Neovim
      API and no mocks.
- [ ] 2.3 RED/GREEN: accumulation order — the cases of the core accumulation
      table: `[N:Jonah|friendly|injured]` then `[N:Jonah|captured]` adds,
      `-injured` removes, `friendly>hostile` replaces, `status:unconscious`
      replaces what the category held.
- [ ] 2.4 RED/GREEN: numeric fields and counts in the state — `HP 8` fixes,
      `HP-2` adjusts from the known value, `HP-2` on an unknown field counts
      from zero, `×6` fixes the count, `×-1` adjusts it.
- [ ] 2.5 RED/GREEN: the deprecated single-value slot — `[N:Guard|alert]` then
      `[N:Guard|unconscious]` resolves to `unconscious` alone, while
      `[N:Jonah|friendly|injured]` then `[N:Jonah|captured]` keeps the three
      values, and an explicit category ends the slot.
- [ ] 2.6 RED/GREEN: counters and robustness — the absolute counters
      (`Clock 3/6`, `Timer 4`), the relative counters (`Clock:Sospecha+1`,
      `Track:Escape+2`, `Timer:Amanecer-1`) resolved against the previous
      value, the single state of a thread, and the rule that a deprecated
      shape or an unknown value never discards the element it mentions.

## Phase 3 — Types, cache, progress and completion (tag-notation capability) — ≈390 changed lines

- [ ] 3.1 RED: extend `tests/test_tags.lua` — `E` and `Clock` are distinct
      types, a `Clock` carries `{current, max}` and an `E` carries no
      counter, the deprecated `[E:Alerta 3/6]` is read as a clock, the name
      may carry a counter (`Clock:Sospecha 3/6`, `Clock:Sospecha+1`,
      `Timer:Amanecer-1`) and the name stays free of it. RED first.
- [ ] 3.2 GREEN: modify `lua/lonelog/parsers/tags.lua` — add the normalised
      type and the `counter` field (`kind = "absolute" | "relative"`), keep
      every field the parser exposes today, and stop folding `CLOCK` into `E`.
- [ ] 3.3 RED: extend `tests/test_cache.lua` — `cache.get(bufnr).states`
      holds the resolved state of every element, each entity entry carries a
      `state` field, and the progress array is built from the resolved
      counters (a clock recorded only relatively still appears).
- [ ] 3.4 GREEN: modify `lua/lonelog/cache/init.lua` — resolve the states on
      refresh, serve `data.states`, attach the state to every entity entry
      and build `data.progress` from the resolved counters.
- [ ] 3.5 RED: extend `tests/test_progress.lua` — the increment takes the
      current value from the resolved state, not from a regex over the
      lines: a clock at `3/6` becomes `4/6`, and a clock whose only records
      are relative (`[Clock:Sospecha 2/6]`, `[Clock:Sospecha+1]`) is
      incremented from `3` to `4`.
- [ ] 3.6 GREEN: modify `lua/lonelog/commands/progress.lua` — read the
      current value through the state resolver, write the counter in the
      element's own form, and insert a fresh tag when the element is unknown.
- [ ] 3.7 RED: create `tests/test_completion.lua` — in the value position the
      completion offers the plain values and the categories of the element
      being written; in the name position it still offers names and no
      values.
- [ ] 3.8 GREEN: modify `lua/lonelog/completion.lua` — complete the values
      from the cached tag list, reusing the existing per-changedtick cache.

## Phase 4 — Verification — ≈120 changed lines

- [ ] 4.1 Run the full suite with `bash scripts/test.sh` — every suite
      green, the new suites included; record the counts.
- [ ] 4.2 Write `openspec/changes/lonelog-v1.7-tag-state/apply-progress.md`
      with the TDD cycle evidence of every phase.
- [ ] 4.3 Write `openspec/changes/lonelog-v1.7-tag-state/verify-report.md`
      with the scenario coverage and the evidence.
- [ ] 4.4 Promote the three capabilities to living specs under
      `openspec/specs/tag-value/spec.md`, `openspec/specs/tag-state/spec.md`
      and `openspec/specs/tag-notation/spec.md`, then archive the change.

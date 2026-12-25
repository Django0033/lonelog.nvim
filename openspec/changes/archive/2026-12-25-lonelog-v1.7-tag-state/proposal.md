# Proposal: Lonelog v1.7 Tag State

## Intent

The plugin reads v1.4-era tags: `parsers/tags.lua` splits a tag into a name
plus a flat list of strings, and `cache/init.lua` aggregates those strings
without ever resolving them. The v1.7 standard makes a tag a **statement about
an element that accumulates**: a later tag sums its values into what is
already known, categories replace what a category held, `old>new` replaces a
value, `HP-2` adjusts a number, `×N` fixes a count, and the name is the owner
of what it tracks.

Three defects follow from that gap:

- `[N:Jonah|friendly]` then `[N:Jonah|captured]` leaves the plugin unable to
  say what is now known about Jonah — the values are stored, never resolved.
- `Clock` and `E` are the same type to the plugin (`cache/init.lua` folds
  `CLOCK` into `E`), although v1.7 makes them distinct: `E` is a notable
  event with no counter, `Clock` is a threat that fills up.
- The progress command finds a clock by regex-matching a line
  (`commands/progress.lua`), so it cannot increment a clock whose value was
  recorded relatively (`[Clock:Sospecha+1]`) or in a form it does not
  recognise.

The deprecated shapes of Appendix E are not a migration burden to be cleaned
up: they must keep their current meaning and never be rejected.

## Scope

### In Scope

1. A model of tag values: plain value, removal (`-value`), replacement
   (`old>new`, `old→new`), category value (`category:value`), category
   add/remove (`category:+value`, `category:-value`), numeric field set
   (`Stat N`), numeric field adjust (`Stat+N`, `Stat-N`), count set (`×N`),
   count adjust (`×+N`, `×-N`).
2. Categories and their members (`trait:friendly,curious` is one category
   value with two members).
3. The deprecated tag shapes of Appendix E, read with their current meaning:
   `[N:Bandits×6]`, `[Inv:Torch-1]`, `[Wealth:Gold+15]`, `[Wealth:Gold 45]`,
   `[Party:Gold 150]`, `[N:Guard|alert]`, `[Thread:Escape|Closed]`,
   `[R:3|cleared|library]`.
4. A state resolver: given the ordered tags that mention one element, compute
   its current state — plain values, categories with their members, numeric
   fields, the count and (for a thread) the single state — with later tags
   accumulating over earlier ones.
5. The cache serving that resolved state per element, keeping the existing
   `first_seen`, `last_seen` and `mention_count`.
6. Tag types: `Clock` and `E` distinct; `Clock`/`Track` carry `X/Y`, `Timer`
   carries `X`, `E` carries no counter; an `E` carrying `X/Y` is the
   deprecated clock shape and is read as a clock; a thread has exactly one
   state, changed with `old>new`.
7. Progress: the relative forms `[Clock:Sospecha+1]`, `[Track:Escape+2]`,
   `[Timer:Amanecer-1]`, and the command that inserts and increments
   progress, resolving the current value through the state instead of by
   matching the line.
8. Completion of tag values, not only tag names.

### Out of Scope

- The `d:` roll lines and the dice grammar (shipped in
  `2026-12-25-lonelog-v1.7-roll-lines`).
- `tbl:` table forms and oracle notation (later phases).
- Scene POV and Lead/Assist actors, meta note labels (later phases).
- The add-ons (combat, dungeon, resources): their own notations are audited
  in a later phase. This change only makes the core tag machinery able to
  read the shapes the add-ons already write.
- The documentation refresh (`doc/lonelog.txt` still says v1.4.1).
- Rejecting or rewriting user logs: the deprecated shapes are read, never
  rewritten.

## Capabilities

### New Capabilities

- `tag-value`: The model of a tag value and of the deprecated shapes. Covers
  the value kinds and their syntax, categories and their members, numeric
  fields and counts, removal and replacement, and the deprecated shapes with
  the meaning each one keeps.
- `tag-state`: The resolver that turns the ordered tags of an element into
  its current state, and the cache that serves that state next to the
  existing occurrence metadata.
- `tag-notation`: The tag format itself: the types and what each may carry,
  `Clock` versus `E`, the progress forms including the relative ones, the
  thread's single state, the rule that a count never belongs to the name, and
  the completion of values.

### Modified Capabilities

- None. The existing `parsed-elements-cache` capability keeps its shape; the
  resolved state is added to it as an additional field, which this change
  specifies inside `tag-state` rather than as a delta of the old capability.

## Approach

1. **Value model first** (`parsers/tag_value.lua`): a pure function from a
   value string to a value object. No Neovim API, so it is testable without
   mocks. The deprecated shapes are recognised here, each producing the value
   kind it stands for.
2. **State resolver** (`parsers/tag_state.lua`): a pure function from the
   ordered tag list to the resolved state of each element. It applies values
   in document order, so later tags accumulate over earlier ones.
3. **Parser alignment** (`parsers/tags.lua`): the tag parser keeps its
   existing fields for compatibility and adds the counter (absolute or
   relative) that the name carries, and the normalised type that separates
   `Clock` from `E`.
4. **Cache** (`cache/init.lua`): the refresh step resolves the state of every
   element and serves it, keeping `first_seen`, `last_seen` and
   `mention_count` as they are today. The progress array is built from the
   resolved state, so a clock recorded relatively is visible.
5. **Progress command** (`commands/progress.lua`): the current value comes
   from the state resolver, not from a regex over the buffer lines.
6. **Completion** (`completion.lua`): the value position of a tag completes
   the values already known for that element.

## Affected Areas

| Area | Impact | Description |
|------|--------|-------------|
| `lua/lonelog/parsers/tag_value.lua` | New | The value model: kinds, categories, numeric fields, counts, deprecated shapes |
| `lua/lonelog/parsers/tag_state.lua` | New | The resolver: ordered tags → resolved state |
| `lua/lonelog/parsers/tags.lua` | Modified | Normalised type, counter in the name (absolute or relative), reference detection |
| `lua/lonelog/cache/init.lua` | Modified | Serve the resolved state per element; build progress from the resolved state |
| `lua/lonelog/commands/progress.lua` | Modified | Resolve the current value through the state instead of matching the line |
| `lua/lonelog/completion.lua` | Modified | Complete tag values, not only tag names |
| `tests/test_tag_value.lua` | New | The value model, including the deprecated shapes |
| `tests/test_tag_state.lua` | New | The resolver and the accumulation rules |
| `tests/test_tags.lua` | Modified | Type normalisation, counters in the name |
| `tests/test_cache.lua` | Modified | The resolved state in the cache output |
| `tests/test_progress.lua` | Modified | Increment through the state, relative forms |
| `tests/test_completion.lua` | New | Completion of values |

## Risks

| Risk | Likelihood | Mitigation |
|------|------------|------------|
| A deprecated shape is mistaken for a current one and silently changes the meaning of a log | Med | Every row of Appendix E's two tag tables has its own scenario, and the parser reports the value it read (`deprecated = true`) so the read is observable |
| The plain-value accumulation rule contradicts the deprecated single-value example (`[N:Guard\|alert]` then `[N:Guard\|unconscious]`) | High | The conflict is documented in the `tag-state` spec; the rule that satisfies both cited examples is stated explicitly and is the only place where the two sources are in tension |
| Resolving the state on every cache refresh costs more than the plain aggregation | Low | The resolver is a single pass over the already parsed tag list; no extra buffer scan |
| Progress increments break for logs whose clock was written in a form the parser does not know | Med | The increment reads the current value from the state resolver, which reads every documented form, and inserts a fresh tag when the element is unknown |
| The counter moves out of the `tags` list and breaks the pickers that show it | Med | The tag parser keeps the counter in the existing `tags` list as well; the change is additive |
| Completion of values slows the typing path | Low | The completion reuses the cache that already holds the tag list; the value list is derived, not reparsed |

## Rollback Plan

Revert the Lua changes: delete `lua/lonelog/parsers/tag_value.lua` and
`lua/lonelog/parsers/tag_state.lua`, revert `parsers/tags.lua`,
`cache/init.lua`, `commands/progress.lua` and `completion.lua` to their
previous state. The new test files remain and fail — they are the RED
contract for the next attempt and are harmless to the plugin runtime. No
persisted state is touched: no config key is added, no user log is rewritten,
and the cache is rebuilt from the buffer on every changedtick.

## Dependencies

- Neovim `vim.api.nvim_buf_get_lines` / `nvim_buf_set_lines` and
  `nvim_buf_get_changedtick` (already used by the cache and the progress
  command).
- No new external dependencies.
- The value model and the resolver are pure Lua over strings and tables, and
  need no Neovim API at all.

## Success Criteria

- [ ] Every value kind of Appendix D §D.5.4 is parsed into a value object
      with the expected kind, and the deprecated shapes of Appendix E §E.3
      are read with their current meaning and never rejected
- [ ] `[N:Jonah|friendly|injured]` followed by `[N:Jonah|captured]` resolves
      to the values `friendly`, `injured` and `captured`
- [ ] `[N:Guard|alert]` followed by `[N:Guard|unconscious]` resolves to the
      status `unconscious`
- [ ] `cache.get(bufnr)` serves the resolved state of every element next to
      `first_seen`, `last_seen` and `mention_count`
- [ ] `Clock` and `E` are distinct types, and an `E` carrying `X/Y` is read
      as a clock
- [ ] `[Clock:Sospecha+1]` and `[Timer:Amanecer-1]` resolve to a counter one
      step from the previous value, and the progress command increments
      through the resolved state
- [ ] The completion offers the values known for the element being written
- [ ] All existing suites still pass; the new suites pass

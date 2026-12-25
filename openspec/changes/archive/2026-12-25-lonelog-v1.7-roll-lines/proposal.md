# Proposal: Lonelog v1.7 Roll Lines

## Intent

`roll_line.process_line()` rejects every canonical v1.7 dice line: it takes
everything after `d:`, splits it on commas, and feeds each fragment to
`dice.roll()` as a bare notation. `d: Sigilo d6=5 vs ND 4 -> Éxito` fails with
"Invalid dice notation". The `<leader>lR` keymap — the plugin's primary
workflow — is therefore unusable on v1.7 logs.

Three further defects share the same root cause (a v1.4-era notation
grammar): `kh`/`kl` are parsed but never applied (advantage rolls all dice),
`vs` is treated as a success/failure comparison (v1.7 defines it as neutral),
and the individual-dice bracket form is the only shape understood.

## Scope

### In Scope

1. New parser at `lua/lonelog/parsers/roll.lua` — parses the canonical v1.7
   dice line into structured components, and the deprecated v1.6 shapes with
   their current meaning.
2. Rewrite the dice line in place: replace only the total, preserve label,
   context, target and verdict byte for byte.
3. Verdict rewriting: update the judgment token only when the comparison
   derives it, in the language and abbreviation already present in the line.
4. Dice grammar: keep/drop family (`kh`/`kl`/`k`/`dh`/`dl`/`d`), percentile
   (`d%`), Fudge/Fate variants (`dF`, `dF.1`, `dF.2`), pool success counting
   (`>=`, `<`, `>`), deprecated `>>` read as a pool, and the space-before-`=`
   rule.
5. Spec conformance fixtures (`tests/fixtures/`) transcribed literally from
   the Lonelog v1.7 core, Appendix D/E and the Dice Notation add-on.
6. Cache reads v1.7 roll lines so session statistics count them.

### Out of Scope

- Tag accumulation, entity state resolution, `Clock` vs `E` — Phase 2.
- `tbl:` table forms and oracle notation — Phase 3.
- Scene POV, Lead/Assist actors, meta note labels — Phase 4.
- Unsupported dice constructs (`r`, `u`, `cs`, `cf`, `s`, grouped `{}`,
  `//descriptions`, `min`/`max`): read without breaking or reject with a clear
  error. NOT silently mis-parsed.
- Random Event on Fate Check doubles (Phase 3).

## Capabilities

### New Capabilities

- `roll-line-notation`: Parse and rewrite Lonelog dice lines in both the
  canonical v1.7 shape and the deprecated shapes, preserving everything but
  the total, and keeping the verdict truthful.
- `dice-notation`: Resolve the dice expression grammar subset the plugin
  writes and reads, with correct keep/drop semantics, pools, percentile and
  Fudge/Fate dice, and the space-before-`=` rule.

### Modified Capabilities

- `roll-statistics`: The cache MUST count v1.7 dice lines in session
  statistics. Requirements delta: `parse_dice_line` SHALL accept
  `d: <label> <dice>=<total> [vs <target>] -> <result>` in addition to the
  legacy bracket form.

## Approach

1. **Fixtures first** (Phase 0): transcribe the spec examples into
   `tests/fixtures/v1_7_spec.md` and `tests/fixtures/legacy_spec.md`, and
   build `tests/test_spec_conformance.lua` as the contract harness. No
   production code is touched in this step.
2. **Parser** (Phase 1): `parsers/roll.lua` returns a component table.
   Pure function, no Neovim API — testable without mocks.
3. **Rewriter**: `roll_line.process_line()` delegates parsing to the parser
   and rewrites only the total span.
4. **Dice grammar**: `dice.parse_notation()` gains the keep/drop family and
   the rest of the subset; `dice.build_display()` always emits `= <total>`.
5. **Verdicts**: a separate helper decides whether the verdict token may be
   rewritten, and in which language.
6. **Cache**: `cache.parse_dice_line()` accepts both shapes.

## Affected Areas

| Area | Impact | Description |
|------|--------|-------------|
| `lua/lonelog/parsers/roll.lua` | New | Canonical + deprecated dice line parser, verdict rules |
| `lua/lonelog/roll_line.lua` | Modified | Delegate to parser; rewrite only the total |
| `lua/lonelog/dice.lua` | Modified | Keep/drop, percentile, Fudge variants, pools, display |
| `lua/lonelog/cache/init.lua` | Modified | `parse_dice_line` accepts the v1.7 shape |
| `tests/fixtures/v1_7_spec.md` | New | Spec examples, transcribed |
| `tests/fixtures/legacy_spec.md` | New | Deprecated shapes from Appendix E |
| `tests/test_spec_conformance.lua` | New | Conformance harness |
| `tests/test_roll_parser.lua` | New | Parser unit tests |
| `tests/test_dice.lua` | Modified | Grammar + display tests |
| `tests/test_roll_line.lua` | Modified | Rewrite tests |
| `tests/test_cache.lua` | Modified | v1.7 line counting |

## Risks

| Risk | Likelihood | Mitigation |
|------|------------|------------|
| Rewriting loses user text (label, target, verdict) | Med | Rewrite is a span replacement computed from the parser; a test asserts every non-total character of the line is unchanged |
| `vs` neutrality breaks users who expect Success/Fail | Med | Applies to the v1.7 shape; legacy shape keeps current behaviour until logs are migrated |
| Keep/drop changes totals, invalidating prior assumptions | Med | Tests pin the exact totals for `4d6dl1`, `2d20kh1`, `4d6kh3`; the wiki's own examples are the fixtures |
| Confusing dice compare points with core comparisons | Low | Two separate modules: `dice.lua` (expression grammar) vs `parsers/roll.lua` (core comparison). Documented in the design |
| Parser mis-reads a deprecated shape as a v1.7 shape | Low | The legacy fixture enumerates every row of Appendix E's deprecation tables |

## Rollback Plan

Revert the Lua changes: delete `lua/lonelog/parsers/roll.lua`, revert
`roll_line.lua`, `dice.lua` and `cache/init.lua` to their previous state. The
new test files remain and fail — they are the RED contract for the next
attempt, and are harmless to the plugin runtime. No persisted state is
touched: no config keys are added in this change.

## Dependencies

- Neovim `vim.api.nvim_buf_get_lines` / `nvim_buf_set_lines` (already used)
- `vim.list_slice` (already used in `dice.lua`)
- No new external dependencies

## Success Criteria

- [ ] Every canonical v1.7 dice line in `tests/fixtures/v1_7_spec.md` parses
      into the expected components
- [ ] Every deprecated shape in `tests/fixtures/legacy_spec.md` parses with
      its current meaning
- [ ] `d: Sigilo d6=5 vs ND 4 -> Éxito` survives a roll with label, target
      and verdict unchanged and only the total replaced
- [ ] `2d20kh1` keeps the highest die only; `4d6dl1` drops the lowest only
- [ ] `vs` never yields a Success/Fail verdict
- [ ] A judgment token is rewritten only for a deriving comparison, and in
      the language found in the line
- [ ] All 24 existing suites still pass; new suites pass

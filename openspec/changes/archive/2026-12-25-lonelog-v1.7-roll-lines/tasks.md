# Tasks: Lonelog v1.7 Roll Lines

## Phase 0 — Conformance fixtures

- [ ] 0.1 Create `tests/fixtures/v1_7_spec.md` — transcribe literally from
      `lonelog.md` (core), `lonelog-especificacion.md` (D/E) and
      `lonelog-dados.md`: every dice line, every tag, every progress form,
      every scene id, every meta note, every table form, every deprecated
      shape. One example per line, with the source section noted.
- [ ] 0.2 Create `tests/fixtures/legacy_spec.md` — one entry per row of
      Appendix E's two deprecation tables (lines and tags).
- [ ] 0.3 Create `tests/helpers/spec.lua` — fixture reader + expected/actual
      diff helper.
- [ ] 0.4 Create `tests/test_spec_conformance.lua` — harness that runs the
      fixtures against the parsers and reports every mismatch. Cases the
      current production code already supports pass; the rest are RED and
      stay RED until the later phases land.

## Phase 1 — Dice grammar (dice-notation capability)

- [ ] 1.1 RED: extend `tests/test_dice.lua` with keep/drop cases
      (`2d20kh1`, `4d6dl1`, `3d10k1`, `4d6dh1`) asserting the exact kept
      dice and the total.
- [ ] 1.2 GREEN: extend `parse_notation` in `lua/lonelog/dice.lua` to parse
      the keep/drop family, strip it from the dice expression, and apply it
      in `M.roll`.
- [ ] 1.3 RED/GREEN: percentile `d%` and Fudge/Fate variants `dF`, `dF.1`,
      `dF.2`.
- [ ] 1.4 RED/GREEN: pool success counting via `>=`, `<`, `>`; the deprecated
      `>>` reads as a pool with `>=` semantics.
- [ ] 1.5 RED/GREEN: space rule — `2d6!=13` vs `2d6! =13`, `2d6!>4` compare
      point belongs to the exploding modifier.
- [ ] 1.6 RED/GREEN: display always includes `= <total>`; operator spacing
      (`2d6+3 vs 8`).
- [ ] 1.7 RED/GREEN: unsupported constructs (`r`, `u`, `cs`, `cf`, `s`, `{}`,
      `//`, `min`, `max`) return an explicit error naming the construct.

## Phase 2 — Roll line parser (roll-line-notation capability)

- [ ] 2.1 RED: create `tests/test_roll_parser.lua` covering every canonical
      shape in `tests/fixtures/v1_7_spec.md`.
- [ ] 2.2 GREEN: create `lua/lonelog/parsers/roll.lua` — pure function,
      returns the component table.
- [ ] 2.3 RED/GREEN: deprecated shapes from `tests/fixtures/legacy_spec.md`
      (`≤`, no-arrow verdict, bracketed context, `2d6+3[4, 2] = 10`).
- [ ] 2.4 RED/GREEN: individual die results vs roll context disambiguation.
- [ ] 2.5 RED/GREEN: core comparison semantics — `>=`, `≥`, `<` derive; `vs`
      neutral, including level lists `vs 4,8`.

## Phase 3 — Rewrite in place

- [ ] 3.1 RED: extend `tests/test_roll_line.lua` — the total is replaced and
      every other character of the line is unchanged (label with spaces,
      context, target, verdict, individual results).
- [ ] 3.2 GREEN: rewrite `lua/lonelog/roll_line.lua` to delegate to
      `parsers/roll.lua` and replace only the total span.
- [ ] 3.3 RED/GREEN: verdict rewriting — rewritten only for a deriving
      comparison with a judgment token, in the language and abbreviation
      found in the line; free text and `vs` untouched.
- [ ] 3.4 RED/GREEN: bare comparison `d: 5≥4 -> S` re-evaluates the verdict
      without rolling dice.
- [ ] 3.5 RED/GREEN: multi-expression lines `d: 2d6, 1d8` keep working.

## Phase 4 — Cache and statistics

- [ ] 4.1 RED: extend `tests/test_cache.lua` — a canonical v1.7 line is
      counted in `data.rolls`.
- [ ] 4.2 GREEN: `parse_dice_line` in `lua/lonelog/cache/init.lua` accepts the
      canonical shape.

## Phase 5 — Apply/verify

- [ ] 5.1 Run the full suite: `for f in tests/test_*.lua; do lua "$f"; done`
      — all green, 24 + new files.
- [ ] 5.2 Write `apply-progress.md` with the TDD cycle evidence table.
- [ ] 5.3 Write `verify-report.md` with scenario coverage and evidence.
- [ ] 5.4 Write `openspec/specs/roll-line-notation/spec.md` and
      `openspec/specs/dice-notation/spec.md` (living capabilities) and apply
      the `roll-statistics` delta.

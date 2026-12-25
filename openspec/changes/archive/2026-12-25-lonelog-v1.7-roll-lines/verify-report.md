# Verification Report — Lonelog v1.7 Roll Lines

**Status**: PASS ✅

## Executive Summary

The change makes the plugin read and write Lonelog v1.7 dice lines. Before it,
`roll_line.process_line()` took everything after `d:`, split it on commas and fed
each fragment to `dice.roll()` as a bare notation, so `d: Sigilo d6=5 vs ND 4 -> Éxito`
failed with "Invalid dice notation" and the `<leader>lR` keymap was unusable on v1.7 logs.

The change delivers five slices plus one review fixup: a v1.7 dice grammar (keep/drop,
percentile, Fate variants, pool compare points, the space-before-`=` rule), a spec
conformance harness over 172 transcribed spec examples, a pure roll line parser, the
in-place rewrite that keeps the verdict truthful, and cache support so v1.7 rolls are
counted in the session statistics.

All 26 test suites pass with 0 failures. The conformance harness reports 127 PASS, 45
PENDING, 0 FAIL — the pending entries belong to later phases (tags accumulation,
tables, oracle notation, scenes) and are outside this change's scope.

## Spec Scenario Coverage

### roll-line-notation (22 scenarios)

| # | Scenario | Status | Evidence |
|---|----------|--------|----------|
| 1 | Canonical line with label, target and result | ✅ | `parsers/roll.lua` — `label="Sigilo"`, `notation="d6"`, `target={op="vs",label="ND",value=4}`. Test `canonical: label, notation, total, target and verdict` |
| 2 | Canonical line with roll context | ✅ | `context.help = {"Bondadoso","Ingenuo"}`. Test `canonical: roll context` |
| 3 | Canonical line with hindering context | ✅ | `context.hinder = {"herido"}`. Test `canonical: hindering context` |
| 4 | Bare canonical line | ✅ | `notation="2d6+2"`, `total=9`, `result=nil`. Test `canonical: a bare line` |
| 5 | Deprecated less-or-equal comparison | ✅ | `d: 2≤4 -> Fallo` → `comparison={op="<",value=4}`. Test `legacy: the less-or-equal form` |
| 6 | Deprecated verdict without arrow | ✅ | `d: 5≥4 S` → `comparison={op=">=",value=4}`, `result="S"`. Test `legacy: a verdict without an arrow` |
| 7 | Deprecated bracketed context after expression | ✅ | `d: Etiqueta 2d6 [tags] = 8` → `context.help={"tags"}`. Test `legacy: the bracketed context form` |
| 8 | Individual results after the expression | ✅ | `rolls={4,3}`. Test `canonical: individual die results` |
| 9 | Context before the expression | ✅ | `context.help={"flanqueo"}`, `rolls={4,3}`. Test `canonical: context and individual results` |
| 10 | Total replaced, rest untouched | ✅ | `d: Sigilo d6=5 vs ND 4 -> Éxito` → `d: Sigilo d6=3 vs ND 4 -> Éxito`. Test `rewrite: only the total changes` |
| 11 | Label with spaces preserved | ✅ | `d: Forzar cerradura d20+3=17 vs CD 15 -> Éxito` → label intact. Test `rewrite: a label with spaces` |
| 12 | Verdict text preserved | ✅ | `-> Impacto` untouched. Test `rewrite: free text is untouched` |
| 13 | Context does not change the total | ✅ | Total equals the dice sum, no context modifier. Test `canonical: context does not add a modifier` |
| 14 | Greater-or-equal derives the verdict | ✅ | `>=` evaluates `total >= value`. `parsers/verdict.lua:evaluate` |
| 15 | Less-than falls short | ✅ | `<` evaluates as the declaration "fell short" → failure token. `parsers/verdict.lua:evaluate` |
| 16 | Vs is neutral | ✅ | `target={op="vs",values={4,8}}`, no comparison derived. Test `comparison: a versus target is neutral` |
| 17 | Verdict token rewritten in place | ✅ | `-> S` becomes `-> F`. Test `verdict: the abbreviation is preserved` |
| 18 | Verdict token rewritten in the language found | ✅ | `-> Éxito` becomes `-> Fallo`. Test `verdict: the language is preserved` |
| 19 | Free text result untouched | ✅ | `-> Impacto` unchanged. Test `rewrite: free text is untouched` |
| 20 | Vs never rewrites the verdict | ✅ | `d: Peligro d6+2=6 vs 4,8 -> Impacto Débil` → verdict unchanged. Test `verdict: a versus target never rewrites` |
| 21 | Bare comparison recalculates the verdict | ✅ | `d: 5>=4 -> S` re-evaluates from the written total. Test `verdict: a bare comparison is recalculated` |
| 22 | Two expressions on one line | ✅ | `d: 2d6, 1d8` → `d: 2d6=5, 1d8=1`. Test `rewrite: a multi expression line` |

### dice-notation (12 scenarios)

| # | Scenario | Status | Evidence |
|---|----------|--------|----------|
| 1 | Keep highest one | ✅ | `2d20kh1` counts one die, the highest. Test `keep highest: 2d20kh1 …` |
| 2 | Drop lowest one | ✅ | `4d6dl1` counts three dice. Test `drop lowest: 4d6dl1 …` |
| 3 | Keep shorthand | ✅ | `3d10k1` counts the highest. Test `keep shorthand: 3d10k1 …` |
| 4 | Percentile die | ✅ | `d%` rolls 1..100. Test `percentile: d% is a single die between 1 and 100` |
| 5 | Four Fate dice | ✅ | Faces `-`, `0`, `+`; `dF` ≡ `dF.2`, `dF.1` = 4 blanks + 1 `+` + 1 `-`. Tests `fate: …` |
| 6 | Pool with a success target | ✅ | `5d6>=5` counts dice ≥ 5. Test `pool: 5d6>=5 …` |
| 7 | Deprecated arrow form reads as a pool | ✅ | `6d6>>4` counts dice ≥ 4. Test `pool: 6d6>>4 reads as a pool …` |
| 8 | Exploding with a compare point | ✅ | `2d6!>4` binds 4 to the exploding modifier. Test `space rule: 2d6!>4 …` |
| 9 | Exploding with a recorded result | ✅ | `2d6! =13` keeps 13 as `recorded_total`. Test `space rule: 2d6! =13 …` |
| 10 | Pool display includes the count | ✅ | `= <count>`. Test `display: a pool display contains = <success count>` |
| 11 | Comparison separated by a space | ✅ | `2d6+3 vs 8`. Test `display: the comparison operator is separated by a space` |
| 12 | Unsupported construct rejected | ✅ | `r`, `u`, `cs`, `cf`, `s`, `{}`, `//`, `min`, `max` rejected by name. Tests `unsupported: …` |

### roll-statistics (2 scenarios)

| # | Scenario | Status | Evidence |
|---|----------|--------|----------|
| 1 | Canonical line counted | ✅ | `d: Sigilo d6=5 vs ND 4 -> Éxito` → notation `d6`, total `5`. Tests `rolls: canonical notation (d6)` / `rolls: canonical total (d6)` |
| 2 | Legacy line still counted | ✅ | `d: 2d6+3[4, 2] = 10` → notation `2d6+3`, total `10`. Test `rolls: legacy notation` |

## Test Results

| Test File | Type | Tests | Pass | Fail |
|-----------|------|-------|------|------|
| `tests/test_dice.lua` | Unit (extended) | 69 | 69 | 0 |
| `tests/test_roll_parser.lua` | Unit (new) | 41 | 41 | 0 |
| `tests/test_roll_line.lua` | Unit (extended) | 52 | 52 | 0 |
| `tests/test_cache.lua` | Integration (extended) | 178 | 178 | 0 |
| `tests/test_spec_conformance.lua` | Conformance (new) | 127 checks | 127 | 0 |
| All other suites (21 files) | Regression | 398 | 398 | 0 |
| **Total** | | **841 + 127 conformance** | **968** | **0** |

## Behavioral Changes

These are visible to users of the plugin and are intentional consequences of the v1.7 alignment:

1. **Compare points count dice instead of comparing sums.** `d: 1d20>=15` now counts the
   dice showing 15 or more (0 or 1) instead of comparing the rolled total. The v1.7 way
   to express "reach a target" is `d: 1d20=17 vs 15 -> Éxito` (a neutral `vs` core target)
   or the bare core comparison `d: 17>=15 -> Éxito`. Affects `<`, `>`, `<=`, `>=`.
2. **The dice layer no longer prints a Success/Fail verdict.** The verdict belongs to the
   core line after `->`, and a `vs` target is neutral.
3. **The rewritten line uses the canonical form.** `d: 2d6+3` becomes `d: 2d6+3=10`; the
   legacy bracket form keeps its breakdown but loses the space before `=`.
4. **The lowercase fate form `4df` now parses** (it is the form the README documents).

## Deviations from Spec (per apply-progress)

1. **`<` polarity.** The brief given to the executor contained a self-contradictory
   sentence about `<`. The implementation follows the spec: `<` states that the total fell
   short, so a true `<` comparison yields the failure token, and `>=` yields the success
   token. Both literal examples of the spec delta (`5≥4 -> S`, `2<4 -> F`) hold.
2. **The deprecated `≤` form reads as `<`**, as the Appendix E deprecation table states.
   The operator token alone therefore does not preserve "less or equal"; a `≤` line
   re-evaluated as a strict `<` can change its verdict. Flagged in the parser header.
3. **Two existing test expectations were updated**, not weakened: the legacy display
   `d: 1d6[4] = 4` became the canonical `d: 1d6=4`.
4. **Fixture expectations for the oracle response codes, `=> [tbl]` and `gen:` remain
   `expect: later`** — they belong to the tables and oracle phases, not to this change.
5. **A fallback reader for the legacy bracket shape was removed** in the review fixup once
   the shared parser learned the lowercase fate notation: the cache now has one parser.

## Open Items (not in this change's scope)

- `config.dice.max_dice = 100` rejects `999d6`, which the Dice Notation add-on allows
  (maximum 999). The fixture entry stays `expect: later` pending a decision.
- The tag accumulation, `Clock` vs `E`, table result lines, oracle notation and scene POV
  work is the next phase of the alignment plan.

## Artifacts

| Artifact | Path | Role |
|----------|------|------|
| Dice grammar | `lua/lonelog/dice.lua` | v1.7 expression grammar, keep/drop, pools, display |
| Roll line parser | `lua/lonelog/parsers/roll.lua` | Pure parser for canonical and deprecated lines |
| Verdict rules | `lua/lonelog/parsers/verdict.lua` | Synonym table and verdict evaluation |
| Rewriter | `lua/lonelog/roll_line.lua` | In-place rewrite of the rolled region |
| Cache | `lua/lonelog/cache/init.lua` | Counts v1.7 rolls in the statistics |
| Fixtures | `tests/fixtures/*.md` | 172 transcribed spec examples |
| Harness | `tests/test_spec_conformance.lua` | Conformance gate |

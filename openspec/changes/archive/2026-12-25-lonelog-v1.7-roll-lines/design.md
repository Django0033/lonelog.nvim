# Design: Lonelog v1.7 Roll Lines

## Architecture Decisions

Decisions the implementer must take, with the option the plan recommends:

| # | Decision | Options | Recommendation | Why |
|---|---|---|---|---|
| D1 | Parser location | `parsers/roll.lua` · internal to `roll_line.lua` | `parsers/roll.lua` | Consistent with `parsers/` (data extraction, no UI); `roll_line.lua` stays the rewrite orchestrator. Precedent: `parsers/combat.lua` |
| D2 | Result granularity | components table · callbacks | table `{kind, label, context, notation, rolls, total, target, comparison, result, legacy, raw}` | Serializable, testable, and a single source for both the rewriter and the verifier |
| D3 | How the rewrite happens | rebuild the line · span replacement | span replacement: the parser returns the positions of the components | Guarantees D-2 (everything else intact) without re-parsing with regex |
| D4 | Shape detection | heuristic · config flag · both | **both**: detection by shape, with `config.notation_version = "auto"\|"1.7"\|"legacy"` | A v1.7 log must not fall back to the legacy shape when rolling; a legacy log must not change shape either |
| D5 | Verdicts | synonym table · per-language rules | synonym table: each token → `{language, abbreviation, positive, negative}`; the verifier picks the token with the same language and abbreviation as the one in the line | Fulfils "everything in English in the plugin" without losing fidelity to the user's log |
| D6 | `vs` | binary · neutral | neutral (D.3 of the master plan) | D.3.4 of Appendix D |
| D7 | Pools | reuse `calc_total` · new branch | new branch in `dice.lua`, reusing the existing `target_mode = "successes"` logic | The plugin already has `>>` with that semantics; it is the same code, renamed |
| D8 | Fixtures | one `.md` · one `.lua` with tables | **`.md`** in `tests/fixtures/`, read at runtime by the test | The fixture is literal spec text: if the spec changes, the fixture shows it |
| D9 | Location of the dice grammar | `dice.lua` · separate module `dice_grammar.lua` | `dice.lua` (extend `parse_notation`) | `dice.lua` already has `parse_notation`; splitting it now is noise. The relevant separation is **dice** vs **core**, and that already exists (D6) |

## Test Mock Requirements

Required by the `design` rule in `config.yaml`:

- `parsers/roll.lua` → **no mocks**: pure function over strings.
- `dice.lua` → `vim.deepcopy` (already used in `config.lua:111`), `vim.list_slice`.
- `roll_line.lua` → mock of `vim.api.nvim_buf_get_lines` / `nvim_buf_set_lines`,
  `vim.notify`, `vim.log.levels`.
- `cache/init.lua` → `vim.api.nvim_buf_get_lines`, `vim.api.nvim_buf_get_changedtick`.

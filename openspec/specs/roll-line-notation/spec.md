# Roll Line Notation Specification

## Purpose

Parse a Lonelog dice line — canonical v1.7 or a deprecated shape — into
structured components, and rewrite the line in place so that only the total
changes. The rewrite MUST preserve the label, roll context, target and
verdict exactly as written, and MUST keep the verdict truthful with respect
to the comparison the line declares.

## Requirements

### Requirement: Canonical shape detection

The parser MUST recognise the canonical v1.7 shape
`d: [label] <context> <dice>[+mod]=<total> [vs <target>] -> <result>` and
MUST parse it into the component table. Parts other than `d:` and the result
MAY be omitted. The parser MUST ALSO recognise the deprecated shapes listed
in Appendix E and parse them with their current meaning.

#### Scenario: Canonical line with label, target and result

- GIVEN the line `d: Sigilo d6=5 vs ND 4 -> Éxito`
- WHEN the line is parsed
- THEN `label` SHALL be `Sigilo`, `notation` SHALL be `d6`, `total` SHALL be
  `5`, `target.label` SHALL be `ND`, `target.value` SHALL be `4`,
  `target.op` SHALL be `vs`, and `result` SHALL be `Éxito`

#### Scenario: Canonical line with roll context

- GIVEN the line `d: Investigar +[Bondadoso, Ingenuo] 2d6=8 -> Mixto`
- WHEN the line is parsed
- THEN `context.help` SHALL contain `Bondadoso` and `Ingenuo`, `notation`
  SHALL be `2d6`, and `total` SHALL be `8`

#### Scenario: Canonical line with hindering context

- GIVEN the line `d: Sigilo +[cobertura] -[herido] d6=3 vs ND 4 -> Fallo`
- WHEN the line is parsed
- THEN `context.help` SHALL contain `cobertura` and `context.hinder` SHALL
  contain `herido`

#### Scenario: Bare canonical line

- GIVEN the line `d: 2d6+2=9`
- WHEN the line is parsed
- THEN `notation` SHALL be `2d6+2`, `total` SHALL be `9`, and `result`
  SHALL be `nil`

#### Scenario: Deprecated less-or-equal comparison

- GIVEN the line `d: 2≤4 -> Fallo`
- WHEN the line is parsed
- THEN the comparison SHALL be read as `<` against `4`, preserving the
  current meaning of the deprecated form

#### Scenario: Deprecated verdict without arrow

- GIVEN the line `d: 5≥4 S`
- WHEN the line is parsed
- THEN `comparison.op` SHALL be `>=`, `comparison.value` SHALL be `4`, and
  `result` SHALL be `S`

#### Scenario: Deprecated bracketed context after expression

- GIVEN the line `d: Etiqueta 2d6 [tags] = 8`
- WHEN the line is parsed
- THEN `context` SHALL contain `tags` and `total` SHALL be `8`

### Requirement: Individual die results

Brackets appearing immediately after the dice expression and before `=`
SHALL be parsed as individual die results. Brackets appearing before the
dice expression SHALL be parsed as roll context. The two MUST NOT be
confused.

#### Scenario: Individual results after the expression

- GIVEN the line `d: Golpear 2d6+2[4, 3]=9 -> Impacto`
- WHEN the line is parsed
- THEN `rolls` SHALL be `{4, 3}` and `total` SHALL be `9`

#### Scenario: Context before the expression

- GIVEN the line `d: Golpear +[flanqueo] -[herido] 2d6+2[4, 3]=9 -> Impacto`
- WHEN the line is parsed
- THEN `context.help` SHALL contain `flanqueo`, `context.hinder` SHALL contain
  `herido`, and `rolls` SHALL be `{4, 3}`

### Requirement: Rewrite preserves everything but the total

Rewriting a dice line MUST replace only the total span. The label, roll
context, target, individual results and verdict MUST remain byte for byte
identical. When the line has no `-> <result>`, the rewrite MAY append it.

#### Scenario: Total replaced, rest untouched

- GIVEN the line `d: Sigilo d6=5 vs ND 4 -> Éxito`
- WHEN the line is rewritten with a new total of `2`
- THEN the result SHALL be `d: Sigilo d6=2 vs ND 4 -> Éxito`

#### Scenario: Label with spaces preserved

- GIVEN the line `d: Forzar cerradura d20+3=17 vs CD 15 -> Éxito`
- WHEN the line is rewritten with a new total of `9`
- THEN the result SHALL be
  `d: Forzar cerradura d20+3=9 vs CD 15 -> Éxito`

#### Scenario: Verdict text preserved

- GIVEN the line `d: Atacar 2d6+2=9 -> Impacto`
- WHEN the line is rewritten
- THEN the result SHALL end with `-> Impacto` and the verdict MUST NOT be
  replaced by a Success/Fail token

### Requirement: Roll context is descriptive

Roll context MUST NOT alter the total. The parser MUST preserve context in
the rewritten line. The total of a line with context SHALL equal the total of
the dice expression alone.

#### Scenario: Context does not change the total

- GIVEN the line `d: Investigar +[Bondadoso, Ingenuo] 2d6=8 -> Mixto`
- WHEN the line is rewritten with the same dice expression
- THEN the total SHALL remain the sum of the dice, with no context modifier

### Requirement: Core comparison semantics

A comparison operator SHALL declare a true comparison. `>=` and `≥` mean the
total reaches or exceeds the target; `<` means the total falls short. `vs`
MUST be treated as neutral: it MUST NOT determine a verdict on its own.

#### Scenario: Greater-or-equal derives the verdict

- GIVEN the line `d: Sigilo d6=5 >= 4 -> S`
- WHEN the total is 5
- THEN the comparison SHALL evaluate as reaching the target

#### Scenario: Less-than falls short

- GIVEN the line `d: Sigilo d6=5 < 6 -> F`
- WHEN the total is 5
- THEN the comparison SHALL evaluate as falling short

#### Scenario: Vs is neutral

- GIVEN the line `d: Peligro d6+2=6 vs 4,8 -> Impacto Débil`
- WHEN the line is parsed
- THEN the target SHALL be a level list `{4, 8}` and the parser MUST NOT
  derive a success/failure verdict from it

### Requirement: Verdict rewriting rules

The verdict token SHALL be rewritten ONLY when the line declares a
deriving comparison (`>=`, `≥`, `<`) AND the current result is a recognised
judgment token. A free-text result MUST be left untouched. The rewritten
token SHALL use the language and abbreviation found in the line.

#### Scenario: Verdict token rewritten in place

- GIVEN the line `d: Sigilo d6=5 >= 4 -> S`
- WHEN the line is rewritten with a total of `2`
- THEN the result SHALL be `d: Sigilo d6=2 >= 4 -> F` — the abbreviation
  `S`/`F` is preserved

#### Scenario: Verdict token rewritten in the language found

- GIVEN the line `d: Sigilo d6=5 >= 4 -> Éxito`
- WHEN the line is rewritten with a total of `2`
- THEN the result SHALL be `d: Sigilo d6=2 >= 4 -> Fallo` — the Spanish
  token is preserved, not replaced by an English one

#### Scenario: Free text result untouched

- GIVEN the line `d: Atacar 2d6+2=9 -> Impacto`
- WHEN the line is rewritten with a failing total
- THEN the result SHALL still read `-> Impacto`

#### Scenario: Vs never rewrites the verdict

- GIVEN the line `d: Peligro d6+2=6 vs 4,8 -> Impacto Débil`
- WHEN the line is rewritten with a total of `1`
- THEN the result SHALL still read `-> Impacto Débil`

#### Scenario: Bare comparison recalculates the verdict

- GIVEN the line `d: 5≥4 -> S`
- WHEN the verdict is re-evaluated
- THEN the verdict SHALL become `F` — no dice are rolled; the written total
  is compared

### Requirement: Multi-expression lines

A dice line MAY carry several expressions separated by commas. The legacy
multi-roll form MUST continue to work unchanged.

#### Scenario: Two expressions on one line

- GIVEN the line `d: 2d6, 1d8`
- WHEN the line is rewritten
- THEN both expressions SHALL be rolled and both totals written back

## Testing Expectations

| Area | Test | Priority |
|------|------|----------|
| Canonical shapes | Label, target, result, context, bare | MUST |
| Deprecated shapes | `≤`, no-arrow verdict, bracketed context | MUST |
| Individual results | After expression vs context before expression | MUST |
| Rewrite | Total replaced, rest byte-identical | MUST |
| Context | No numeric effect | MUST |
| Comparison | `>=`, `<`, `vs` neutrality, level lists | MUST |
| Verdict | Rewritten in place, language preserved, free text intact | MUST |
| Multi-expression | Comma-separated rolls | MUST |

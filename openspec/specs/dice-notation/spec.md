# Dice Notation Specification

## Purpose

Resolve the dice expressions that appear inside a Lonelog `d:` line: the
keep/drop family, percentile and Fudge/Fate dice, pool success counting, the
deprecated `>>` form, and the space-before-`=` rule that distinguishes a
recorded result from a compare point.

## Requirements

### Requirement: Keep and drop modifiers

The expression grammar SHALL parse and apply `kh{n}`, `kl{n}`, `k{n}`,
`dh{n}`, `dl{n}` and `d{n}`. `k` MUST mean keep highest, `d` MUST mean drop
lowest, `kh`/`kl` MUST mean keep highest/lowest and `dh`/`dl` MUST mean drop
highest/lowest. Kept dice SHALL be the ones counted in the total, and dropped
dice SHALL NOT be counted.

#### Scenario: Keep highest one

- GIVEN the expression `2d20kh1`
- WHEN it is rolled
- THEN exactly one die SHALL be counted and it SHALL be the highest of the
  two

#### Scenario: Drop lowest one

- GIVEN the expression `4d6dl1`
- WHEN it is rolled
- THEN exactly three dice SHALL be counted and the lowest SHALL be dropped

#### Scenario: Keep shorthand

- GIVEN the expression `3d10k1`
- WHEN it is rolled
- THEN exactly one die SHALL be counted and it SHALL be the highest

### Requirement: Percentile dice

`d%` SHALL be equivalent to `d100`.

#### Scenario: Percentile die

- GIVEN the expression `d%`
- WHEN it is rolled
- THEN the result SHALL be an integer between 1 and 100

### Requirement: Fudge and Fate dice

`dF` SHALL mean a Fudge die and SHALL be equivalent to `dF.2`. `dF.1` SHALL
be a die with four blanks, one `+` and one `-`. `dF.2` SHALL have two of
each face.

#### Scenario: Four Fate dice

- GIVEN the expression `4dF`
- WHEN it is rolled
- THEN each die SHALL be one of `-`, `0`, `+` and the total SHALL be the
  sum with `-` = -1 and `+` = +1

### Requirement: Pool success counting

A compare point attached to the expression SHALL count the dice that meet it
instead of summing their values. `>=`, `<` and `>` SHALL be supported as
pool targets. The deprecated `>>{n}` form SHALL be read as a pool counting
dice greater than or equal to `n`.

#### Scenario: Pool with a success target

- GIVEN the expression `5d6>=5`
- WHEN it is rolled
- THEN the total SHALL be the number of dice showing 5 or 6

#### Scenario: Deprecated arrow form reads as a pool

- GIVEN the expression `6d6>>4`
- WHEN it is rolled
- THEN the total SHALL be the number of dice showing 4, 5 or 6

### Requirement: Space before the equals sign

An expression that carries a compare point, or that ends with a modifier
that accepts one (`!`, `r`, `u`, `cs`, `cf`), SHALL be written with a space
before the `=` that records the result. The parser MUST distinguish
`2d6!=13` (explode with any result but 13) from `2d6! =13` (a recorded 13).

#### Scenario: Exploding with a compare point

- GIVEN the expression `2d6!>4`
- WHEN it is parsed
- THEN `4` SHALL be the compare point of the exploding modifier, and NOT a
  pool success target

#### Scenario: Exploding with a recorded result

- GIVEN the expression `2d6! =13`
- WHEN it is parsed
- THEN `13` SHALL be the recorded total, not a compare point

### Requirement: Display format

The display string SHALL always include the total as `= <total>`, including
pool success counts. Dice breakdowns SHALL be bracketed and SHALL appear
before the `=`. The comparison operator SHALL be separated by a space.

#### Scenario: Pool display includes the count

- GIVEN the expression `6d6>=4`
- WHEN it is displayed
- THEN the display SHALL contain `= ` followed by the success count

#### Scenario: Comparison separated by a space

- GIVEN the expression `2d6+3 vs 8`
- WHEN it is displayed
- THEN the display SHALL read `2d6+3 vs 8`, not `2d6+3vs8`

### Requirement: Unsupported constructs

Constructs outside the supported subset (`r`, `u`, `cs`, `cf`, `s`,
grouped `{}` expressions, `//descriptions`, `min{n}`, `max{n}`) SHALL NOT be
silently mis-parsed. The parser MUST either reject them with an explicit
error naming the construct, or read them without altering the total.

#### Scenario: Unsupported construct rejected

- GIVEN the expression `4d6r`
- WHEN it is parsed
- THEN the parser MUST return an error naming `r` as unsupported, and MUST
  NOT roll it as a plain `4d6`

## Testing Expectations

| Area | Test | Priority |
|------|------|----------|
| Keep/drop | `kh`, `kl`, `k`, `dh`, `dl`, `d` | MUST |
| Percentile | `d%` | MUST |
| Fudge/Fate | `dF`, `dF.1`, `dF.2` | MUST |
| Pools | `>=`, `<`, `>`, deprecated `>>` | MUST |
| Space rule | `2d6!=13` vs `2d6! =13`, `2d6!>4` | MUST |
| Display | total always present, operator spacing | MUST |
| Unsupported | explicit error | MUST |

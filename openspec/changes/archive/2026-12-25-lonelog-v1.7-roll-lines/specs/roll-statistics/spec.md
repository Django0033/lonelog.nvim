# Roll Statistics — Delta

## ADDED Requirements

### Requirement: Cache reads v1.7 dice lines

`parse_dice_line` SHALL accept the canonical v1.7 dice line
`d: <label> <dice>=<total> [vs <target>] -> <result>` in addition to the
legacy bracketed form, so that v1.7 rolls are counted in session statistics.

#### Scenario: Canonical line counted

- GIVEN the line `d: Sigilo d6=5 vs ND 4 -> Éxito`
- WHEN the cache parses the buffer
- THEN one roll entry SHALL be produced with the notation `d6` and total `5`

#### Scenario: Legacy line still counted

- GIVEN the line `d: 2d6+3[4, 2] = 10`
- WHEN the cache parses the buffer
- THEN one roll entry SHALL be produced as before

# Tag Value Specification

## Purpose

Model the values a Lonelog tag may carry. A value is one of a plain value, a
removal, a replacement, a category value, a category addition or removal, a
numeric field set or adjustment, and a count set or adjustment — plus the
deprecated tag shapes of Appendix E §E.3, which keep their current meaning
and are never rejected.

## Requirements

### Requirement: Value kinds and their syntax

A tag value MUST be parsed into exactly one kind, recognised by its syntax,
per Appendix D §D.5.4 and §D.5.7. The kinds and their syntax are: a plain
value (`friendly`), a plain addition (`+captured`), a removal (`-injured`), a
replacement (`friendly>hostile`, `friendly→hostile` or `friendly->hostile`), a
category value (`status:alert`), a category addition (`status:+alert`), a
category removal (`status:-alert`), a numeric field set (`HP 8`), a numeric
field adjustment (`HP+3`, `HP-2`), a count set (`×6`) and a count adjustment
(`×+2`, `×-1`).

The plain addition `+captured` is the plugin's own convention, carried over
from the existing parser and advertised by the tag-update keymap. The sources
define the `+` and `-` prefixes for category members only (§D.5.4), so this
kind extends that syntax to plain values; it MUST be recognised so that a
value written as an explicit addition keeps the meaning the plugin already
gives it.

A value that matches none of these syntaxes MUST be read as a plain value.
A value MUST NOT be rejected: a tag with an unknown value is still a tag.

#### Scenario: Plain value

- GIVEN the tag `[N:Jonah|friendly]`
- WHEN its values are parsed
- THEN the value SHALL have kind `plain` and value `friendly`

#### Scenario: Plain addition

- GIVEN the tag `[N:Jonah|+captured]`
- WHEN its values are parsed
- THEN the value SHALL have kind `plain_add` and value `captured`, and the
  `+` SHALL NOT be part of the value

#### Scenario: Removal

- GIVEN the tag `[N:Jonah|-injured]`
- WHEN its values are parsed
- THEN the value SHALL have kind `removal` and value `injured`

#### Scenario: Replacement in both arrow forms

- GIVEN the tags `[N:Jonah|friendly>hostile]` and `[N:Jonah|friendly→hostile]`
- WHEN their values are parsed
- THEN each SHALL have kind `replacement`, old `friendly` and new `hostile`

#### Scenario: Category value, addition and removal

- GIVEN the tags `[N:Guard|status:alert]`, `[N:Guard|status:+alert]` and
  `[N:Guard|status:-alert]`
- WHEN their values are parsed
- THEN they SHALL have kinds `category`, `category_add` and `category_remove`,
  each with category `status`

#### Scenario: Numeric field set and adjustment

- GIVEN the tags `[PC:Alex|HP 8]`, `[PC:Alex|HP+3]` and `[PC:Alex|HP-2]`
- WHEN their values are parsed
- THEN they SHALL have kinds `numeric_set`, `numeric_adjust` and
  `numeric_adjust`, each with field `HP`, and the adjustments SHALL carry
  amounts `3` and `-2`

#### Scenario: Count set and adjustment

- GIVEN the tags `[N:Bandits|×6]`, `[N:Bandits|×+2]` and `[N:Bandits|×-1]`
- WHEN their values are parsed
- THEN they SHALL have kinds `count_set`, `count_adjust` and `count_adjust`,
  with amounts `6`, `2` and `-1`

#### Scenario: Unknown value is read as a plain value

- GIVEN the tag `[N:Jonah|!odd]`
- WHEN its values are parsed
- THEN the value SHALL have kind `plain` and value `!odd`, and the parse
  SHALL NOT fail

### Requirement: Categories and their members

Per Appendix D §D.5.2 a value MAY be grouped as `category:v,v`, and per
§D.5.4 a value written as `category:value` replaces what the category held.
A category value therefore carries a category name and an ordered list of
members; a member MUST be stored without the category prefix.

#### Scenario: Category with one member

- GIVEN the tag `[N:Guardia|status:alert]`
- WHEN its values are parsed
- THEN the value SHALL have category `status` and members `{alert}`

#### Scenario: Category with several members

- GIVEN the tag `[PC:Jonah|trait:friendly,curious]`
- WHEN its values are parsed
- THEN the value SHALL have category `trait` and members `{friendly, curious}`

#### Scenario: Category member keeps its own spelling

- GIVEN the tag `[PC:Jonah|trait:friendly]`
- WHEN its values are parsed
- THEN the member SHALL be `friendly` and MUST NOT contain the `trait:`
  prefix

### Requirement: Numeric fields

Per Appendix D §D.5.4, a number written as `Stat N` fixes the field, and
`Stat+N` and `Stat-N` adjust it. Per §D.5.7 the field is identified by its
label, not by its position among the values. A numeric field MAY carry a
maximum, written `Stat N/M`; the maximum is an extension of the resources
add-on, not of the core standard.

#### Scenario: Field set

- GIVEN the tag `[PC:Alex|HP 8]`
- WHEN its values are parsed
- THEN the value SHALL have field `HP` and amount `8`

#### Scenario: Field adjusted

- GIVEN the tag `[PC:Alex|Gold-5]`
- WHEN its values are parsed
- THEN the value SHALL have field `Gold` and amount `-5`

#### Scenario: Field with a maximum

- GIVEN the tag `[Inv:Varita|cargas 2/5]`
- WHEN its values are parsed
- THEN the value SHALL have field `cargas`, amount `2` and maximum `5`

#### Scenario: Field identity does not depend on position

- GIVEN the tags `[PC:Alex|HP 8|Stress 0]` and `[PC:Alex|Stress 0|HP 8]`
- WHEN their values are parsed
- THEN both SHALL report the same fields `HP` and `Stress` with the same
  amounts

### Requirement: Counts

Per Appendix D §D.5.4 a count is written `×N`, is fixed by a new `×N` and is
adjusted by `×+N` or `×-N`. The count is a value of the tag and never part of
the name.

#### Scenario: Count fixed

- GIVEN the tag `[N:Bandits|×6]`
- WHEN its values are parsed
- THEN the value SHALL have kind `count_set` and amount `6`

#### Scenario: Count adjusted

- GIVEN the tags `[Inv:Antorcha|×+3]` and `[Inv:Antorcha|×-1]`
- WHEN their values are parsed
- THEN they SHALL have kind `count_adjust` with amounts `3` and `-1`

#### Scenario: Count is never part of the name

- GIVEN the tag `[N:Bandits|×6]`
- WHEN the tag is parsed
- THEN the name SHALL be `Bandits` and the count SHALL be a value

### Requirement: Deprecated shapes and the meaning each keeps

The tag shapes deprecated by Appendix E §E.3 MUST keep their current meaning
and MUST NOT be rejected. A deprecated shape MUST be read as the value it
stands for, and the value MUST report that it was read from a deprecated
shape.

| Deprecated shape | Current shape | Meaning it keeps |
|---|---|---|
| `[N:Bandits×6]` | `[N:Bandits\|×6]` | a count of six bandits, named `Bandits` |
| `[Inv:Torch-1]` | `[Inv:Torch\|×-1]` | a count of torches, adjusted by one |
| `[Wealth:Gold+15]` | `[Wealth:Kael\|Gold+15]` | fifteen gold added, with no owner named |
| `[Wealth:Gold 45]` | `[Wealth:Kael\|Gold 45]` | a total of forty-five gold, with no owner named |
| `[Party:Gold 150]` | `[Party:Crew\|Gold 150]` | a total of a hundred and fifty gold, with no owner named |
| `[N:Guard\|alert]` | `[N:Guard\|status:unconscious]` | the guard's state, written as a plain value |
| `[Thread:Escape\|Closed]` | `[Thread:Escape\|Open>Closed]` | the thread's state, repeated rather than replaced |
| `[R:3\|cleared\|library]` | `[R:3\|status:cleared\|library]` | the room's state first, then a plain value |

#### Scenario: Count in the name

- GIVEN the tag `[N:Bandits×6]`
- WHEN it is parsed
- THEN the name SHALL be `Bandits` and the value SHALL be a count set of `6`

#### Scenario: Arithmetic in the name

- GIVEN the tag `[Inv:Torch-1]`
- WHEN it is parsed
- THEN the name SHALL be `Torch` and the value SHALL be a count adjustment of
  `-1`

#### Scenario: Wealth arithmetic in the name

- GIVEN the tag `[Wealth:Gold+15]`
- WHEN it is parsed
- THEN the name SHALL be `Gold`, with no owner, and the value SHALL be a
  numeric adjustment of field `Gold` by `15`

#### Scenario: Wealth total without an owner

- GIVEN the tag `[Wealth:Gold 45]`
- WHEN it is parsed
- THEN the name SHALL be `Gold`, with no owner, and the value SHALL be a
  numeric set of field `Gold` to `45`

#### Scenario: Party total without an owner

- GIVEN the tag `[Party:Gold 150]`
- WHEN it is parsed
- THEN the name SHALL be `Gold`, with no owner, and the value SHALL be a
  numeric set of field `Gold` to `150`

#### Scenario: Plain value where a category is now expected

- GIVEN the tag `[N:Guard|alert]`
- WHEN it is parsed
- THEN the value SHALL be a plain value `alert`, and the parser SHALL NOT
  reject the tag

#### Scenario: Repeated thread state

- GIVEN the tag `[Thread:Escape|Closed]`
- WHEN it is parsed
- THEN the value SHALL be the thread state `Closed`, not a plain value added
  to a set

#### Scenario: Positional room values

- GIVEN the tag `[R:3|cleared|library]`
- WHEN it is parsed
- THEN the first value SHALL be the status `cleared` and the second SHALL be
  the plain value `library`

### Requirement: Values are identified by what they are

Per Appendix D §D.5.7 a value is identified by what it is — a labelled
number, a count, a category or a simple value — and not by its position. A
value MUST be classified by its own syntax wherever it appears.

#### Scenario: Labelled number after a plain value

- GIVEN the tag `[PC:Alex|friendly|HP 8]`
- WHEN its values are parsed
- THEN the first value SHALL be a plain value and the second a numeric set
  of field `HP`, in that order

## Testing Expectations

| Area | Test | Priority |
|------|------|----------|
| Value kinds | Plain, removal, replacement, category, category add/remove, numeric set/adjust, count set/adjust | MUST |
| Unknown values | Read as plain values, never rejected | MUST |
| Categories | One member, several members, member spelling | MUST |
| Numeric fields | Set, adjust, maximum, position independence | MUST |
| Counts | Set, adjust, never in the name | MUST |
| Deprecated shapes | Every row of the Appendix E tag table | MUST |
| Shape reporting | `deprecated` flag set for a deprecated shape | MUST |

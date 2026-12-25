# Tag State Specification

## Purpose

Resolve the ordered tags that mention one element into its current state —
the plain values, the categories with their members, the numeric fields, the
count, and (for a thread) the single state — and serve that state from the
cache next to the existing occurrence metadata. Later tags accumulate over
earlier ones.

## Requirements

### Requirement: The shape of the resolved state

The resolver MUST return, for every element mentioned by the tags, a state
holding: the element's type and name; the plain values known about it; the
categories with their members; the numeric fields with their values; the
count, when it has one; the counter of a progress element; and the single
state of a thread. The state MUST also hold the occurrence metadata
`first_seen`, `last_seen`, `mention_count` and the lines that mention the
element.

Elements are keyed by type **and** name: `[N:Jonah]` and `[PC:Jonah]` are two
different elements.

#### Scenario: State of an element

- GIVEN the tags `[N:Jonah|friendly|wounded]` and `[PC:Jonah|HP 8]`
- WHEN the state is resolved
- THEN there SHALL be two states, one of type `N` and one of type `PC`, both
  named `Jonah`

#### Scenario: The state carries the occurrence metadata

- GIVEN the tag `[N:Elara|friendly]` on line 6, `[N:Elara|injured]` on line
  7 and `[N:Elara|captured]` on line 18
- WHEN the state is resolved
- THEN `first_seen` SHALL be `6`, `last_seen` SHALL be `18`,
  `mention_count` SHALL be `3` and the lines SHALL be `{6, 7, 18}`

#### Scenario: A thread carries a single state

- GIVEN the tag `[Thread:Escape|Open]`
- WHEN the state is resolved
- THEN the state SHALL have `state` equal to `Open`

### Requirement: Accumulation order

Per Appendix D §D.5.4, tags accumulate: a later tag of the same element sums
its values into what is already known. The resolver MUST apply the tags in
document order, and a later tag MUST be applied on top of the state built
from the earlier ones.

#### Scenario: A later tag adds a value

- GIVEN the tags `[N:Jonah|friendly|injured]` and `[N:Jonah|captured]`
- WHEN the state is resolved
- THEN the plain values SHALL be `friendly`, `injured` and `captured`

#### Scenario: A later tag removes a value

- GIVEN the tags `[N:Jonah|friendly|injured]` and `[N:Jonah|-injured]`
- WHEN the state is resolved
- THEN the plain values SHALL be `friendly` only

#### Scenario: A later tag replaces a value

- GIVEN the tags `[N:Jonah|friendly|injured]` and `[N:Jonah|friendly>hostile]`
- WHEN the state is resolved
- THEN the plain values SHALL be `hostile` and `injured`, and `friendly`
  SHALL NOT be among them

#### Scenario: A later tag replaces the value of a category

- GIVEN the tags `[N:Guardia|status:alert]` and
  `[N:Guardia|status:unconscious]`
- WHEN the state is resolved
- THEN the category `status` SHALL have the single member `unconscious`

#### Scenario: A later tag adjusts a numeric field

- GIVEN the tags `[PC:Alex|HP 8]` and `[PC:Alex|HP-2]`
- WHEN the state is resolved
- THEN the numeric field `HP` SHALL be `6`

#### Scenario: A later tag adjusts a count

- GIVEN the tags `[N:Bandits|×6]` and `[N:Bandits|×-1]`
- WHEN the state is resolved
- THEN the count SHALL be `5`

#### Scenario: Order matters

- GIVEN the tags `[N:Jonah|HP 8]` and `[N:Jonah|HP-2]`
- WHEN the state is resolved
- THEN the numeric field `HP` SHALL be `6`
- AND the reverse order `[N:Jonah|HP-2]` then `[N:Jonah|HP 8]` SHALL resolve the
  adjustment against a base of `0`, giving `-2` at that point, and the set
  that follows SHALL then fix the field to `8`

### Requirement: The effect of each value kind on the state

Each value kind MUST have the effect that Appendix D §D.5.4 gives it: a plain
value adds a value; a category value replaces what the category held; a
category addition adds a member to the category; a category removal takes a
member out of the category; a numeric set fixes the field; a numeric
adjustment changes the field by the amount; a count set fixes the count; a
count adjustment changes the count by the amount.

#### Scenario: Plain value added once

- GIVEN the tags `[N:Jonah|friendly]` and `[N:Jonah|friendly]`
- WHEN the state is resolved
- THEN the plain values SHALL contain `friendly` once

#### Scenario: Category value replaces the category

- GIVEN the tags `[N:Guardia|status:alert|armed]` and
  `[N:Guardia|status:unconscious]`
- WHEN the state is resolved
- THEN the category `status` SHALL have the single member `unconscious` and
  the plain value `armed` SHALL remain

#### Scenario: Category addition keeps the previous members

- GIVEN the tags `[N:Guardia|status:alert]` and
  `[N:Guardia|status:+armed]`
- WHEN the state is resolved
- THEN the category `status` SHALL have the members `alert` and `armed`

#### Scenario: Category removal takes one member out

- GIVEN the tags `[N:Guardia|status:alert,armed]` and
  `[N:Guardia|status:-armed]`
- WHEN the state is resolved
- THEN the category `status` SHALL have the single member `alert`

#### Scenario: Numeric set fixes the field

- GIVEN the tags `[PC:Alex|HP 8]` and `[PC:Alex|HP 10]`
- WHEN the state is resolved
- THEN the numeric field `HP` SHALL be `10`

#### Scenario: Numeric adjustment from an unknown field

- GIVEN the tag `[PC:Alex|Gold-5]`
- WHEN the state is resolved
- THEN the numeric field `Gold` SHALL be `-5`, counted from zero

#### Scenario: Count set fixes the count

- GIVEN the tags `[N:Bandits|×6]` and `[N:Bandits|×4]`
- WHEN the state is resolved
- THEN the count SHALL be `4`

#### Scenario: Count adjustment from an unknown count

- GIVEN the tag `[N:Bandits|×-1]`
- WHEN the state is resolved
- THEN the count SHALL be `-1`, counted from zero

### Requirement: Removal and replacement against existing values

A removal MUST take out the value it names, and MUST leave the rest of the
state untouched. A removal of a value that is not known MUST leave the state
unchanged. A replacement MUST replace the value it names; a replacement whose
old value is not known MUST add the new value.

#### Scenario: Removing an unknown value changes nothing

- GIVEN the tags `[N:Jonah|friendly]` and `[N:Jonah|-captured]`
- WHEN the state is resolved
- THEN the plain values SHALL be `friendly` only

#### Scenario: Replacing an unknown value adds the new one

- GIVEN the tags `[N:Jonah|friendly]` and `[N:Jonah|hostile>wary]`
- WHEN the state is resolved
- THEN the plain values SHALL be `friendly` and `wary`

#### Scenario: Replacing a category member

- GIVEN the tags `[N:Guardia|status:alert]` and
  `[N:Guardia|status:alert>unconscious]`
- WHEN the state is resolved
- THEN the category `status` SHALL have the single member `unconscious`

### Requirement: The deprecated single-value slot

Appendix E §E.3 shows the deprecated sequence `[N:Guard|alert]` followed by
`[N:Guard|unconscious]` with the current meaning *the guard is unconscious*,
while Appendix D §D.5.4 and the core accumulation table make a plain value
*add* to the values already known. The resolver MUST satisfy both: a plain
value accumulates into the value set, EXCEPT when the element's known plain
values come only from the deprecated single-value shape — a tag that carried
exactly one plain value and no category, and that the value model reports as
the deprecated shape.

The scope is the deprecated shape, not the element type. Appendix E §E.3
shows that shape on an NPC, and the core writes the current form of an NPC
with traits as ONE tag carrying several values (`[N:Jonah|friendly|wounded]`),
so a single plain value of an NPC is the deprecated shape. A tag of another
type carrying a single plain value is a trait and accumulates like any other.

An explicit addition (`+value`, kind `plain_add`) MUST always accumulate, in
the slot case as much as in the accumulation case: it states the intent to
add, so it never replaces. A removal (`-value`) and a replacement
(`old>new`, `old→new` or `old->new`) always act on the values already known,
whatever the slot state is.

#### Scenario: The deprecated sequence replaces the value

- GIVEN the tags `[N:Guard|alert]` and `[N:Guard|unconscious]`
- WHEN the state is resolved
- THEN the plain values SHALL be `unconscious` only

#### Scenario: The accumulation case still adds

- GIVEN the tags `[N:Jonah|friendly|injured]` and `[N:Jonah|captured]`
- WHEN the state is resolved
- THEN the plain values SHALL be `friendly`, `injured` and `captured`

#### Scenario: A single plain value of another type accumulates

- GIVEN the tags `[L:Faro|ruinado]` and `[L:Faro|tormenta]`
- WHEN the state is resolved
- THEN the plain values SHALL be `ruinado` and `tormenta`

#### Scenario: An explicit addition adds even in the slot case

- GIVEN the tags `[N:Guard|alert]` and `[N:Guard|+unconscious]`
- WHEN the state is resolved
- THEN the plain values SHALL be `alert` and `unconscious`

#### Scenario: An explicit category ends the slot

- GIVEN the tags `[N:Jonah|friendly]` and `[N:Jonah|status:alert]` and
  `[N:Jonah|captured]`
- WHEN the state is resolved
- THEN the plain values SHALL be `friendly` and `captured`

### Requirement: The counter of a progress element

A progress element (`Clock`, `Track`, `Timer`) carries a counter. An absolute
counter fixes the current value and, for `Clock` and `Track`, the maximum. A
relative counter adjusts the current value by its amount. Per Appendix D
§D.5.6 a `Clock` and a `Track` carry `X/Y` and a `Timer` carries `X`.

#### Scenario: Absolute counter

- GIVEN the tag `[Clock:Alerta 3/6]`
- WHEN the state is resolved
- THEN the counter SHALL be `{current = 3, max = 6}`

#### Scenario: Timer counter

- GIVEN the tag `[Timer:Aire 4]`
- WHEN the state is resolved
- THEN the counter SHALL be `{current = 4, max = nil}`

#### Scenario: Relative counter adjusts the current value

- GIVEN the tags `[Clock:Sospecha 3/6]` and `[Clock:Sospecha+1]`
- WHEN the state is resolved
- THEN the counter SHALL be `{current = 4, max = 6}`

#### Scenario: Relative counter from zero

- GIVEN the tag `[Track:Escape+2]`
- WHEN the state is resolved
- THEN the counter SHALL be `{current = 2, max = nil}`

### Requirement: The cache serves the resolved state

The cache MUST serve the resolved state of every element, both as a list and
as a field on each entity entry. The existing occurrence metadata
(`first_seen`, `last_seen`, `mention_count`) MUST be kept as it is today.
The progress array MUST be built from the resolved counters, so an element
whose counter was only recorded relatively is visible.

#### Scenario: The cache serves the states

- GIVEN a buffer with `[N:Jonah|friendly|injured]` on line 1 and
  `[N:Jonah|captured]` on line 5
- WHEN the cache is read
- THEN `states` SHALL contain one state for `Jonah` with the values `friendly`,
  `injured` and `captured`, `first_seen` `1`, `last_seen` `5` and
  `mention_count` `2`

#### Scenario: The cache serves the states of a deprecated sequence

- GIVEN a buffer with `[N:Guard|alert]` on line 1 and `[N:Guard|unconscious]`
  on line 5
- WHEN the cache is read
- THEN `states` SHALL contain one state for `Guard` with the value
  `unconscious`, `first_seen` `1`, `last_seen` `5` and `mention_count` `2`

#### Scenario: The entity entry carries the state

- GIVEN a buffer with `[N:Jonah|friendly]`
- WHEN the cache is read
- THEN the `npcs` entry for `Jonah` SHALL carry a `state` field with the same
  contents as the state in `states`

#### Scenario: The progress array follows the resolved counter

- GIVEN a buffer with `[Clock:Sospecha 3/6]` and `[Clock:Sospecha+1]`
- WHEN the cache is read
- THEN the progress entry for `Sospecha` SHALL have current `4` and max `6`,
  and the type SHALL be `Clock`

### Requirement: Resolution never fails

A tag that carries a deprecated shape or an unknown value MUST still resolve.
The resolver MUST NOT reject a tag and MUST NOT discard the element it
mentions.

#### Scenario: A deprecated shape resolves

- GIVEN the tag `[N:Bandits×6]`
- WHEN the state is resolved
- THEN there SHALL be a state for `Bandits` with count `6`

#### Scenario: An unknown value resolves

- GIVEN the tag `[N:Jonah|!odd]`
- WHEN the state is resolved
- THEN there SHALL be a state for `Jonah` whose plain values contain `!odd`

## Testing Expectations

| Area | Test | Priority |
|------|------|----------|
| State shape | Values, categories, numerics, count, thread state | MUST |
| Occurrence metadata | `first_seen`, `last_seen`, `mention_count`, lines | MUST |
| Accumulation order | Add, remove, replace, category replace, numeric adjust, count adjust | MUST |
| Value kinds | Every kind's effect on the state | MUST |
| Removal and replacement | Unknown removal, unknown replacement, category member | MUST |
| Deprecated slot | The guard sequence, the accumulation case, the category case | MUST |
| Counters | Absolute, timer, relative, relative from zero | MUST |
| Cache | `states` list, entity `state` field, progress from the state | MUST |
| Robustness | Deprecated shape and unknown value resolve | MUST |

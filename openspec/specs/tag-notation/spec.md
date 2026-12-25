# Tag Notation Specification

## Purpose

Define the tag format itself: the types a tag may have and what each of them
may carry, the difference between `Clock` and `E`, the progress forms
including the relative ones, the single state of a thread, the rule that a
count never belongs to the name, and the completion of tag values.

## Requirements

### Requirement: The tag format and its types

Per Appendix D §D.5.1 a tag has the form `[Type:Name|value|value…]` and the
name MUST be present in every type. Per §D.5.6 the core types are `PC`, `N`,
`L`, `Thread`, `E`, `Clock`, `Track` and `Timer`; add-ons MAY define more
types. A tag of a type the plugin does not know MUST NOT be rejected — it is
read as a tag whose type is that name.

#### Scenario: A tag of every core type

- GIVEN the tags `[PC:Alex|HP 8]`, `[N:Jonah|friendly]`, `[L:Faro|ruinado]`,
  `[Thread:Escapar|Open]`, `[E:Colapso del puente]`, `[Clock:Alerta 3/6]`,
  `[Track:Pistas 2/6]` and `[Timer:Aire 4]`
- WHEN they are parsed
- THEN each SHALL keep its own type, and the name SHALL be the text between
  the colon and the first pipe

#### Scenario: The name is mandatory

- GIVEN the text `[N:]`
- WHEN it is parsed
- THEN it MUST NOT yield a tag with an empty name

#### Scenario: An unknown type is still a tag

- GIVEN the tag `[Quest:Mission|active]`
- WHEN it is parsed
- THEN it SHALL be a tag of type `Quest` with the name `Mission` and the
  value `active`, and the parse MUST NOT fail

#### Scenario: A reference tag

- GIVEN the tag `[#N:Jonah]`
- WHEN it is parsed
- THEN it SHALL be marked as a reference and MUST NOT change any state

### Requirement: `Clock` and `E` are distinct

Per Appendix D §D.5.6, `E` is a notable event that carries no counter, while
`Clock` is a threat that carries `X/Y`. The plugin MUST keep them apart. A
tag written `[E:Name X/Y]` is the deprecated clock shape of Appendix E §E.3
and MUST be read as a clock.

#### Scenario: An event carries no counter

- GIVEN the tag `[E:Colapso del puente]`
- WHEN it is parsed
- THEN its type SHALL be `E` and it SHALL carry no counter

#### Scenario: A clock carries a counter

- GIVEN the tag `[Clock:Alerta 3/6]`
- WHEN it is parsed
- THEN its type SHALL be `Clock` and its counter SHALL be `{current = 3,
  max = 6}`

#### Scenario: The deprecated event-with-counter is a clock

- GIVEN the tag `[E:Alerta 3/6]`
- WHEN it is parsed
- THEN it MUST be read as the deprecated clock shape, its counter SHALL be
  `{current = 3, max = 6}` and the type it resolves as SHALL be `Clock`

#### Scenario: The two types are not merged in the cache

- GIVEN the tags `[E:Colapso del puente]` and `[Clock:Alerta 3/6]`
- WHEN the cache is read
- THEN the progress entry for `Colapso del puente` SHALL NOT appear as a
  progress entry, and the entry for `Alerta` SHALL have type `Clock`

### Requirement: The progress forms

Per Appendix D §D.5.6, `Clock` and `Track` carry `X/Y` after the name,
`Timer` carries `X`, and a progress counter is fixed by repeating it and
adjusted with `+N` or `-N` after the name. The plugin MUST read all of these
forms: the absolute form `[Clock:Ritual 5/12]`, `[Track:Escape 3/8]`,
`[Timer:Amanecer 3]`, and the relative forms `[Clock:Sospecha+1]`,
`[Track:Escape+2]`, `[Timer:Amanecer-1]`.

#### Scenario: Absolute progress

- GIVEN the tags `[Clock:Ritual 5/12]`, `[Track:Escape 3/8]` and
  `[Timer:Amanecer 3]`
- WHEN they are parsed
- THEN the counters SHALL be `{current = 5, max = 12}`, `{current = 3,
  max = 8}` and `{current = 3, max = nil}` respectively, and the names SHALL
  be `Ritual`, `Escape` and `Amanecer`

#### Scenario: Relative progress

- GIVEN the tags `[Clock:Sospecha+1]`, `[Track:Escape+2]` and
  `[Timer:Amanecer-1]`
- WHEN they are parsed
- THEN the counters SHALL be relative, with deltas `1`, `2` and `-1`, and
  the names SHALL be `Sospecha`, `Escape` and `Amanecer`

#### Scenario: The relative form is resolved against the previous value

- GIVEN the tags `[Clock:Sospecha 3/6]` and `[Clock:Sospecha+1]`
- WHEN the state is resolved
- THEN the counter SHALL be `{current = 4, max = 6}`

#### Scenario: The progress command resolves through the state

- GIVEN a buffer with `[Clock:Sospecha 3/6]` and a progress command that
  increments `Sospecha`
- WHEN the command runs
- THEN it MUST take the current value `3` from the resolved state, and the
  counter it writes SHALL be `4` of `6`

#### Scenario: The progress command increments through a relative record

- GIVEN a buffer with `[Clock:Sospecha 2/6]` and `[Clock:Sospecha+1]`
- WHEN the progress command increments `Sospecha`
- THEN the current value it takes MUST be `3`, and the counter it writes
  SHALL be `4` of `6`

### Requirement: A thread has exactly one state

Per Appendix D §D.5.6 a thread has a single state, which is changed with
`old>new`. Writing the state again replaces it; the deprecated
`[Thread:Escape|Closed]` of Appendix E §E.3 sets the state to `Closed`
rather than adding a value.

#### Scenario: The thread state is set

- GIVEN the tag `[Thread:Escapar de la ciudad|Open]`
- WHEN the state is resolved
- THEN the thread's state SHALL be `Open`

#### Scenario: The thread state is changed

- GIVEN the tags `[Thread:Escapar|Open]` and `[Thread:Escapar|Open>Closed]`
- WHEN the state is resolved
- THEN the thread's state SHALL be `Closed` and it MUST NOT be a set of
  values

#### Scenario: The deprecated repeated state

- GIVEN the tags `[Thread:Escape|Open]` and `[Thread:Escape|Closed]`
- WHEN the state is resolved
- THEN the thread's state SHALL be `Closed`

### Requirement: A count never belongs to the name

Per Appendix D §D.5.4 the counts MUST NOT be part of the name. The plugin
MUST read a count written in the name as the deprecated shape it is, and
MUST write the count as a value.

#### Scenario: The deprecated count in the name

- GIVEN the tag `[N:Bandits×6]`
- WHEN it is parsed
- THEN the name SHALL be `Bandits` and the count SHALL be a value of `6`

#### Scenario: A count written as a value

- GIVEN the tag `[N:Bandits|×6]`
- WHEN it is parsed
- THEN the name SHALL be `Bandits` and the count SHALL be a value of `6`

### Requirement: Completion of tag values

The completion MUST complete tag values, not only tag names. In the value
position of a tag that names an element already known to the buffer, it MUST
offer the values already known for that element — its plain values, its
categories and their members, and its numeric fields — and it MUST NOT offer
them in the name position.

#### Scenario: Values of the element being written

- GIVEN a buffer with `[N:Jonah|friendly|injured]` and a tag being written as
  `[N:Jonah|`
- WHEN the completion runs in the value position
- THEN it MUST offer `friendly` and `injured`

#### Scenario: Categories of the element being written

- GIVEN a buffer with `[N:Guardia|status:alert]` and a tag being written as
  `[N:Guardia|`
- WHEN the completion runs in the value position
- THEN it MUST offer the category `status` with its member `alert`

#### Scenario: The name position still completes names

- GIVEN a buffer with `[N:Jonah|friendly]` and a tag being written as `[N:`
- WHEN the completion runs in the name position
- THEN it MUST offer `Jonah` and MUST NOT offer `friendly`

## Testing Expectations

| Area | Test | Priority |
|------|------|----------|
| Tag format | Every core type, missing name, unknown type | MUST |
| References | `[#N:Jonah]` changes nothing | MUST |
| Clock vs `E` | Event without counter, clock with counter, deprecated `[E:N X/Y]` | MUST |
| Progress forms | Absolute, relative, resolved against the previous value | MUST |
| Progress command | Increment through the state, through a relative record | MUST |
| Thread state | Set, changed with `old>new`, deprecated repeated state | MUST |
| Count | In the name (deprecated), as a value | MUST |
| Completion | Values, categories, name position unaffected | MUST |

# Lonelog v1.7 deprecated forms (Appendix E)

One entry per row of the two deprecation tables of Appendix E of
`lonelog-especificacion.md`.

These forms appear in old logs: they stay valid and keep their current
meaning, but current examples use the form on the right hand column.

Rows that list more than one deprecated form get one entry per form; the
`source:` line always names the row.

Entry format:

    ### <entry-id>
    source: <spec section>
    expect: now | later
    category: dice | dice-line | tag | scene | table | prose
    input: <literal line or expression>
    <key>: <expected value>

An entry may repeat its `input:` line to describe a sequence of lines applied in
order; the adapter receives the lines as a list.

## Appendix E — deprecated line forms

### legacy-line-less-or-equal
source: Appendix E, line forms table, row 1 (d: 2≤4 -> Fallo)
expect: now
category: dice-line
input: d: 2≤4 -> Fallo
total: 2
comparison.op: <
comparison.value: 4
result: Fallo

### legacy-line-verdict-without-arrow
source: Appendix E, line forms table, row 2 (d: 5≥4 S, sin flecha)
expect: now
category: dice-line
input: d: 5≥4 S
total: 5
comparison.op: >=
comparison.value: 4
result: S

### legacy-line-bracketed-context
source: Appendix E, line forms table, row 3 (d: Etiqueta 2d6 [tags] = 8)
expect: now
category: dice-line
input: d: Etiqueta 2d6 [tags] = 8
label: Etiqueta
context.help: tags
notation: 2d6
total: 8

### legacy-line-event-with-counter
source: Appendix E, line forms table, row 4 ([E:Nombre X/Y])
expect: later
category: tag
input: [E:Nombre X/Y]
type: CLOCK
name: Nombre
count: X/Y

### legacy-line-gen-prefix
source: Appendix E, line forms table, row 5 (gen: Nombre -> resultado)
expect: now
category: table
input: gen: Nombre -> resultado
name: Nombre
result: resultado

### legacy-line-arrow-table-reference
source: Appendix E, line forms table, row 6 (=> [tbl])
expect: later
category: dice-line
input: => [tbl]
kind: consequence
reference: tbl

### legacy-line-fused-storylines-placeholder
source: Appendix E, line forms table, row 7 (T1+T2-S#, storylines fusionadas)
expect: later
category: scene
input: T1+T2-S#
scene_id: T1+T2-S3

### legacy-line-fused-storylines
source: Appendix E, line forms table, row 7 (T1+T2-S#, storylines fusionadas)
expect: now
category: scene
input: T1+T2-S3
type: thread
scene_id: T1+T2-S3

### legacy-line-meta-reminder
source: Appendix E, line forms table, row 8 ((reminder: …))
expect: now
category: prose
input: (reminder: …)
meta_notes.0.content: reminder: …
meta_notes.0.label: reminder
meta_notes.0.normalized_label: todo
meta_notes.0.text: …

### legacy-line-meta-todo
source: Appendix E, line forms table, row 8 ((todo: …))
expect: now
category: prose
input: (todo: …)
meta_notes.0.content: todo: …
meta_notes.0.label: todo
meta_notes.0.normalized_label: todo
meta_notes.0.text: …

### legacy-line-meta-house
source: Appendix E, line forms table, row 8 ((house: …))
expect: now
category: prose
input: (house: …)
meta_notes.0.content: house: …
meta_notes.0.label: house
meta_notes.0.normalized_label: house
meta_notes.0.text: …

### legacy-line-meta-house-rule
source: Appendix E, line forms table, row 8 (house rule: …)
expect: now
category: prose
input: (house rule: …)
meta_notes.0.content: house rule: …
meta_notes.0.label: house rule
meta_notes.0.normalized_label: house
meta_notes.0.text: …

## Appendix E — deprecated tag forms

### legacy-tag-count-in-name
source: Appendix E, tag forms table, row 1 ([N:Bandits×6], conteo en el nombre)
expect: now
category: tag
input: [N:Bandits×6]
type: N
name: Bandits
count: ×6

### legacy-tag-plain-value
source: Appendix E, tag forms table, row 2 ([N:Guard|alert] luego [N:Guard|unconscious])
expect: now
category: tag
input: [N:Guard|alert]
type: N
name: Guard
tags.0: alert

### legacy-tag-plain-value-repeated
source: Appendix E, tag forms table, row 2 ([N:Guard|alert] luego [N:Guard|unconscious])
expect: now
category: tag
input: [N:Guard|unconscious]
type: N
name: Guard
tags.0: unconscious

### legacy-tag-thread-repeated-state
source: Appendix E, tag forms table, row 3 ([Thread:Escape|Closed], estado repetido)
expect: now
category: tag
input: [Thread:Escape|Closed]
type: THREAD
name: Escape
tags.0: Closed

### legacy-tag-inventory-arithmetic
source: Appendix E, tag forms table, row 4 ([Inv:Torch-1], aritmética en el nombre)
expect: now
category: tag
input: [Inv:Torch-1]
type: INV
name: Torch
count: -1

### legacy-tag-wealth-arithmetic
source: Appendix E, tag forms table, row 4 ([Wealth:Gold+15], aritmética en el nombre)
expect: now
category: tag
input: [Wealth:Gold+15]
type: WEALTH
name: Gold
value: +15

### legacy-tag-wealth-no-owner
source: Appendix E, tag forms table, row 5 ([Wealth:Gold 45], sin nombre)
expect: now
category: tag
input: [Wealth:Gold 45]
type: WEALTH
name: Gold
value: 45

### legacy-tag-party-no-owner
source: Appendix E, tag forms table, row 5 ([Party:Gold 150], sin nombre)
expect: now
category: tag
input: [Party:Gold 150]
type: PARTY
name: Gold
value: 150

### legacy-tag-positional-room
source: Appendix E, tag forms table, row 6 ([R:3|cleared|library], posicional)
expect: now
category: tag
input: [R:3|cleared|library]
type: R
name: 3
categories.status: cleared
tags.0: library

### legacy-tag-arrow-in-prose
source: Appendix E, tag forms table, row 7 (-> como flecha en prosa)
expect: now
category: prose
input: Salida -> Corredor
count.meta_notes: 0
count.dialogues: 0
count.narrative_blocks: 0

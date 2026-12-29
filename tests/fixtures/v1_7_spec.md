# Lonelog v1.7 conformance fixtures

Literal transcription of the examples published in the Lonelog specification:

- `lonelog.md` — core, v1.7.0 (Roberto Bisceglie, CC BY-SA 4.0)
- `lonelog-especificacion.md` — Appendix D (normative) and Appendix E (deprecated)
- `lonelog-dados.md` — Dice Notation add-on, v1.1.0

Every `input:` line below is copied verbatim from those documents, including the
Spanish text. The metadata around it (ids, sources, expected keys) is English.
An entry may repeat its `input:` line to describe a sequence of lines applied in
order; the adapter receives the lines as a list.

Entry format:

    ### <entry-id>
    source: <spec section>
    expect: now | later
    category: dice | dice-line | tag | scene | table | prose
    input: <literal line or expression>
    <key>: <expected value>

- `expect: now` — the current production code already satisfies the entry.
- `expect: later` — a later phase of the v1.7 alignment implements it.
- A list value is written comma separated: `rolls: 4, 3`.
- `nil` means the component must be absent.
- A leading `~` means the component must contain the rest of the value.
- The `count.` prefix asks for the length of a list component.

## Core — dice lines

### core-dice-sigilo-vs-nd
source: core §Líneas de tirada (canonical order)
expect: now
category: dice-line
input: d: Sigilo d6=5 vs ND 4 -> Éxito
label: Sigilo
notation: d6
total: 5
target.label: ND
target.value: 4
target.op: vs
result: Éxito

### core-dice-forzar-cerradura
source: core §Líneas de tirada (canonical order)
expect: now
category: dice-line
input: d: Forzar cerradura d20+3=17 vs CD 15 -> Éxito
label: Forzar cerradura
notation: d20+3
total: 17
target.label: CD
target.value: 15
target.op: vs
result: Éxito

### core-dice-atacar
source: core §Líneas de tirada (canonical order)
expect: now
category: dice-line
input: d: Atacar 2d6+2=9 -> Impacto
label: Atacar
notation: 2d6+2
total: 9
result: Impacto

### core-dice-hackear
source: core §Líneas de tirada (canonical order)
expect: now
category: dice-line
input: d: Hackear terminal (gastar 1 Equipo) -> Éxito
label: Hackear terminal
result: Éxito

### core-dice-compare-ge
source: core §Líneas de tirada (comparisons)
expect: now
category: dice-line
input: d: 5≥4 -> S
total: 5
comparison.op: >=
comparison.value: 4
result: S

### core-dice-compare-lt
source: core §Líneas de tirada (comparisons)
expect: now
category: dice-line
input: d: 2<4 -> F
total: 2
comparison.op: <
comparison.value: 4
result: F

### core-dice-bare
source: spec delta roll-line-notation (bare canonical line)
expect: now
category: dice-line
input: d: 2d6+2=9
notation: 2d6+2
total: 9

### core-dice-individual-results
source: spec delta roll-line-notation (individual die results)
expect: now
category: dice-line
input: d: Golpear 2d6+2[4, 3]=9 -> Impacto
label: Golpear
notation: 2d6+2
rolls: 4, 3
total: 9
result: Impacto

### core-dice-context-and-results
source: spec delta roll-line-notation (context before the expression)
expect: now
category: dice-line
input: d: Golpear +[flanqueo] -[herido] 2d6+2[4, 3]=9 -> Impacto
label: Golpear
context.help: flanqueo
context.hinder: herido
notation: 2d6+2
rolls: 4, 3
total: 9
result: Impacto

### core-dice-vs-level-list
source: spec delta roll-line-notation (vs is neutral)
expect: now
category: dice-line
input: d: Peligro d6+2=6 vs 4,8 -> Impacto Débil
label: Peligro
notation: d6+2
total: 6
target.op: vs
target.values: 4, 8
result: Impacto Débil

### core-dice-multi-expression
source: spec delta roll-line-notation (multi expression lines)
expect: now
category: dice-line
input: d: 2d6, 1d8
notations: 2d6, 1d8

### core-dice-adapt-pbtwa
source: core §Adaptación a otros sistemas (PbtA)
expect: now
category: dice-line
input: d: 2d6=9 -> Impacto Fuerte
notation: 2d6
total: 9
result: Impacto Fuerte

### core-dice-adapt-fitd
source: core §Adaptación a otros sistemas (FitD)
expect: now
category: dice-line
input: d: Acechar 3d6=6,5,2 -> Éxito (6)
label: Acechar
notation: 3d6
rolls: 6, 5, 2

### core-dice-adapt-ironsworn
source: core §Adaptación a otros sistemas (Ironsworn)
expect: now
category: dice-line
input: d: Peligro d6+2=6 vs 4,8 -> Impacto Débil
label: Peligro
notation: d6+2
total: 6
target.op: vs
target.values: 4, 8
result: Impacto Débil

### core-dice-adapt-fate
source: core §Adaptación a otros sistemas (Fate)
expect: now
category: dice-line
input: d: Superar 4dF=+1 (++0-) +3=4 vs 2 -> Éxito
label: Superar
notation: 4dF
total: 4
target.op: vs
target.value: 2
result: Éxito

### core-dice-adapt-osr
source: core §Adaptación a otros sistemas (OSR/D&D)
expect: now
category: dice-line
input: d: Ataque d20+2=17 vs CA 16 -> Impacto
label: Ataque
notation: d20+2
total: 17
target.label: CA
target.value: 16
target.op: vs
result: Impacto

### core-dice-adapt-mythic
source: core §Adaptación a otros sistemas (Mythic (fate))
expect: now
category: dice-line
input: ? ¿Me nota el guardia? (Poco probable) d: d100=83 vs 25 (CF 5) -> No
notation: d100
total: 83
target.op: vs
target.value: 25
result: No

### core-dice-adapt-mune
source: core §Adaptación a otros sistemas (MUNE)
expect: now
category: dice-line
input: d: 2d6=2,4 keep highest -> Sí
notation: 2d6
result: Sí

## Core — roll context

### core-context-help
source: core §Contexto de tirada
expect: now
category: dice-line
input: d: Investigar +[Bondadoso, Ingenuo] 2d6=8 -> Mixto
label: Investigar
context.help: Bondadoso, Ingenuo
notation: 2d6
total: 8
result: Mixto

### core-context-hinder
source: core §Contexto de tirada
expect: now
category: dice-line
input: d: Sigilo +[cobertura] -[herido] d6=3 vs ND 4 -> Fallo
label: Sigilo
context.help: cobertura
context.hinder: herido
notation: d6
total: 3
target.label: ND
target.value: 4
target.op: vs
result: Fallo

## Core — oracle responses

### core-oracle-completa
source: core §Respuestas del oráculo (forma completa)
expect: now
category: dice-line
input: d: d100=60 vs 35 -> No
notation: d100
total: 60
target.op: vs
target.value: 35
result: No

### core-oracle-compacta
source: core §Respuestas del oráculo (forma compacta)
expect: now
category: dice-line
input: -> No, pero... (d6=4)
notation: d6
total: 4
result: No, pero...

### core-oracle-bare
source: core §Respuestas del oráculo (forma bare)
expect: now
category: dice-line
input: -> No, pero...
result: No, pero...

### core-oracle-verosimilitud
source: core §Respuestas del oráculo (verosimilitud en la pregunta)
expect: now
category: prose
input: ? ¿El nudo aguanta? (Probable)
questions.0.text: ¿El nudo aguanta?
questions.0.plausibility: Probable

### core-oracle-response-codes
source: core §Respuestas del oráculo (códigos de respuesta)
expect: now
category: dice-line
input: Y N Ya Na Yb Nb Yx Nx
codes: Y, N, Ya, Na, Yb, Nb, Yx, Nx

## Core — tags

### tag-npc-values
source: core §Tags (PNJ)
expect: now
category: tag
input: [N:Jonah|friendly|wounded]
type: N
name: Jonah
tags.0: friendly
tags.1: wounded

### tag-location-values
source: core §Tags (localización)
expect: now
category: tag
input: [L:Faro|ruinado|tormenta]
type: L
name: Faro
tags.0: ruinado
tags.1: tormenta

### tag-event-no-counter
source: core §Tags (evento notable)
expect: now
category: tag
input: [E:Colapso del puente]
type: E
name: Colapso del puente
count.tags: 0

### tag-pc-values
source: core §Tags (personaje jugador)
expect: now
category: tag
input: [PC:Alex|HP 8|Stress 0]
type: PC
name: Alex
tags.0: HP 8
tags.1: Stress 0

### tag-thread-state
source: core §Tags (hilo narrativo)
expect: now
category: tag
input: [Thread:Escapar de la ciudad|Open]
type: THREAD
name: Escapar de la ciudad
tags.0: Open

### tag-clock-progress
source: core §Tags (amenaza que se llena)
expect: now
category: tag
input: [Clock:Alerta 3/6]
type: CLOCK
name: Alerta
tags.0: 3/6

### tag-track-progress
source: core §Tags (progreso hacia un objetivo)
expect: now
category: tag
input: [Track:Pistas 2/6]
type: TRACK
name: Pistas
tags.0: 2/6

### tag-timer-countdown
source: core §Tags (cuenta atrás)
expect: now
category: tag
input: [Timer:Aire 4]
type: TIMER
name: Aire
tags.0: 4

### tag-reference
source: core §Tags (referencia a algo ya definido)
expect: now
category: tag
input: [#N:Jonah]
type: N
name: Jonah
is_reference: true

### tag-accumulate-add
source: core §Acumulación (añade un valor)
expect: now
category: tag
input: [N:Jonah|captured]
type: N
name: Jonah
tags.0: captured

### tag-accumulate-remove
source: core §Acumulación (elimina un valor)
expect: now
category: tag
input: [N:Jonah|-injured]
type: N
name: Jonah
removals.0: injured

### tag-accumulate-replace
source: core §Acumulación (reemplaza un valor)
expect: now
category: tag
input: [N:Jonah|friendly>hostile]
type: N
name: Jonah
changes.0: friendly>hostile

### tag-category-replace
source: core §Acumulación (la categoría status tenía alert)
expect: now
category: tag
input: [N:Guardia|status:alert]
type: N
name: Guardia
categories.status: alert

### tag-category-replace-value
source: core §Acumulación (la categoría status valía unconscious)
expect: now
category: tag
input: [N:Guardia|status:unconscious]
type: N
name: Guardia
categories.status: unconscious

### tag-numeric-adjust
source: core §Acumulación (HP 8 → 6, Gold −5)
expect: now
category: tag
input: [PC:Alex|HP 8]
input: [PC:Alex|HP-2|Gold-5]
type: PC
name: Alex
stats.HP: 6
stats.Gold: -5

### tag-count-value
source: core §Acumulación (el conteo cambia, el nombre no)
expect: now
category: tag
input: [N:Bandits|×6]
type: N
name: Bandits
tags.0: ×6

### tag-count-value-adjusted
source: core §Acumulación (el conteo cambia, el nombre no)
expect: now
category: tag
input: [N:Bandits|×4]
type: N
name: Bandits
tags.0: ×4

### tag-categories-compact
source: core §Categorías y tags multi-línea
expect: now
category: tag
input: [PC:Jonah|trait:friendly,curious|status:wounded|stat:HP 8]
type: PC
name: Jonah
tags.0: trait:friendly,curious
tags.1: status:wounded
tags.2: stat:HP 8

### tag-categories-spaced
source: core §Categorías y tags multi-línea
expect: now
category: tag
input: [PC:Jonah | trait: friendly, curious | status: wounded | stat: HP 8 ]
type: PC
name: Jonah
tags.0: trait: friendly, curious
tags.1: status: wounded
tags.2: stat: HP 8

## Core — progress

### progress-clock-set
source: core §Progreso
expect: now
category: tag
input: [Clock:Ritual 5/12]
type: CLOCK
name: Ritual
tags.0: 5/12

### progress-track-set
source: core §Progreso
expect: now
category: tag
input: [Track:Escape 3/8]
type: TRACK
name: Escape
tags.0: 3/8

### progress-timer-set
source: core §Progreso
expect: now
category: tag
input: [Timer:Amanecer 3]
type: TIMER
name: Amanecer
tags.0: 3

### progress-clock-adjust
source: core §Progreso
expect: now
category: tag
input: [Clock:Sospecha+1]
type: CLOCK
name: Sospecha
adjustment: 1

### progress-track-adjust
source: core §Progreso
expect: now
category: tag
input: [Track:Escape+2]
type: TRACK
name: Escape
adjustment: 2

### progress-timer-adjust
source: core §Progreso
expect: now
category: tag
input: [Timer:Amanecer-1]
type: TIMER
name: Amanecer
adjustment: -1

## Core — scenes

### scene-main
source: core §Estructura de escenas (S#)
expect: now
category: scene
input: S1
type: main
scene_id: S1

### scene-flashback-a
source: core §Estructura de escenas (S#a)
expect: now
category: scene
input: S3a
type: flashback
scene_id: S3a

### scene-flashback-b
source: core §Estructura de escenas (S#b)
expect: now
category: scene
input: S3b
type: flashback
scene_id: S3b

### scene-beat-one
source: core §Estructura de escenas (S7.1)
expect: now
category: scene
input: S7.1
type: sub
scene_id: S7.1

### scene-beat-two
source: core §Estructura de escenas (S7.2)
expect: now
category: scene
input: S7.2
type: sub
scene_id: S7.2

### scene-storyline
source: core §Estructura de escenas (T1-S1)
expect: now
category: scene
input: T1-S1
type: thread
scene_id: T1-S1

### scene-storyline-pov
source: core §Estructura de escenas (POV al final)
expect: now
category: scene
input: T2-S1 *Archivos de la ciudad* @(Jordan)
type: thread
scene_id: T2-S1
context: Archivos de la ciudad
pov: Jordan

### scene-context
source: core §Buenas Prácticas (contexto de escena)
expect: now
category: scene
input: S7 *Callejón oscuro, medianoche*
type: main
scene_id: S7
context: Callejón oscuro, medianoche

### scene-fusion-note
source: core §Estructura de escenas (nota de fusión)
expect: now
category: prose
input: (note: las storylines T1 y T2 se fusionan)
meta_notes.0.content: note: las storylines T1 y T2 se fusionan

## Core — tables and generators

### table-result-line
source: core §Tablas y generadores (línea de resultado)
expect: now
category: table
input: tbl: Botín d100=42 -> Espada rota
name: Botín
dice: d100
value: 42
result: Espada rota

### table-filtered-set
source: core §Tablas y generadores (conjunto filtrado)
expect: now
category: table
input: tbl: Ánimo [Tenso, Melancólico, Esperanzado, Escalofriante]
name: Ánimo
options.0: Tenso
options.1: Melancólico
options.2: Esperanzado
options.3: Escalofriante

### table-result-arrow
source: core §Tablas y generadores (línea con flecha)
expect: now
category: table
input: tbl: Ánimo -> Escalofriante
name: Ánimo
result: Escalofriante

### table-inline-definition
source: core §Tablas y generadores (definición inline)
expect: now
category: table
input: tbl: Encuentro Forestal (d6)
name: Encuentro Forestal
dice: d6

### table-inline-row-range
source: core §Tablas y generadores (definición inline, fila 1-2)
expect: now
category: table
input: 1-2: Nada — silencio inquietante
min: 1
max: 2
text: Nada — silencio inquietante

### table-inline-row-three
source: core §Tablas y generadores (definición inline, fila 3)
expect: now
category: table
input: 3: Rastro de animales, fresco
min: 3
max: 3
text: Rastro de animales, fresco

### table-inline-row-four
source: core §Tablas y generadores (definición inline, fila 4)
expect: now
category: table
input: 4: Campamento abandonado
min: 4
max: 4
text: Campamento abandonado

### table-inline-row-five
source: core §Tablas y generadores (definición inline, fila 5)
expect: now
category: table
input: 5: Viajero en el camino
min: 5
max: 5
text: Viajero en el camino

### table-inline-row-six
source: core §Tablas y generadores (definición inline, fila 6)
expect: now
category: table
input: 6: Algo te sigue
min: 6
max: 6
text: Algo te sigue

### table-multi-axis-header
source: core §Tablas y generadores (bloque multi-eje)
expect: now
category: table
input: tbl: NPC Role (d6) [Guardia, Mercader, Erudito, Mendigo, Noble, Sacerdote]
name: NPC Role
dice: d6
options.0: Guardia
options.1: Mercader
options.2: Erudito
options.3: Mendigo
options.4: Noble
options.5: Sacerdote

### table-multi-axis-result
source: core §Tablas y generadores (bloque multi-eje)
expect: now
category: table
input: tbl: NPC Role: d6=2 -> Mercader
name: NPC Role
dice: d6
value: 2
result: Mercader

### table-multi-axis-trait
source: core §Tablas y generadas (bloque multi-eje, eje Trait)
expect: now
category: table
input: Trait: d6=6 -> Obsesivo
axis: Trait
dice: d6
value: 6
result: Obsesivo

### table-multi-axis-want
source: core §Tablas y generadas (bloque multi-eje, eje Want)
expect: now
category: table
input: Want: d6=4 -> Conocimiento
axis: Want
dice: d6
value: 4
result: Conocimiento

### table-multi-axis-tag-result
source: core §Tablas y generadas (bloque multi-eje, resultado)
expect: now
category: tag
input: => [N:El Coleccionista|mercader|obsesivo|busca textos prohibidos]
type: N
name: El Coleccionista
tags.0: mercader
tags.1: obsesivo
tags.2: busca textos prohibidos

### table-available-set
source: core §Tablas y generadores (conjunto filtrado con resultado)
expect: now
category: table
input: tbl: Pistas Disponibles [La pista del muelle, La carta rasgada, La sala cerrada]
name: Pistas Disponibles
options.0: La pista del muelle
options.1: La carta rasgada
options.2: La sala cerrada

### table-available-set-result
source: core §Tablas y generadores (conjunto filtrado con resultado)
expect: now
category: table
input: tbl: Pistas Disponibles -> La carta rasgada
name: Pistas Disponibles
result: La carta rasgada

## Core — narrative and meta

### prose-consequence
source: core §Narrativa y meta
expect: now
category: prose
input: => La sala apesta a moho y podredumbre.
count.meta_notes: 0
count.dialogues: 0
count.narrative_blocks: 0

### prose-dialogue
source: core §Narrativa y meta
expect: later
category: prose
input: N (Guardia): "¿Quién anda ahí?"  PC (Alex, susurro): "Nada."
dialogues.0.speaker: N (Guardia)
dialogues.0.text: ¿Quién anda ahí?
dialogues.1.speaker: PC (Alex, susurro)
dialogues.1.text: Nada.

### prose-narrative-line
source: core §Narrativa y meta
expect: later
category: prose
input: \--- El diario dice: "Día 47: las mareas ya no obedecen a la luna." ---\
narrative_blocks.0.start_line: 1
narrative_blocks.0.end_line: 1

### prose-meta-note
source: core §Narrativa y meta (meta notes)
expect: now
category: prose
input: (note: el faro está apagado)
meta_notes.0.content: note: el faro está apagado
meta_notes.0.label: note
meta_notes.0.normalized_label: note
meta_notes.0.text: el faro está apagado

### prose-meta-house
source: core §Narrativa y meta (meta notes)
expect: now
category: prose
input: (house: las trampas se rompen al segundo uso)
meta_notes.0.content: house: las trampas se rompen al segundo uso
meta_notes.0.label: house
meta_notes.0.normalized_label: house
meta_notes.0.text: las trampas se rompen al segundo uso

### prose-meta-retcon
source: core §Narrativa y meta (retcon)
expect: now
category: prose
input: (retcon: olvidé el +1 por cobertura — en realidad 4 vs ND 4, Éxito)
meta_notes.0.content: retcon: olvidé el +1 por cobertura — en realidad 4 vs ND 4, Éxito
meta_notes.0.label: retcon
meta_notes.0.normalized_label: retcon
meta_notes.0.text: olvidé el +1 por cobertura — en realidad 4 vs ND 4, Éxito

### prose-retcon-roll-line
source: core §Narrativa y meta (retcon)
expect: now
category: dice-line
input: d: Sigilo d6=3 vs ND 4 -> Fallo (retcon: olvidé el +1 por cobertura — en realidad 4 vs ND 4, Éxito)
label: Sigilo
notation: d6
total: 3
target.label: ND
target.value: 4
target.op: vs
result: Fallo

## Dice Notation add-on — dice types

### dice-standard-d6
source: dice add-on §Tirar dados
expect: now
category: dice
input: d6
count: 1
sides: 6
count.kept: 1

### dice-standard-2d6
source: dice add-on §Tirar dados
expect: now
category: dice
input: 2d6
count: 2
sides: 6
count.kept: 2

### dice-standard-4d10
source: dice add-on §Tirar dados
expect: now
category: dice
input: 4d10
count: 4
sides: 10
count.kept: 4

### dice-standard-d20
source: dice add-on §Tirar dados
expect: now
category: dice
input: d20
count: 1
sides: 20

### dice-standard-d100
source: dice add-on §Tirar dados
expect: now
category: dice
input: d100
count: 1
sides: 100

### dice-rare-sides-d3
source: dice add-on FAQ (d3, d7, d13, d100)
expect: now
category: dice
input: d3
sides: 3

### dice-rare-sides-d7
source: dice add-on FAQ (d3, d7, d13, d100)
expect: now
category: dice
input: d7
sides: 7

### dice-rare-sides-d13
source: dice add-on FAQ (d3, d7, d13, d100)
expect: now
category: dice
input: d13
sides: 13

### dice-percentile
source: dice add-on §Tirar dados (d%)
expect: now
category: dice
input: d%
count: 1
sides: 100
is_percentile: true

### dice-percentile-four
source: dice add-on A.1 (4d% equivale a 4d100)
expect: now
category: dice
input: 4d%
count: 4
sides: 100
is_percentile: true

### dice-fudge
source: dice add-on §Tirar dados (dF)
expect: now
category: dice
input: dF
count: 1
sides: 0
display: ~1df

### dice-fudge-four
source: dice add-on §Tirar dados (4dF)
expect: now
category: dice
input: 4dF
count: 4
sides: 0
display: ~4df

### dice-fudge-variant-one
source: dice add-on A.1 (dF.1)
expect: now
category: dice
input: dF.1
count: 1
sides: 0
display: ~1df.1

### dice-fudge-variant-two
source: dice add-on A.1 (dF.2)
expect: now
category: dice
input: dF.2
count: 1
sides: 0
display: ~1df

## Dice Notation add-on — modifiers

### dice-modifier-plus
source: dice add-on §Modificador plano
expect: now
category: dice
input: d6+3
count: 1
sides: 6
display: ~1d6+3

### dice-modifier-minus
source: dice add-on §Modificador plano
expect: now
category: dice
input: 2d6-1
count: 2
sides: 6
display: ~2d6-1

### dice-modifier-plus-five
source: dice add-on §Modificador plano
expect: now
category: dice
input: d20+5
count: 1
sides: 20
display: ~1d20+5

### dice-keep-highest-one
source: dice add-on §Mantener o descartar dados
expect: now
category: dice
input: 2d20kh1
count: 2
sides: 20
count.kept: 1
count.dropped: 1
display: ~2d20kh1

### dice-keep-lowest-one
source: dice add-on §Mantener o descartar dados
expect: now
category: dice
input: 2d20kl1
count: 2
sides: 20
count.kept: 1
count.dropped: 1
display: ~2d20kl1

### dice-keep-highest-three
source: dice add-on §Mantener o descartar dados
expect: now
category: dice
input: 4d6kh3
count: 4
sides: 6
count.kept: 3
count.dropped: 1
display: ~4d6kh3

### dice-drop-lowest-one
source: dice add-on §Mantener o descartar dados
expect: now
category: dice
input: 4d6dl1
count: 4
sides: 6
count.kept: 3
count.dropped: 1
display: ~4d6dl1

### dice-drop-highest-one
source: dice add-on §Mantener o descartar dados
expect: now
category: dice
input: 4d6dh1
count: 4
sides: 6
count.kept: 3
count.dropped: 1
display: ~4d6dh1

### dice-keep-shorthand
source: dice add-on §Mantener o descartar dados (k equivale a más alto)
expect: now
category: dice
input: 2d20k1
count: 2
sides: 20
count.kept: 1
count.dropped: 1
display: ~2d20k1

### dice-drop-shorthand
source: dice add-on §Mantener o descartar dados (d equivale a más bajo)
expect: now
category: dice
input: 4d6d1
count: 4
sides: 6
count.kept: 3
count.dropped: 1
display: ~4d6d1

### dice-keep-with-modifier
source: dice add-on §Patrones comunes (ventaja/desventaja)
expect: now
category: dice
input: 2d20kh1+4
count: 2
sides: 20
count.kept: 1
count.dropped: 1
display: ~2d20kh1+4

### dice-exploding
source: dice add-on §Dados que explotan
expect: now
category: dice
input: d6!
count: 1
sides: 6
display: ~1d6!

### dice-exploding-two
source: dice add-on §Dados que explotan
expect: now
category: dice
input: 2d6!
count: 2
sides: 6
display: ~2d6!

### dice-exploding-compound
source: dice add-on §Dados que explotan (d6!!)
expect: now
category: dice
input: d6!!
count: 1
sides: 6
display: ~1d6!

### dice-exploding-compare
source: dice add-on §Dados que explotan (2d6!>4)
expect: now
category: dice
input: 2d6!>4
count: 2
sides: 6
exploding: true
explode_operator: >
explode_target: 4
operator: nil
target: 0
recorded_total: nil

### dice-exploding-compare-lte
source: dice add-on §Dados que explotan (4d10!<=3)
expect: now
category: dice
input: 4d10!<=3
count: 4
sides: 10
exploding: true
explode_operator: <=
explode_target: 3
operator: nil
target: 0
recorded_total: nil

### dice-exploding-not-equal
source: dice add-on §La regla del espacio (2d6!=13)
expect: now
category: dice
input: 2d6!=13
count: 2
sides: 6
exploding: true
explode_operator: !=
explode_target: 13
operator: nil
target: 0
recorded_total: nil

### dice-exploding-recorded
source: dice add-on §La regla del espacio (2d6! =13)
expect: now
category: dice
input: 2d6! =13
count: 2
sides: 6
operator: nil
target: 0
recorded_total: 13

### dice-pool-greater-or-equal
source: dice add-on §Pools de dados
expect: now
category: dice
input: 5d6>=5
count: 5
sides: 6
operator: >=
target: 5
target_mode: successes

### dice-pool-greater
source: dice add-on §Pools de dados
expect: now
category: dice
input: 4d10>7
count: 4
sides: 10
operator: >
target: 7
target_mode: successes

### dice-pool-less
source: dice add-on §Pools de dados (spec delta: < como objetivo de pool)
expect: now
category: dice
input: 4d6<3
count: 4
sides: 6
operator: <
target: 3
target_mode: successes

### dice-pool-deprecated-arrow
source: spec delta dice-notation (forma >> deprecada)
expect: now
category: dice
input: 6d6>>4
count: 6
sides: 6
operator: >>
target: 4
target_mode: successes

### dice-pool-equals
source: dice add-on §Pools de dados (10d6=6)
expect: later
category: dice
input: 10d6=6
operator: =
target: 6
target_mode: successes

### dice-pool-failure-target
source: dice add-on §Pools de dados (4d6>4f<3)
expect: later
category: dice
input: 4d6>4f<3
operator: >
target: 4
target_mode: successes

### dice-modifier-order-explode-then-keep
source: dice add-on §Modificadores (orden fijo)
expect: now
category: dice
input: 5d10!k2
count: 5
sides: 10
display: ~5d10!k2

### dice-modifier-order-normalized
source: dice add-on §Modificadores (orden fijo)
expect: now
category: dice
input: 5d10k2!
count: 5
sides: 10
display: ~5d10!k2

### dice-display-vs-spacing
source: spec delta dice-notation (comparación separada por un espacio)
expect: now
category: dice
input: 2d6+3 vs 8
count: 2
sides: 6
operator: vs
target: 8
target_mode: sum
display: ~2d6+3 vs 8

## Dice Notation add-on — unsupported constructs

### dice-unsupported-reroll
source: spec delta dice-notation (construcción no soportada r)
expect: now
category: dice
input: 4d6r
error: ~unsupported dice modifier: r

### dice-unsupported-unique
source: spec delta dice-notation (construcción no soportada u)
expect: now
category: dice
input: 4d6u
error: ~unsupported dice modifier: u

### dice-unsupported-critical-success
source: spec delta dice-notation (construcción no soportada cs)
expect: now
category: dice
input: 2d20cs
error: ~unsupported dice modifier: cs

### dice-unsupported-critical-failure
source: spec delta dice-notation (construcción no soportada cf)
expect: now
category: dice
input: 2d20cf
error: ~unsupported dice modifier: cf

### dice-unsupported-sort
source: spec delta dice-notation (construcción no soportada s)
expect: now
category: dice
input: 4d6s
error: ~unsupported dice modifier: s

### dice-unsupported-grouped
source: spec delta dice-notation (expresión agrupada)
expect: now
category: dice
input: 2d6{1+2}
error: ~grouped expression

### dice-unsupported-descriptions
source: spec delta dice-notation (descripciones //)
expect: now
category: dice
input: 2d6//a note
error: ~//descriptions

### dice-unsupported-min
source: spec delta dice-notation (min{n})
expect: now
category: dice
input: 2d6min{1}
error: ~min{n}

### dice-unsupported-max
source: spec delta dice-notation (max{n})
expect: now
category: dice
input: 2d6max{3}
error: ~max{n}

### dice-unsupported-second-term
source: spec delta dice-notation (no dos términos de dados)
expect: now
category: dice
input: 2d6+1d4
error: ~multiple dice terms

### dice-unsupported-descriptions-inline
source: dice add-on §Descripciones de tirada (4d6dl1 //Fuerza)
expect: now
category: dice
input: 4d6dl1 //Fuerza
error: ~//descriptions

## Dice Notation add-on — constructs still to be implemented

### dice-math-multiply
source: dice add-on A.5 (2d10/d20, d6*5, d15%2, 3d20^4)
expect: later
category: dice
input: d6*5
sides: 6

### dice-math-divide
source: dice add-on A.5
expect: later
category: dice
input: 2d10/d20
count: 2
sides: 10

### dice-math-modulo
source: dice add-on A.5
expect: later
category: dice
input: d15%2
sides: 15

### dice-math-exponent
source: dice add-on A.5
expect: later
category: dice
input: 3d20^4
count: 3
sides: 20

### dice-math-dice-count
source: dice add-on A.5 ((4-2)d10)
expect: later
category: dice
input: (4-2)d10
count: 2
sides: 10

### dice-math-dice-sides
source: dice add-on A.5 (3d(2*6))
expect: later
category: dice
input: 3d(2*6)
count: 3
sides: 12

### dice-math-precedence
source: dice add-on A.5 (1d6+2*3)
expect: later
category: dice
input: 1d6+2*3
count: 1
sides: 6

### dice-math-precedence-parentheses
source: dice add-on A.5 ((1d6+2)*3)
expect: later
category: dice
input: (1d6+2)*3
count: 1
sides: 6

### dice-grouped-rolls
source: dice add-on §Tiradas agrupadas ({4d6, 2d10, d4})
expect: later
category: dice
input: {4d6, 2d10, d4}
count.sub_rolls: 3

### dice-grouped-keep
source: dice add-on A.3 ({4d10, 5d6, 2d10}k2)
expect: later
category: dice
input: {4d10, 5d6, 2d10}k2
count.sub_rolls: 3

### dice-grouped-exploding-keep
source: dice add-on §Patrones comunes (Savage Worlds)
expect: later
category: dice
input: {d8!, d6!}kh1
count.sub_rolls: 2

### dice-descriptions-block
source: dice add-on A.4 (4d6 /* Daño de hielo */)
expect: later
category: dice
input: 4d6 /* Daño de hielo */
count: 1
sides: 6

### dice-count-one
source: dice add-on A.1 (1d10)
expect: now
category: dice
input: 1d10
count: 1
sides: 10

### dice-count-zero-invalid
source: dice add-on A.1 (0d10 inválido)
expect: now
category: dice
input: 0d10
error: ~invalid dice count

### dice-count-too-many-invalid
source: dice add-on A.1 (1000d6 inválido)
expect: now
category: dice
input: 1000d6
error: ~Too many dice

### dice-count-maximum
source: dice add-on A.1 (999d6 válido)
expect: later
category: dice
input: 999d6
count: 999
sides: 6

### dice-count-negative-invalid
source: dice add-on A.1 (-1d20 inválido)
expect: now
category: dice
input: -1d20
error: ~invalid dice notation

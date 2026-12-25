# Design: Lonelog v1.7 Tag State

## Technical Approach

The v1.7 tag is a statement that accumulates. The design therefore splits the
work in two pure layers, and keeps every Neovim-dependent layer on top of
them:

1. `lua/lonelog/parsers/tag_value.lua` — **the value model.** A pure function
   from a value string to a value object. It knows the value kinds of
   Appendix D §D.5.4 (plain, removal, replacement, category, category
   add/remove, numeric set, numeric adjust, count set, count adjust), the
   category grouping of §D.5.2, and the deprecated shapes of Appendix E §E.3.
   It never touches the buffer.
2. `lua/lonelog/parsers/tag_state.lua` — **the resolver.** A pure function
   from the ordered list of parsed tags to the resolved state of each
   element. It applies the values of each tag in document order, so later
   tags accumulate over earlier ones (§D.5.4).
3. `lua/lonelog/parsers/tags.lua` — **the adapter.** It keeps every field it
   exposes today (so the pickers and the add-ons do not break) and adds the
   counter that the name carries, absolute (`Clock 3/6`) or relative
   (`Clock Sospecha+1`), plus the normalised type that keeps `Clock` and `E`
   apart.
4. `lua/lonelog/cache/init.lua` — **the server.** On refresh it resolves the
   state of every element and attaches it to the cached data, next to the
   existing `first_seen`, `last_seen` and `mention_count`. The progress array
   is built from the resolved state, so a clock that was only ever recorded
   relatively is visible.
5. `lua/lonelog/commands/progress.lua` — **the writer.** The current value
   comes from the resolver, not from a regex over the buffer.
6. `lua/lonelog/completion.lua` — **the assistant.** The value position of a
   tag completes the values already known for that element.

Nothing in this change rewrites a user log, and nothing adds a config key.

## Module Layout

```
lua/lonelog/
├── parsers/
│   ├── tag_value.lua      NEW   pure: string  → value object
│   ├── tag_state.lua      NEW   pure: tags[]  → resolved state
│   ├── tags.lua           MOD   adapter: tag text → {type, name, counter, values}
│   └── …
├── cache/init.lua         MOD   serves the resolved state per element
├── commands/progress.lua  MOD   increments through the resolved state
└── completion.lua         MOD   completes values, not only names
```

Dependencies point one way only:

```
completion.lua ──▶ cache ──▶ parsers.tags ──▶ parsers.tag_value
                                     │
commands/progress.lua ──▶ cache ──▶ parsers.tag_state ──▶ parsers.tag_value
```

`parsers.tag_value` and `parsers.tag_state` require nothing from the plugin.
They are string and table functions.

## Public Shape of the Value Model

```lua
---@class TagValue
---@field kind "plain"
---            |"removal"
---            |"replacement"
---            |"category"
---            |"category_add"
---            |"category_remove"
---            |"numeric_set"
---            |"numeric_adjust"
---            |"count_set"
---            |"count_adjust"
---@field raw string          the value exactly as written
---@field value string|nil     plain value, or category member
---@field old string|nil      replacement source
---@field new string|nil      replacement target
---@field category string|nil  category name, for the category kinds
---@field members string[]     members of a category value
---@field field string|nil     numeric field name ("HP", "Gold")
---@field amount number|nil    numeric or count amount
---@field deprecated boolean   true when read from a deprecated shape
---@field deprecated_shape string|nil  the shape it was read from
```

Kinds and their syntax, per Appendix D §D.5.4:

| Syntax | Kind | Notes |
|---|---|---|
| `friendly` | `plain` | adds a value |
| `-injured` | `removal` | removes a value or a category member |
| `friendly>hostile` / `friendly→hostile` | `replacement` | replaces a value |
| `status:alert` | `category` | replaces what the category held |
| `trait:friendly,curious` | `category` | one category value, two members |
| `status:+alert` | `category_add` | adds a member |
| `status:-alert` | `category_remove` | removes a member |
| `HP 8` | `numeric_set` | fixes a number |
| `HP+3` / `HP-2` | `numeric_adjust` | adjusts a number |
| `×6` | `count_set` | fixes a count |
| `×+2` / `×-1` | `count_adjust` | adjusts a count |

## Public Shape of the State

```lua
---@class TagState
---@field type string          "N", "PC", "Clock", "Track", "Timer", "E", "Thread", …
---@field name string          the element name
---@field values string[]      the plain values known about the element
---@field categories table<string, string[]>  category → members
---@field numerics table<string, number>      field → value
---@field numeric_max table<string, number>  field → maximum, when written "N/M"
---@field count number|nil     the count, when the element has one
---@field counter table|nil    {current, max, relative} for a progress element
---@field state string|nil     the single state of a thread
---@field first_seen number    line of the first mention
---@field last_seen number     line of the last mention
---@field mention_count number number of mentions
---@field lines number[]       every line that mentions the element
```

## Architecture Decisions

| Option | Tradeoff | Decision | Why |
|---|---|---|---|
| Where the value model lives | `parsers/tag_value.lua` · inside `parsers/tags.lua` · a separate `tag/` package | `parsers/tag_value.lua` | A pure function over strings is the layer that can be tested without a single mock. `parsers/` is the data-extraction directory by convention, and `parsers/tags.lua` already exists as the adapter |
| Where the resolver lives | `parsers/tag_state.lua` · inside `cache/init.lua` | `parsers/tag_state.lua` | The cache is the server, not the algorithm. Keeping the resolver pure means the accumulation rules can be tested against the spec examples directly, and the cache keeps one line of wiring |
| How the state is keyed | by name only · by type **and** name | by type and name | `[N:Jonah]` and `[PC:Jonah]` are different elements. The cache already aggregates per type, and the resolver follows the same key |
| How plain values accumulate | always a set · always a single slot · documented rule | **documented rule**: a plain value accumulates into the value set; a plain value written when the element's previous mention carried exactly one plain value replaces that value | Appendix D §D.5.4 and the core accumulation table make plain values accumulate (`[N:Jonah\|captured]` *adds* to `friendly AND injured`), while Appendix E §E.3 shows the deprecated sequence `[N:Guard\|alert]` then `[N:Guard\|unconscious]` meaning *unconscious replaces alert*. The rule above is the one that satisfies both cited examples. The tension is stated in the `tag-state` spec and in the proposal's risk table |
| Where the deprecated shapes are recognised | in the value model · in the tag parser | in the value model | Every deprecated shape is a *value* shape, except the ones in the name (count, arithmetic, owner), which the tag parser splits out before the values are parsed. The value model receives the already-split name and reports `deprecated = true` |
| How the counter is carried | in the `tags` list only · as a `counter` field | as a `counter` field **and** kept in the `tags` list | The pickers show the counter among the values today. The field is what the resolver and the progress command read; the list entry is what keeps the UI unchanged |
| What the progress command writes | absolute counter in place · relative form appended | absolute counter in place when the element has one, relative form appended when it does not | The log accumulates, so the relative form is the canonical way to record an increment — but replacing the counter in place keeps the plugin's existing "insert and increment" behaviour and keeps the log readable. Both forms resolve to the same state |
| How the state reaches the consumer | a new top-level cache key · a field on each entity entry | both: `data.states` plus a `state` field on each entity entry | `data.states` is the canonical list, including elements that are not entities (a `Timer` has no entity array today). The `state` field lets an existing consumer reach the resolved state without a second lookup |
| How completion finds the values | reparse the buffer · read the cache | read the cache | The completion already caches the parsed tags per changedtick. Deriving the value list from them costs nothing and keeps typing responsive |
| Thread state | a value in the value set · a single `state` field | a single `state` field | Appendix D §D.5.6: "Un hilo tiene un solo estado, que se cambia con `old>new`". The deprecated `[Thread:Escape\|Closed]` therefore sets the state to `Closed` rather than adding a value |
| Whether `+value` is a kind of its own | dropped, because the sources define `+` only for category members · kept as an explicit plain addition | kept as an explicit plain addition | The sources (§D.5.4) define `categoria:+v` and `categoria:-v`, and a plain `-valor`; they do not define a plain `+valor`. The plugin's existing parser and its tag-update keymap already treat `+captured` as an addition, and the plugin's existing tags in the wild use it. Dropping the kind would silently change the meaning of those values, so the syntax is carried over as `plain_add` and documented as the plugin's own extension rather than as a source requirement. An explicit addition always accumulates, even in the single-value slot case |

## Data Flow

```
buffer lines
    │
    ▼
parsers.tags.parse_tags(bufnr)            existing adapter
    │  {type, name, tags[], changes[], additions[], removals[],
    │   counter = {kind="absolute"|"relative", current, max, delta}}
    │
    ├──► deprecated shape in the NAME?   (count, arithmetic, owner)
    │      [N:Bandits×6] → name "Bandits", counter/count 6
    │      [Wealth:Gold 45] → name "Gold" (no owner), numeric field "Gold"
    │
    ▼
parsers.tag_value.parse_values(str)        NEW — pure
    │  → [ {kind="plain", value="friendly"},
    │      {kind="numeric_adjust", field="HP", amount=-2},
    │      {kind="category", category="status", members={"alert"}} ]
    │
    ▼
parsers.tag_state.resolve(tags)            NEW — pure
    │  applies the values in document order, per element (type, name)
    │
    ▼
TagState { type, name, values[], categories{}, numerics{}, count,
           counter{}, state, first_seen, last_seen, mention_count, lines[] }
    │
    ▼
cache.refresh(bufnr)
    │  data.states = resolved states
    │  data.npcs[i].state = the same table   (likewise for every entity array)
    │  data.progress = built from the resolved counter
    │
    ├──► commands.progress.increment_progress()   reads the current value
    │                                               from the resolved state
    └──► completion.complete_tag()                offers the known values
```

## The Resolver Algorithm

```
resolve(tags) → states

  states = {}          -- key: type .. "\0" .. name
  order = []           -- insertion order, for a stable result

  for each tag in tags (document order):
      if tag.is_reference:              -- [&#Type:Name] changes nothing (D.5.5)
          continue

      key = tag.type .. "\0" .. tag.name
      state = states[key]
      if state == nil:
          state = new_state(tag.type, tag.name)
          states[key] = state
          order[#order+1] = key

      state.first_seen = min(state.first_seen, tag.line)
      state.last_seen  = max(state.last_seen,  tag.line)
      state.mention_count = state.mention_count + 1
      state.lines[#state.lines+1] = tag.line

      -- 1. the counter carried by the name
      apply_counter(state, tag.counter)
      --    absolute {current, max}  → state.counter = {current, max}
      --    relative {delta}         → state.counter.current =
      --                                   (state.counter.current or 0) + delta
      --    count in the name        → state.count = n

      -- 2. the values, in the order they are written
      for each value in tag.values:
          apply_value(state, value)

  return the states in insertion order

apply_value(state, value):
  switch value.kind:

  "plain"
      if state.single_value_slot and state.values has exactly one value
          and that value came from a single-valued tag:
          replace it                     -- the deprecated single-value slot
      else:
          append it if it is not already present

  "removal"
      remove value.value from state.values
      (if the value names a category member, remove it from the category)

  "replacement"
      if state.values contains value.old: replace it with value.new
      else: append value.new             -- replacing something unknown adds

  "category"
      state.categories[value.category] = copy of value.members
      -- "reemplaza lo que la categoría tenía" (D.5.4)

  "category_add"
      append each member to state.categories[value.category]

  "category_remove"
      remove each member from state.categories[value.category]

  "numeric_set"
      state.numerics[value.field] = value.amount
      state.numeric_max[value.field] = value.max   (when written "N/M")

  "numeric_adjust"
      state.numerics[value.field] = (state.numerics[value.field] or 0) + amount

  "count_set"
      state.count = value.amount

  "count_adjust"
      state.count = (state.count or 0) + value.amount

  "thread_state"
      state.state = value.new
```

The single-value slot rule (the deprecated `[N:Guard|alert]` →
`[N:Guard|unconscious]` sequence) is implemented by remembering, per element,
whether the plain values known so far came from tags that carried exactly one
plain value and no category. It is a single boolean per element, and it is
reset as soon as the element carries an explicit category or more than one
plain value.

## Interfaces / Contracts

### New module: `lua/lonelog/parsers/tag_value.lua`

```lua
---Parse one tag value.
---@param raw string
---@return TagValue|nil
function M.parse_value(raw) end

---Parse every value of a tag, in the order written.
---@param raw string   the text between the pipes
---@return TagValue[]
function M.parse_values(raw) end

---Split a name that carries a deprecated shape.
---@param name string
---@return string name, TagValue|nil embedded, boolean deprecated
function M.split_deprecated_name(name) end
```

### New module: `lua/lonelog/parsers/tag_state.lua`

```lua
---Resolve the state of every element mentioned by the tags.
---@param tags table[]   the parsed tags, in document order
---@return table[]       the resolved states, in first-mention order
function M.resolve(tags) end

---Apply one value to one state.
---@param state TagState
---@param value TagValue
function M.apply_value(state, value) end
```

### Cache delta

```lua
---@field states TagState[]   the resolved state of every element
-- each entity entry gains:
---@field state TagState       the resolved state of that element
```

## Test Mock Requirements

Required by the `design` rule in `openspec/config.yaml`:

- `parsers/tag_value.lua` → **no mocks**: pure functions over strings.
- `parsers/tag_state.lua` → **no mocks**: pure functions over tables.
- `parsers/tags.lua` → mock of `vim.api.nvim_buf_get_lines`,
  `vim.api.nvim_get_current_buf`, `vim.tbl_filter`, `vim.tbl_map`,
  `vim.deepcopy` (already the case in `tests/test_tags.lua`).
- `cache/init.lua` → mock of `vim.api.nvim_buf_get_lines`,
  `vim.api.nvim_buf_get_changedtick`, `vim.api.nvim_get_current_buf`,
  `vim.deepcopy`, `vim.tbl_filter`, `vim.tbl_map`.
- `commands/progress.lua` → mock of `vim.api.nvim_buf_get_lines`,
  `nvim_buf_set_lines`, `nvim_win_get_cursor`, `nvim_get_current_buf`,
  `vim.notify`, `vim.log.levels`.
- `completion.lua` → mock of `vim.api.nvim_win_get_cursor`,
  `nvim_buf_get_lines`, `nvim_get_current_buf`,
  `nvim_buf_get_changedtick`, `vim.fn.complete`, `vim.fn.pumvisible`.

## Test Commands

```bash
# Everything (the documented check command)
bash scripts/test.sh

# One suite
bash scripts/test.sh tests/test_tag_value.lua
bash scripts/test.sh tests/test_tag_state.lua
bash scripts/test.sh tests/test_tags.lua
bash scripts/test.sh tests/test_cache.lua
bash scripts/test.sh tests/test_progress.lua
bash scripts/test.sh tests/test_completion.lua

# A suite standalone
lua tests/test_tag_value.lua
```

## Open Questions

- The plain-value accumulation rule and the deprecated single-value example
  are in tension (see the decision table). The rule chosen satisfies both
  cited examples; a future revision of the standard that resolves the tension
  explicitly would remove the special case.
- `[Inv:Varita|cargas 2/5]` (resources add-on) is read as a numeric field with
  a maximum. The core standard only defines `Stat N`; the maximum is an
  extension taken from the resources add-on and is marked as such.

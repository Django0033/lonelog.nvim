<div align="center">

# lonelog.nvim

[![Neovim](https://img.shields.io/badge/Neovim-0.8+-green.svg?style=flat-square&logo=neovim)](https://neovim.io)
[![License: MIT](https://img.shields.io/badge/License-MIT-yellow.svg?style=flat-square)](/LICENSE)
[![Lua](https://img.shields.io/badge/Lua-blue.svg?style=flat-square&logo=lua)](https://www.lua.org)
[![PRs Welcome](https://img.shields.io/badge/PRs-welcome-brightgreen.svg?style=flat-square)](https://github.com/Django0033/lonelog.nvim/pulls)

Solo tabletop RPG toolkit for Neovim — oracles, dice, notation, and session management.

[Features](#features) • [Quick start](#quick-start) • [Notation](#notation) • [Installation](#installation) • [Configuration](#configuration) • [Documentation](#documentation)

</div>

lonelog.nvim implements the [Lonelog notation standard](https://github.com/valgur/lonelog) (v1.7.0), a structured markdown format for solo RPG session logs. All features are pure Lua with zero external dependencies.

```markdown
## Session 5

### S1 *The abandoned mine*
@ Enter the darkness
? Is anyone here?
d: Golpear +[flanqueo] 2d6+2[4, 3]=9 -> Impacto
=> The tunnel is empty, but torchlight flickers ahead.
[Clock:Alerta 3/6]

### S2 *Collapsed passage*
d: Sigilo d6=5 >= 4 -> S
[PC:Alex|HP 8]
```

Press `<leader>lR` on any `d:` line to roll it again. Only the total is
replaced — the label, the roll context, the target and the result stay exactly
as you wrote them.

> [!TIP]
> Open a `.md` file, press `<leader>lO` to roll an oracle, then `<leader>lsm` to insert a scene marker.

## Features

**Dice engine** — Standard notation (`2d6+3`), keep/drop (`2d20kh1`, `4d6dl1`), exploding (`4d6!`), pools that count successes (`5d6>=5`), percentile (`d%`), Fate dice (`4dF`) and the neutral `vs` target.

**Oracle system** — Fate (7 weighted outcomes), Binary (50/50), and Mythic (2d10 + chaos factor) oracles with persistent chaos factor and interactive adjustment. Oracle notation includes question likelihoods, full/compact/bare answers and response codes.

**Tag navigation** — Browse tags by type (NPCs, locations, PCs, threads, foes, inventory, rooms) with search filtering in the native browser. Each entity appears once with its resolved state, and search matches any of its occurrences. Jump to its first line instantly.

**Scene navigation** — Navigate main scenes, flashbacks, sub-scenes, and thread scenes. Auto-numbering for scene markers, and storyline POV declarations (`@(Jordan)`) shown in the scene picker.

**Progress elements** — Insert and increment clocks (`[Clock:Name 0/5]`), tracks (`[Track:Name 0/5]`), and timers (`[Timer:Name 3]`) with smart auto-increment. Progress commands act on the tag under the cursor, and a fresh timer asks for its initial value (default 3).

**Element state** — Every tag accumulates over the ones before it: values, categories, numeric fields, counts and counters are resolved into the current state of each element.

**Session management** — Auto-numbered session headers, campaign YAML frontmatter with auto-updating dates, and a session summary with scene/tag/dice breakdown and oracle result distribution.

**Inline rolling** — Roll dice, resolve table lookups, and process generator blocks directly on the current line with a single keypress.

**Tag autocomplete** — Automatic name and value completion when editing tags, with relevance-based sorting and `<C-n>`/`<C-p>` menu navigation. Name suggestions summarize the element's resolved state across all its occurrences. The menu is automatic only; while open it temporarily claims `<C-n>`/`<C-p>` and restores any previous mappings when it closes.

**Add-on system** — Optional modules for combat blocks with round markers, dungeon status with room state editor and ASCII maps, and resource tracking with supply dice and slot-based inventory.

**Picker backends** — Telescope, Snacks or the built-in vertical split browser. `picker = "auto"` picks Telescope, then Snacks, then the native picker; the native group browser supports search with `/`.

**Zero dependencies** — Pure Lua, requires only Neovim 0.8+.

## Quick start

Press `<leader>` followed by these keys:

### Core

| Key | Action |
|-----|--------|
| `<leader>lO` | Roll an oracle |
| `<leader>lD` | Interactive dice roller |
| `<leader>lR` | Roll current line |
| `<leader>lT` | Browse tags (with search in native browser) |
| `<leader>lS` | Browse scenes |
| `<leader>lC` | Adjust chaos factor |
| `<leader>lI` | Insert last result |

### Session

| Key | Action |
|-----|--------|
| `<leader>lsh` | Insert session header |
| `<leader>lsc` | Insert campaign header |
| `<leader>lsm` | Insert scene marker |
| `<leader>lsn` | Insert narrative block |
| `<leader>lss` | Show session summary |
| `<leader>l[` / `<leader>l]` | Previous / next scene |

### Notation

| Normal | Insert | Inserts |
|--------|--------|---------|
| `<leader>lia` | `<C-l>a` | `@ ` — action |
| `<leader>liq` | `<C-l>q` | `? ` — question |
| `<leader>lid` | `<C-l>d` | `d: ` — dice |
| `<leader>liN` | `<C-l>N` | `@(Name) ` — actor |

### Entity tags

| Normal | Insert | Tag |
|--------|--------|-----|
| `<leader>ltn` | `<C-l>n` | `[N:\|]` — NPC |
| `<leader>ltl` | `<C-l>l` | `[L:\|]` — Location |
| `<leader>ltp` | `<C-l>p` | `[PC:\|]` — PC |
| `<leader>ltt` | `<C-l>h` | `[Thread:\|Open]` |
| `<leader>ltr` | `<C-l>r` | `[#N:\|]` — Reference |
| `<leader>ltf` | `<C-l>f` | `[F:\|]` — Foe |
| `<leader>ltm` | — | `[R:\|]` — Room |
| `<leader>lti` | — | `[Inv:\|]` — Inventory |
| `<leader>ltw` | — | `[Wealth:Gold 0]` |

### Progress

| Key | Element | Format |
|-----|---------|--------|
| `<leader>lpc` | Clock | `[Clock:Name 0/5]` |
| `<leader>lpt` | Track | `[Track:Name 0/5]` |
| `<leader>lpi` | Timer | `[Timer:Name 3]` |

### Session summary

| Key | Action |
|-----|--------|
| `<leader>lss` | Show session overview |

The summary includes:
- Scenes list with context
- Tags grouped by type (NPCs, locations, threads, etc.)
- Notation counts (actions, questions, dice, notes, dialogues)
- Progress elements (clocks, tracks, timers)
- Dice breakdown by notation type (counts, sums, averages per notation)
- Oracle result distribution

See `:help lonelog-keymaps` for the complete keymap reference (45+ keymaps).

## Installation

<details open>
<summary><strong>lazy.nvim</strong></summary>

```lua
{
  "Django0033/lonelog.nvim",
  cmd = { "Lonelog", "LonelogOracle", "LonelogDice", "LonelogTags",
          "LonelogScenes", "LonelogRollLine" },
  config = function()
    require("lonelog").setup()
  end,
}
```

> If you enable add-ons, add their commands to `cmd`: `"LonelogCombat"`,
> `"LonelogRound"`, `"LonelogDungeonStatus"`, `"LonelogRoomGo"`,
> `"LonelogRoomState"`, `"LonelogResourcesBlock"`, `"LonelogSupplyRoll"`,
> `"LonelogWealthDelta"`, `"LonelogInvDelta"`, `"LonelogItemState"`,
> `"LonelogSlotInsert"`, `"LonelogSlotSummary"`.

</details>

<details>
<summary><strong>packer.nvim</strong></summary>

```lua
use {
  "Django0033/lonelog.nvim",
  config = function()
    require("lonelog").setup()
  end,
}
```

</details>

<details>
<summary><strong>vim.pack.add (Neovim 0.11+)</strong></summary>

```lua
-- init.lua
vim.pack.add({ 'https://github.com/Django0033/lonelog.nvim' })
require("lonelog").setup()
```

</details>

<details>
<summary><strong>git clone (built-in)</strong></summary>

```bash
git clone https://github.com/Django0033/lonelog.nvim.git \
  ~/.local/share/nvim/site/pack/plugins/start/lonelog.nvim
```

```lua
require("lonelog").setup()
```

</details>

## Configuration

```lua
require("lonelog").setup({
  picker = "auto",                -- "auto" | "telescope" | "snacks" | "native"
  sidebar = { width = 50 },
  float = { border = "rounded", height = 0.4, width = 0.6 },
  oracle = { default_table = "fate", persist_chaos = true, custom_tables = {} },
  dice = { max_dice = 100, max_sides = 1000 },
  prompt_for_scene_context = true,
  keymaps = { /* see :help lonelog-keymaps */ },
  highlight = {
    lonelogAction = { fg = "#ff6600", bold = true },
  },
  campaign = {
    default_ruleset = "",
    default_genre = "",
    default_player = "",
  },
  addons = {
    combat = false,
    dungeon = false,
    resources = false,
  },
})
```

> [!TIP]
> Define custom oracle tables with weighted or equal-probability entries:
> ```lua
> oracle = {
>   custom_tables = {
>     Weather = { "Sunny", "Cloudy", "Rain" },        -- equal weight
>     NPC_Reaction = { Hostile = 1, Neutral = 2, Friendly = 1 },  -- weighted
>   },
> }
> ```
> They appear in the `:LonelogOracle` picker alongside the built-in tables.

> [!TIP]
> `picker = "auto"` (default) uses Telescope when installed, then Snacks,
> then the native picker. Set `picker` to `"telescope"`, `"snacks"` or
> `"native"` to force a backend. The old `use_telescope = "auto" | true | false`
> key is still accepted as an alias when `picker` is not set.

> [!TIP]
> Disable or rebind any keymap:
> ```lua
> keymaps = {
>   oracle = false,             -- disable entirely
>   scene_marker = "<leader>z", -- rebind
> }
> ```

## Add-ons

Bundled but disabled by default. Enable the ones you need:

```lua
require("lonelog").setup({
  addons = {
    combat  = true,   -- [COMBAT] blocks, round markers, auto-roster
    dungeon = true,   -- dungeon status, room nav, room state editor
    resources = true, -- inventory, wealth, supply dice, resources block
  },
})
```

### Combat add-on keymaps

Combat uses `Rd#` round markers and `Rd# Roster:` snapshots, supports inline `[COMBAT]` blocks, and keeps all fields of `[PC:]`, `[N:]` and `[F:]` tags.

| Key | Action |
|-----|--------|
| `<leader>lxc` | Insert `[COMBAT]` block |
| `<leader>lxv` | Show combat status overview |
| `<leader>lxr` | Insert round marker |

### Dungeon add-on keymaps

Dungeon uses `status:`/`exits:` categories (`[R:3|status:cleared|hall|exits:N R2]`), supports v1.2 `exits:` syntax and `[DUNGEON STATUS]` blocks.

| Key | Action |
|-----|--------|
| `<leader>lxd` | Insert/update dungeon status block |
| `<leader>lxg` | Navigate to connected room |
| `<leader>lxs` | Toggle room state |

### Resources add-on keymaps

Resources use `×N` inventory counts, owner-based wealth tags (`[Wealth:Kael|Gold 45]`), the `d12→d10→d8→d6→d4→depleted` supply chain, and `[RESOURCES] ... [/RESOURCES]` snapshots.

| Key | Action |
|-----|--------|
| `<leader>lrr` | Insert resources status block |
| `<leader>lwd` | Add/subtract wealth |
| `<leader>lwi` | Add/subtract inventory |
| `<leader>lws` | Change item properties |
| `<leader>lts` | Insert inventory slot |

## Notation

Two things make up a Lonelog log: **dice lines** (`d:`) and **tags** (`[Type:…]`).

### Dice notation

| Notation | Example | What it does |
|----------|---------|--------------|
| `NdN` | `1d20` | Basic roll |
| `NdN+M` / `NdN-M` | `2d6+3` / `1d20-2` | Modifier, applied to the total |
| `NdN!` | `4d6!` | Exploding dice |
| `NdNkhK` | `2d20kh1` | Keep the K highest |
| `NdNklK` | `2d20kl1` | Keep the K lowest |
| `NdNdhK` / `NdNdlK` | `4d6dh1` / `4d6dl1` | Drop the K highest / lowest |
| `NdNkK` | `3d10k1` | Shorthand for keep highest |
| `NdNdK` | `4d6d1` | Shorthand for drop lowest |
| `NdN>=T` | `5d6>=5` | **Pool**: counts the dice showing 5 or more — the total *is* the count |
| `NdN<=T` | `4d6<=3` | **Pool**: counts the dice showing 3 or less |
| `NdN>T` | `2d6>7` | **Pool**: counts the dice above 7 |
| `NdN>>T` | `6d6>>4` | **Deprecated** spelling of the pool `6d6>=4`. Still read, still written |
| `d%` | `d%` | Percentile, the same as `d100` |
| `dF` / `dF.1` | `4dF` | Fudge/Fate dice. `4dF` is `4dF.2`; `4dF.1` is four blanks, one `+`, one `-` |
| `NdN vs T` | `1d100 vs 50` | **Core target**: the dice are summed and you compare them. Not a pool, and not a verdict |

> [!NOTE]
> A compare point (`>=`, `<=`, `>`) makes the roll a **pool**: the total is the
> number of dice that meet the target, not the sum of the dice. `5d6>=5` that
> rolls 2, 4, 5, 5, 6 gives `= 3`.

> [!WARNING]
> **The space rule.** When the expression carries a compare point, or ends with
> `!`, `r`, `u`, `cs` or `cf`, a space goes before the `=` that records the
> result: `2d6! =13`, never `2d6!=13` — which means "explode with any result
> but 13".

A rolled expression is displayed as `<expression>[<breakdown>] = <total>`.
The dice appear in the order they were rolled, and a die that exploded is
marked with a trailing `!` (e.g. `2d6![6!, 2, 4] = 12`). Keep/drop still sorts the kept dice in ascending order.

### The dice line

```
d: [Label] <dice>[+mod]=<total> [vs <target>] -> <result>
```

| Part | Example | Meaning |
|------|---------|---------|
| Label | `d: Golpear …` | What the roll is for. Free text. |
| Context | `+[flanqueo] -[herido]` | `+[…]` is what helps, `-[…]` is what hinders. **Descriptive only** — it never changes the total |
| Breakdown | `2d6+2[4, 3]` | The individual die results, right after the expression and before the `=`. Optional |
| Total | `=9` | The recorded result |
| Target | `vs ND 4` | A **core target**. It is **neutral**: it never decides success or failure on its own |
| Result | `-> Impacto` | Your own verdict |

Two rules worth knowing:

- **Rolling a line replaces only the total.** The label, the context, the target
  and the result stay byte for byte what you wrote.
- **The verdict is rewritten only when the line derives it.** A line that
  declares a comparison (`>=`, `>`, `<`, `<=`) and ends in a judgment token
  gets that token corrected when you re-roll it — and it keeps your language
  and your abbreviation: `S` becomes `F`, `Éxito` becomes `Fallo`. Free text
  like `-> Impacto` is never touched, and a `vs` target never rewrites
  anything.
- **A comparison without a written total is completed.** Rolling
  `d: Sigilo d6 >= 4` rolls the dice, writes the total and appends the verdict
  (`d: Sigilo d6=3 >= 4 -> Fail`). A written total keeps the pool behaviour
  (`d: 5d6>=5 = 3`), and `vs N` never adds a verdict.

```
d: Golpear +[flanqueo] 2d6+2[4, 3]=9 -> Impacto
d: Sigilo d6=5 >= 4 -> S
d: Sigilo d6 >= 4
d: Peligro d6+2=6 vs 4,8 -> Impacto Débil
```

### Oracle notation

A question can carry its likelihood at the end of the line:

```markdown
? Does the rope hold? (Likely)
? ¿El nudo aguanta? (Probable)
```

An oracle answer has three equivalent forms:

| Form | Example |
|------|---------|
| Full | `d: d100=60 vs 35 -> No` |
| Compact | `-> No, but... (d6=3)` |
| Bare | `-> No, but...` |

Compact and bare answers may use the response codes:

| Code | Meaning | Code | Meaning |
|------|---------|------|---------|
| `Y` | Yes | `N` | No |
| `Ya` | Yes, and... | `Na` | No, and... |
| `Yb` | Yes, but... | `Nb` | No, but... |
| `Yx` | Exceptional yes | `Nx` | Exceptional no |

The plugin parses question likelihoods, all three answer forms, and exposes the code meaning when an answer is a code (keeping the written answer intact).

### Scenes and actors

A storyline scene may declare its point-of-view character at the end of the line:

```markdown
T2-S1 *City archives* @(Jordan)
```

Inside that storyline, a bare `@` belongs to that POV character. The scene picker shows the POV next to the scene.

Action lines recognize the actor forms:

| Written | Meaning |
|---------|---------|
| `@ Pick the lock` | Primary PC |
| `@(Elara) Covers the door` | Named actor |
| `@(Elara > Jonah) Elara steadies the rope` | Lead/assist: Elara helps, Jonah rolls |
| `@(Elara+Jonah) Force the door` | Joint action by both actors |

### Meta notes

A meta note is an out-of-character aside: `(label: text)`. The label is a free lowercase word — suggested labels include `note`, `house`, `ruling`, `interp`, `retcon`, `todo`, `question`, `reflection`, `source`, and `break`. Bare parentheses `(text)` are also a meta note. Legacy `reminder:` and `house rule:` read as `todo:` and `house:`.

```markdown
(note: testing alternate stealth rule)
(retcon: forgot +1 from cover — actually 4 vs TN 4, Success)
(house rule: advantage on familiar terrain)
```

### Tags

A tag is `[Type:Name|value|value…]`. The **name is mandatory**; the values are
not free text, each one means something:

| Written | Means |
|---------|-------|
| `friendly` | A plain value. It **adds** to what is known about the element |
| `+captured` | An explicit addition. It always adds |
| `-injured` | Removes that value |
| `friendly>hostile` (also `→` and `->`) | Replaces that value |
| `status:alert` | A category value. It **replaces** what that category held |
| `status:+alert` / `status:-alert` | Adds or removes one member inside that category |
| `HP 8` | A numeric field, set |
| `HP+3` / `HP-2` | A numeric field, adjusted |
| `×6` | A count, set |
| `×+2` / `×-1` | A count, adjusted |

A category can carry several members: `trait:friendly,curious`. A value is
identified by **what it is**, not by its position: `HP 8` is a field, `×12` is a
count, `status:cleared` is a category, `friendly` is a plain value.

**Tags accumulate.** A later tag of the same element adds to what is already
known about it:

```
[N:Jonah|friendly|wounded]      -> Jonah is friendly and wounded
[N:Jonah|captured]               -> Jonah is friendly, wounded and captured
[N:Jonah|-injured]              -> the wounded value is gone
[N:Jonah|friendly>hostile]       -> Jonah is hostile now
```

The one exception is the deprecated single-value shape of Appendix E: when an
element's plain values come only from tags that carried one plain value and no
category, the later plain value replaces the earlier one.

#### Tag types

| Type | Carries | Example |
|------|---------|---------|
| `N` | NPC | `[N:Jonah|friendly,wounded]` |
| `L` | Location | `[L:Faro|ruinado,tormenta]` |
| `PC` | Player character | `[PC:Alex|HP 8]` |
| `E` | Event, **no counter** | `[E:Colapso del puente]` |
| `Clock` | A counter `X/Y` | `[Clock:Alerta 3/6]` |
| `Track` | A counter `X/Y` | `[Track:Pistas 2/6]` |
| `Timer` | A counter `X` | `[Timer:Aire 4]` |
| `Thread` | One single state | `[Thread:Escapar|Open]` |
| `#N` | A reference to an element defined before | `[#N:Jonah]` |

A thread has exactly **one** state, changed with `old>new`. An event that
carries a counter, `[E:Alerta 3/6]`, is the deprecated clock shape: it is read
as a clock, and the plugin writes `[Clock:…]` when it inserts one.

Counters can also be written relatively: `[Clock:Sospecha+1]`,
`[Track:Escape+2]`, `[Timer:Amanecer-1]`. A relative counter adjusts the value
the element already has.

#### Deprecated shapes

These are still read, with their current meaning, and the plugin never rejects
a tag. Write the current form instead:

| Deprecated | Current |
|------------|---------|
| `[N:Bandits×6]` | `[N:Bandits\|×6]` |
| `[Inv:Torch-1]` | `[Inv:Torch\|×-1]` |
| `[Wealth:Gold+15]` | `[Wealth:Kael\|Gold+15]` |
| `[Wealth:Gold 45]` | `[Wealth:Kael\|Gold 45]` |
| `[Thread:Escape\|Closed]` | `[Thread:Escape\|Open>Closed]` |
| `[N:Guard\|alert]` | `[N:Guard\|status:alert]` |
| `[R:3\|cleared\|library]` | `[R:3\|status:cleared\|library]` |

### What the plugin does with the state

- The **current state** of every element is resolved from every tag that
  mentions it: the values, the categories, the numeric fields, the count and
  the counter. A character whose health changed, a room that stopped being
  ruined, or a thread that moved from Open to Closed show the state they are
  in.
- The **progress command** reads the current value from that state instead of
  matching the line, so the relative forms work; a relative record is
  materialised as the resolved counter without adding its increment twice.
- The **tag completion** offers the values already known for the element, not
  only the names.
- The **session summary** builds its progress list from the resolved counters.

### Tables

`tbl:` records content from random tables and generators. Define a table inline:

```markdown
tbl: Forest Encounter (d6)
  1-2: Nothing — eerie silence
  3: Animal tracks, fresh
  4: Abandoned campsite
  5: Traveler on the road
  6: Something is following you
```

Or use a filtered option set or numbered options:

```markdown
tbl: Mood [Tense, Melancholic, Hopeful, Uncanny]
tbl: NPC Role (d6) [Guard, Merchant, Scholar, Beggar, Noble, Priest]
```

Record results with or without a written roll:

```markdown
tbl: Loot d100=42 -> A broken sword
tbl: Loot -> A broken sword
tbl: Mood -> Uncanny
```

Multi-axis generators record one result per axis:

```markdown
tbl: NPC Role: d6=2 -> Merchant
Trait: d6=6 -> Obsessive
Want: d6=4 -> Knowledge
```

`<leader>lR` on a `tbl:` line rolls the table's dice and resolves the entry from the definition in the buffer; definitions, full result lines, arrow-only results and multi-axis main results are supported. A multi-axis skeleton like `tbl: NPC Role:` is completed with the roll and resolved entry. Axis lines match an exact table or the unique table whose name ends in the axis (`Trait:` → `NPC Trait`). Legacy `gen: Name -> result` lines are read as `tbl:`.

## Commands

| Command | Description |
|---------|-------------|
| `:Lonelog` | Main action picker |
| `:LonelogOracle [table]` | Roll oracle |
| `:LonelogDiceRoll <notation>` | Roll specific dice |
| `:LonelogRollLine` | Roll current line |
| `:LonelogTags` | Browse tags (with search in native browser) |
| `:LonelogScenes` | Browse scenes |
| `:LonelogSessionSummary` | Show session overview with roll stats |
| `:LonelogExportSummary` | Export summary to markdown file |
| `:LonelogCombatStatus` | Show combat status (requires add-on) |
| `:LonelogSession` / `:LonelogCampaign` | Insert headers |

See `:help lonelog-commands` for the full list (30+ commands).

## Documentation

```vim
:help lonelog
```

Covers all keymaps, notation format, oracle probabilities, tag autocomplete, syntax highlighting, add-on configuration, and session workflow tips.

## Development

The test suite is the project's check command. Each test file is a standalone
Lua script that exits non-zero when it fails, so the whole suite is one command.
It needs a Lua interpreter on PATH that understands Lua 5.2 syntax: the runner
picks the first one that can parse a `goto` chunk, so plain Lua 5.1 is rejected
even when it is installed.

```bash
bash scripts/test.sh              # every suite matching tests/test_*.lua
bash scripts/test.sh tests/test_dice.lua   # one or more suites
```

Relative suite paths are resolved against the project root. The command takes
no options; a suite is a file path. It exits `0` when every selected suite
passed, `1` when a suite failed or a suite file was missing, `2` for an
option-like argument, and `127` when no usable Lua interpreter was found. The
interpreter is checked first, so a host without one reports `127` whatever else
is passed. When the `timeout` command is available, each suite gets 300 seconds
and a suite that exceeds it is reported as a failure; without it the suites run
without a time limit and the runner says so on stderr.

No linter or formatter is configured for this repository: StyLua cannot parse
the modules that use the Lua 5.2 `goto continue` idiom. Formatting is enforced
by review, not by a tool.

Feature work follows the ODD feature document convention: one document per
feature under `odd/tasks/<feature-name>.md`, holding the objective, the scope,
numbered specs, a task checklist with the commit of each task, and a log whose
`L1` is the original request. Longer material — designs, specs, verification
reports — lives in `openspec/`, with the active change under
`openspec/changes/<change>/` and the archived ones under
`openspec/changes/archive/`. Both directories are local to your checkout.

Pushes and pull requests are done by hand; the plugin ships no CI.

## Requirements

- Neovim **0.8+** — requires `vim.ui.input`, `vim.ui.select`, `nvim_open_win`
- (Optional) [telescope.nvim](https://github.com/nvim-telescope/telescope.nvim) for enhanced picker
- Zero external dependencies — pure Lua

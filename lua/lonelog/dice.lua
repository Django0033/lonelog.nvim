local M = {}

-- Roll history: keyed by bufnr -> { result, line, timestamp }[]
local roll_history = {}

-- Seed random number generator with current time
function M.setup()
	math.randomseed(os.time())
end

-- Roll a single die with given number of sides
local function roll_die(sides)
	return math.random(1, sides)
end

--- Return a copy of `list` holding the elements from `first` to `last`.
--- @param list table Array of values
--- @param first number First index (1-based, inclusive)
--- @param last number Last index (1-based, inclusive)
--- @return table New array
local function slice_list(list, first, last)
	local out = {}
	for i = first, last do
		if list[i] == nil then break end
		table.insert(out, list[i])
	end
	return out
end

--- Return a sorted copy of a list of roll entries. Ties keep their roll order.
--- @param list table Array of { value, exploded } entries
--- @param desc? boolean Sort descending when true
--- @return table New sorted array
local function sorted_entries(list, desc)
	local indexed = {}
	for i, entry in ipairs(list) do
		indexed[i] = { entry = entry, index = i }
	end
	table.sort(indexed, function(a, b)
		if a.entry.value == b.entry.value then
			return a.index < b.index
		end
		if desc then
			return a.entry.value > b.entry.value
		end
		return a.entry.value < b.entry.value
	end)
	local out = {}
	for i, item in ipairs(indexed) do
		out[i] = item.entry
	end
	return out
end

--- Return the numeric values of a list of roll entries.
--- @param list table Array of { value, exploded } entries
--- @return table New array of numbers
local function entry_values(list)
	local out = {}
	for i, entry in ipairs(list) do
		out[i] = entry.value
	end
	return out
end

-- Faces of a Fudge die: dF.1 has four blanks, one + and one -;
-- dF.2 has two of each face.
local FATE_FACES = {
	[1] = { "0", "0", "0", "0", "+", "-" },
	[2] = { "-", "-", "0", "0", "+", "+" },
}

-- Keep/drop modifiers, matched in this order after the dice core
local MODIFIER_PATTERNS = {
	{ pattern = "^KH(%d+)", prefix = 2, field = "keep_highest", group = "keep", token = "kh" },
	{ pattern = "^KL(%d+)", prefix = 2, field = "keep_lowest", group = "keep", token = "kl" },
	{ pattern = "^DH(%d+)", prefix = 2, field = "drop_highest", group = "drop", token = "dh" },
	{ pattern = "^DL(%d+)", prefix = 2, field = "drop_lowest", group = "drop", token = "dl" },
	{ pattern = "^K(%d+)", prefix = 1, field = "keep_highest", group = "keep", token = "k" },
	{ pattern = "^D(%d+)", prefix = 1, field = "drop_lowest", group = "drop", token = "d" },
}

-- Comparison operators, matched in this order.
-- `pool` marks the operators that count the dice meeting the target
-- instead of comparing the sum of the dice.
local COMPARE_PATTERNS = {
	{ pattern = "^(>=)(%d+)", operator = ">=", pool = true },
	{ pattern = "^(>>)(%d+)", operator = ">>", pool = true },
	{ pattern = "^(<=)(%d+)", operator = "<=", pool = true },
	{ pattern = "^(>)(%d+)", operator = ">", pool = true },
	{ pattern = "^(<)(%d+)", operator = "<", pool = true },
	{ pattern = "^(VS)(%d+)", operator = "vs", pool = false },
}

-- Constructs outside the supported subset
local UNSUPPORTED_CONSTRUCTS = {
	{ pattern = "^CS", message = "unsupported dice modifier: cs" },
	{ pattern = "^CF", message = "unsupported dice modifier: cf" },
	{ pattern = "^R", message = "unsupported dice modifier: r" },
	{ pattern = "^U", message = "unsupported dice modifier: u" },
	{ pattern = "^S", message = "unsupported dice modifier: s" },
	{ pattern = "^{", message = "unsupported dice construct: grouped expression {...}" },
	{ pattern = "^//", message = "unsupported dice construct: //descriptions" },
	{ pattern = "^MIN", message = "unsupported dice construct: min{n}" },
	{ pattern = "^MAX", message = "unsupported dice construct: max{n}" },
}

--- Consume one token of the notation, updating `p`.
--- @param rest string Remaining (uppercased, whitespace-free) notation
--- @param p table Parse result being filled
--- @param take_compare boolean True when the next token is the compare
---   point of the modifier that was just read
--- @return string|nil Remaining notation, string|nil Error message,
---   boolean True when the next token may be a compare point
local function consume_token(rest, p, take_compare)
	-- keep/drop modifiers
	for _, mod in ipairs(MODIFIER_PATTERNS) do
		local m = rest:match(mod.pattern)
		if m then
			-- The bare "d{n}" shorthand is ambiguous with a second dice
			-- term once a constant modifier has been read.
			if mod.prefix == 1 and mod.field == "drop_lowest" and p.modifier_seen then
				return nil, "unsupported dice construct: multiple dice terms", false
			end
			p[mod.field] = tonumber(m)
			if mod.group == "keep" then
				p.keep_token = mod.token .. m
			else
				p.drop_token = mod.token .. m
			end
			return rest:sub(mod.prefix + #m + 1), nil, false
		end
	end

	-- exploding dice, with an optional compare point of its own
	local m = rest:match("^!=(%d+)")
	if m then
		p.exploding = true
		p.explode_operator = "!="
		p.explode_target = tonumber(m)
		return rest:sub(2 + #m + 1), nil, false
	end
	if rest:match("^!") then
		p.exploding = true
		return rest:sub(2), nil, true
	end

	-- constant modifier
	local sign, digits = rest:match("^([+-])(%d+)")
	if sign then
		p.modifier_seen = true
		p.modifier = p.modifier + (sign == "+" and 1 or -1) * tonumber(digits)
		return rest:sub(1 + #digits + 1), nil, false
	end

	-- comparison operator / pool target
	local op, value, is_pool, canonical
	for _, cmp in ipairs(COMPARE_PATTERNS) do
		op, value = rest:match(cmp.pattern)
		if op then
			is_pool = cmp.pool
			canonical = cmp.operator
			break
		end
	end
	if op then
		if take_compare then
			p.explode_operator = canonical
			p.explode_target = tonumber(value)
		else
			p.operator = canonical
			p.target = tonumber(value)
			p.target_mode = is_pool and "successes" or "sum"
		end
		return rest:sub(#op + #value + 1), nil, false
	end

	-- constructs outside the supported subset
	for _, u in ipairs(UNSUPPORTED_CONSTRUCTS) do
		if rest:match(u.pattern) then
			return nil, u.message, false
		end
	end

	return nil, "unsupported dice notation: " .. rest, false
end

-- Parse dice notation string into components
-- Example: "2d6+3" -> {count=2, sides=6, modifier=3}
-- Returns nil plus an error message when the notation is not supported.
local function parse_notation(notation)
	-- Initialize with all possible options set to 0 or false
	local p = {
		original = notation,
		count = 0,
		sides = 0,
		modifier = 0,
		keep_highest = 0,
		keep_lowest = 0,
		drop_highest = 0,
		drop_lowest = 0,
		keep_token = nil,
		drop_token = nil,
		modifier_seen = false,
		exploding = false,
		explode_operator = nil,
		explode_target = 0,
		target = 0,
		target_mode = nil,
		operator = nil,
		is_fate = false,
		is_percentile = false,
		fate_variant = 2,
		fate_faces = nil,
		recorded_total = nil,
	}

	-- A recorded result is a standalone "=" preceded by whitespace: the
	-- expression that carries a compare point (or that ends with a modifier
	-- accepting one) must be written with a space before it.
	local body, recorded = notation:match("^(.-)%s=%s*(%d+)%s*$")
	if body then
		p.recorded_total = tonumber(recorded)
		notation = body
	end

	notation = notation:gsub("%s+", ""):upper()

	-- Dice core: count (optional, defaults to 1) plus sides
	local count_str, tail = notation:match("^(%d*)(.*)$")
	local count = tonumber(count_str)
	if count == nil then
		count = 1
	end
	if count < 1 then
		return nil, "invalid dice count: " .. p.original
	end
	local rest = tail

	if rest:match("^D%%") then
		-- Percentile die: d% is d100
		p.count = count
		p.sides = 100
		p.is_percentile = true
		rest = rest:sub(3)
	elseif rest:match("^DF") then
		-- Fudge die: dF is dF.2, dF.1 is a die with four blanks, one + and one -
		p.count = count
		p.is_fate = true
		local variant = rest:match("^DF%.(%d)")
		p.fate_variant = tonumber(variant) or 2
		p.fate_faces = slice_list(FATE_FACES[p.fate_variant] or FATE_FACES[2], 1, 6)
		rest = variant and rest:sub(5) or rest:sub(3)
	else
		local sides = rest:match("^D(%d+)")
		if not sides then
			return nil, "invalid dice notation: " .. p.original
		end
		p.count = count
		p.sides = tonumber(sides)
		rest = rest:sub(2 + #sides)
	end

	-- Modifiers and compare points
	local expect_compare = false
	while rest ~= "" do
		local take_compare = expect_compare
		local next_rest, err, next_expect = consume_token(rest, p, take_compare)
		if err then
			return nil, err
		end
		rest = next_rest
		expect_compare = next_expect
	end

	return p
end

--- Return true when a die should explode.
--- @param roll number Result of the die
--- @param sides number Sides of the die
--- @param operator? string Compare point operator of the modifier
--- @param target? number Compare point of the modifier
--- @return boolean
local function should_explode(roll, sides, operator, target)
	if not operator then return roll == sides end
	if operator == ">" then return roll > target end
	if operator == ">=" then return roll >= target end
	if operator == "<" then return roll < target end
	if operator == "<=" then return roll <= target end
	if operator == "!=" then return roll ~= target end
	if operator == "==" then return roll == target end
	return roll == sides
end

-- Roll a single die, handling exploding dice recursively. Returns the chain
-- in roll order, with each exploding die flagged so its display keeps the
-- mark even after sorting.
local function roll_single(sides, exploding, operator, target, depth)
	depth = depth or 0
	local roll = roll_die(sides)
	local entry = { value = roll, exploded = false }
	-- If exploding and rolled max, roll again (max 100 rolls to prevent infinite loops)
	if exploding and depth < 99 and should_explode(roll, sides, operator, target) then
		entry.exploded = true
		local entries = { entry }
		for _, child in ipairs(roll_single(sides, exploding, operator, target, depth + 1)) do
			table.insert(entries, child)
		end
		return entries
	end
	return { entry }
end

--- Apply the keep/drop modifiers to the rolled dice.
--- Without keep/drop the roll order is preserved; with keep/drop the kept
--- dice are returned sorted ascending.
--- @param all_rolls table All rolled entry tables
--- @param p table Parse result
--- @return table Kept entries, table Dropped entries
local function apply_keep_drop(all_rolls, p)
	local has_modifier = p.keep_highest > 0 or p.keep_lowest > 0
		or p.drop_lowest > 0 or p.drop_highest > 0
	if not has_modifier then
		return all_rolls, {}
	end

	local kept = all_rolls
	local dropped = {}

	if p.keep_highest > 0 then
		local sorted = sorted_entries(all_rolls, true)
		kept = slice_list(sorted, 1, p.keep_highest)
		dropped = slice_list(sorted, p.keep_highest + 1, #sorted)
	elseif p.keep_lowest > 0 then
		local sorted = sorted_entries(all_rolls, false)
		kept = slice_list(sorted, 1, p.keep_lowest)
		dropped = slice_list(sorted, p.keep_lowest + 1, #sorted)
	end

	if p.drop_lowest > 0 and #kept > 0 then
		local sorted = sorted_entries(kept, false)
		local n = math.min(p.drop_lowest, #kept)
		dropped = slice_list(sorted, 1, n)
		kept = slice_list(sorted, n + 1, #sorted)
	end

	if p.drop_highest > 0 and #kept > 0 then
		local sorted = sorted_entries(kept, false)
		local n = math.min(p.drop_highest, #kept)
		dropped = slice_list(sorted, #sorted - n + 1, #sorted)
		kept = slice_list(sorted, 1, #sorted - n)
	end

	return sorted_entries(kept, false), dropped
end

--- Count the dice that meet a pool target.
--- @param dice table Rolled dice
--- @param operator string Compare point operator
--- @param target number Compare point
--- @return number
local function count_successes(dice, operator, target)
	local count = 0
	for _, r in ipairs(dice) do
		local meets
		if operator == ">" then
			meets = r > target
		elseif operator == ">=" or operator == ">>" then
			meets = r >= target
		elseif operator == "<" then
			meets = r < target
		elseif operator == "<=" then
			meets = r <= target
		elseif operator == "!=" then
			meets = r ~= target
		else
			meets = r >= target
		end
		if meets then count = count + 1 end
	end
	return count
end

-- Calculate the total of a roll
local function calc_total(kept, modifier, target, target_mode, operator)
	if target_mode == "successes" then
		return count_successes(kept, operator, target)
	end
	local total = 0
	for _, r in ipairs(kept) do
		total = total + r
	end
	return total + modifier
end

--- Build the notation part of the display string.
--- @param p table Parse result
--- @return string
local function notation_string(p)
	local s
	if p.is_fate then
		s = p.count .. "df"
		if p.fate_variant ~= 2 then
			s = s .. "." .. p.fate_variant
		end
	else
		s = p.count .. "d" .. p.sides
	end
	if p.exploding then
		s = s .. "!"
	end
	if p.keep_token then
		s = s .. p.keep_token
	end
	if p.drop_token then
		s = s .. p.drop_token
	end
	if p.modifier ~= 0 then
		s = s .. (p.modifier > 0 and "+" or "") .. p.modifier
	end
	if p.target_mode then
		s = s .. " " .. p.operator .. " " .. p.target
	end
	return s
end

--- Build the display string: notation, breakdown, then the total.
--- The verdict belongs to the core layer, so no Success/Fail is emitted here.
--- @param p table Parse result
--- @param kept table Dice counted in the total
--- @param total number Total of the roll
--- @return string
--- Format one entry of a roll breakdown. A roll entry marks the dice that
--- exploded with a trailing "!"; plain values (Fate faces) print as-is.
--- @param entry table|string|number
--- @return string
local function format_entry(entry)
	if type(entry) == "table" then
		local text = tostring(entry.value)
		if entry.exploded then
			text = text .. "!"
		end
		return text
	end
	return tostring(entry)
end

local function build_display(p, kept, total)
	local display = notation_string(p)
	if #kept > 0 then
		local parts = {}
		for i, entry in ipairs(kept) do
			parts[i] = format_entry(entry)
		end
		display = display .. "[" .. table.concat(parts, ", ") .. "]"
	end
	return display .. " = " .. tostring(total)
end

-- Main dice rolling function
-- Parses notation, rolls dice, and returns result object
function M.roll(notation)
	if type(notation) ~= "string" then
		return nil, "Notation must be a string"
	end
	local parsed, err = parse_notation(notation)
	if not parsed then
		return nil, err or ("Invalid dice notation: " .. notation)
	end
	local cfg = require("lonelog.config").get()
	if parsed.count > cfg.dice.max_dice then
		return nil, "Too many dice (max: " .. cfg.dice.max_dice .. ")"
	end
	if not parsed.is_fate and parsed.sides > cfg.dice.max_sides then
		return nil, "Too many sides (max: " .. cfg.dice.max_sides .. ")"
	end

	-- A recorded result does not freeze the roll: the expression is rolled
	-- again and the number written before is kept as metadata.

	-- Handle Fate dice (4df)
	if parsed.is_fate then
		local faces = parsed.fate_faces
		local fate_rolls = {}
		local fate_total = 0
		for i = 1, parsed.count do
			local r = faces[math.random(1, #faces)]
			table.insert(fate_rolls, r)
			if r == "+" then
				fate_total = fate_total + 1
			elseif r == "-" then
				fate_total = fate_total - 1
			end
		end
		fate_total = fate_total + parsed.modifier
		return {
			original = notation,
			count = parsed.count,
			sides = 0,
			rolls = fate_rolls,
			all_rolls = fate_rolls,
			kept = fate_rolls,
			dropped = {},
			modifier = parsed.modifier,
			target = parsed.target,
			target_mode = parsed.target_mode,
			exploding = parsed.exploding,
			explode_operator = parsed.explode_operator,
			explode_target = parsed.explode_target,
			operator = parsed.operator,
			is_fate = true,
			is_percentile = parsed.is_percentile,
			fate_faces = parsed.fate_faces,
			recorded_total = parsed.recorded_total,
			total = fate_total,
			display = build_display(parsed, fate_rolls, fate_total),
		}
	end

	-- Roll all dice (each die may produce multiple rolls if exploding)
	local all_entries = {}
	for i = 1, parsed.count do
		for _, entry in ipairs(roll_single(parsed.sides, parsed.exploding, parsed.explode_operator, parsed.explode_target)) do
			table.insert(all_entries, entry)
		end
	end

	-- Apply the keep/drop modifiers: only the kept dice are counted
	local kept_entries, dropped_entries = apply_keep_drop(all_entries, parsed)
	local kept = entry_values(kept_entries)
	local dropped = entry_values(dropped_entries)
	local all_rolls = entry_values(all_entries)

	local total = calc_total(kept, parsed.modifier, parsed.target, parsed.target_mode, parsed.operator)
	local display = build_display(parsed, kept_entries, total)
	return {
		original = notation,
		count = parsed.count,
		sides = parsed.sides,
		rolls = kept,
		all_rolls = all_rolls,
		kept = kept,
		dropped = dropped,
		modifier = parsed.modifier,
		target = parsed.target,
		target_mode = parsed.target_mode,
		exploding = parsed.exploding,
		explode_operator = parsed.explode_operator,
		explode_target = parsed.explode_target,
		operator = parsed.operator,
		is_fate = false,
		is_percentile = parsed.is_percentile,
		fate_faces = parsed.fate_faces,
		recorded_total = parsed.recorded_total,
		total = total,
		display = display,
	}
end

-- History accessors

--- Get roll history for a buffer.
---@param bufnr? number Buffer number (defaults to 0 for current buffer)
---@return table[] Array of { result, line, bufnr } entries
function M.get_history(bufnr)
	bufnr = bufnr or 0
	return roll_history[bufnr] or {}
end

--- Clear roll history for a buffer.
---@param bufnr? number Buffer number (defaults to 0 for current buffer)
function M.clear_history(bufnr)
	bufnr = bufnr or 0
	roll_history[bufnr] = {}
end

--- Add a roll result to history.
---@param bufnr number Buffer number
---@param result table Roll result from M.roll()
---@param line number Line number where roll was triggered
function M.add_to_history(bufnr, result, line)
	if not roll_history[bufnr] then
		roll_history[bufnr] = {}
	end
	table.insert(roll_history[bufnr], {
		result = result,
		line = line,
		bufnr = bufnr,
	})
end

return M

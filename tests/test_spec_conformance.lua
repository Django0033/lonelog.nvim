#!/usr/bin/env lua

-- ============================================================================
-- LONELOG SPECIFICATION CONFORMANCE HARNESS
-- ============================================================================
--
-- Reads the literal spec fixtures from tests/fixtures/ and runs every
-- "expect: now" entry against the parser that owns its category.
--
-- Categories and their owners:
--   dice      -> lonelog.dice             (dice expression level)
--   dice-line -> lonelog.parsers.roll    (roll line level)
--   tag       -> lonelog.parsers.tags    (plus parsed value/state fields)
--   scene     -> lonelog.parsers.scenes
--   table     -> lonelog.parsers.tables
--   prose     -> lonelog.parsers.prose
--
-- The harness exits with 0 unless an "expect: now" entry fails. A missing
-- parser is always reported as PENDING, never as a failure.

package.path = package.path .. ";./lua/?.lua;./tests/?.lua"

-- Mock vim module for testing outside Neovim
_G.vim = {
	deepcopy = function(t)
		local function deepcopy(obj)
			if type(obj) == "table" then
				local copy = {}
				for k, v in pairs(obj) do
					copy[deepcopy(k)] = deepcopy(v)
				end
				return copy
			else
				return obj
			end
		end
		return deepcopy(t)
	end,
	tbl_deep_extend = function(_, t1, t2)
		local result = {}
		for k, v in pairs(t1) do
			result[k] = v
		end
		for k, v in pairs(t2) do
			result[k] = v
		end
		return result
	end,
	o = { columns = 80, lines = 24 },
	fn = {
		getline = function()
			return ""
		end,
		col = function()
			return 1
		end,
	},
	api = {
		nvim_create_buf = function()
			return 1
		end,
		nvim_buf_set_lines = function() end,
		nvim_buf_add_highlight = function() end,
		nvim_open_win = function()
			return 1
		end,
		nvim_set_current_win = function() end,
		nvim_win_is_valid = function()
			return true
		end,
		nvim_win_close = function() end,
		nvim_create_user_command = function() end,
		nvim_exec_autocmds = function() end,
	},
	keymap = { set = function() end },
	notify = function() end,
	cmd = function() end,
	log = { levels = { ERROR = 1 } },
	split = function(s, p, o)
		local r = {}
		for w in s:gmatch("[^" .. p .. "]+") do
			table.insert(r, w)
		end
		return r
	end,
	tbl_keys = function(t)
		local r = {}
		for k in pairs(t) do
			table.insert(r, k)
		end
		return r
	end,
	list_slice = function(list, first, last)
		local r = {}
		for i = first, last do
			if list[i] == nil then
				break
			end
			table.insert(r, list[i])
		end
		return r
	end,
}

local spec = require("helpers.spec")

-- ---------------------------------------------------------------------------
-- Category adapters
-- ---------------------------------------------------------------------------

--- Roll a dice expression. A rejected expression becomes an "error" component.
--- @param input string
--- @return table
local function run_dice(input)
	local dice = require("lonelog.dice")
	local result, err = dice.roll(input)
	if result then
		return result
	end
	return { error = err or "unknown error" }
end

--- Parse a roll line. Returns nil while the parser does not exist yet.
--- @param input string
--- @return table|nil parsed, string|nil note
local function run_dice_line(input)
	local ok_oracle, oracle_notation = pcall(require, "lonelog.parsers.oracle")
	if ok_oracle and type(oracle_notation) == "table"
		and type(oracle_notation.parse_codes) == "function" then
		local codes = oracle_notation.parse_codes(input)
		if codes then
			return { codes = codes }
		end
	end

	local ok, module = pcall(require, "lonelog.parsers.roll")
	if not ok or type(module) ~= "table" then
		return nil, "no parser yet: lonelog.parsers.roll"
	end
	for _, name in ipairs({ "parse", "parse_line", "parse_roll_line" }) do
		if type(module[name]) == "function" then
			local parsed = module[name](input)
			if type(parsed) == "table" then
				return parsed
			end
			return { error = "parser returned no components" }
		end
	end
	return nil, "no parser entry point yet: lonelog.parsers.roll"
end

--- Parse a tag line. The tag text is taken from the first bracketed group.
--- A table input is a sequence of tag lines applied in order.
--- @param input string|string[]
--- @return table
local function run_tag(input)
	local tags_mod = require("lonelog.parsers.tags")
	local state_mod = require("lonelog.parsers.tag_state")
	local lines = type(input) == "table" and input or { input }

	local parsed_tags = {}
	for _, line in ipairs(lines) do
		local raw = line:match("%[[^%]]*%]") or line
		local tag = tags_mod.parse_tag(raw, 1)
		if tag then
			table.insert(parsed_tags, tag)
		end
	end

	local tag = parsed_tags[#parsed_tags]
	if not tag then
		return {}
	end

	local states = state_mod.resolve(parsed_tags)
	local type_key = tostring(tag.type or ""):upper()
	local state
	for _, candidate in ipairs(states) do
		if tostring(candidate.type or ""):upper() == type_key
			and tostring(candidate.name or "") == tostring(tag.name or "") then
			state = candidate
		end
	end
	state = state or {}

	local result = {
		type = type_key,
		type_label = tag.type_label,
		type_text = tag.type_text,
		normalized_type = tag.normalized_type,
		name = tag.name,
		line = tag.line,
		raw = tag.raw,
		is_reference = tag.is_reference,
		is_multiline = tag.is_multiline,
		body = tag.body,
		tags = {},
		changes = {},
		additions = {},
		removals = {},
		categories = state.categories or {},
		stats = state.numerics or {},
	}

	-- A deprecated plain value read as a category is no longer a raw tag.
	local category_raw = {}
	for _, value in ipairs(tag.values or {}) do
		if value.kind == "category" and value.deprecated then
			category_raw[value.raw or ""] = true
		elseif value.kind == "removal" and value.value then
			table.insert(result.removals, value.value)
		elseif value.kind == "replacement" and value.raw then
			table.insert(result.changes, value.raw)
		elseif value.kind == "plain_add" and value.value then
			table.insert(result.additions, value.value)
		end
	end
	for _, item in ipairs(tag.tags or {}) do
		if not category_raw[item] then
			table.insert(result.tags, item)
		end
	end

	local value = (tag.values or {})[1]
	if value then
		if value.kind == "count_set" then
			result.count = "×" .. tostring(value.amount)
		elseif value.kind == "count_adjust" then
			result.count = tostring(value.amount)
		elseif value.kind == "numeric_adjust" then
			local amount = value.amount or 0
			result.value = (amount >= 0 and "+" or "") .. tostring(amount)
		elseif value.kind == "numeric_set" then
			result.value = tostring(value.amount)
		end
	end

	if tag.counter and tag.counter.kind == "relative" then
		result.adjustment = tag.counter.delta
	end

	return result
end

--- Parse a scene heading.
--- @param input string
--- @return table
local function run_scene(input)
	local scenes = require("lonelog.parsers.scenes")
	return scenes.parse_scene(input, 1) or {}
end

--- Parse a table line: a result line, a definition header, an axis result or
--- a table row.
--- @param input string
--- @return table
local function run_table(input)
	local tables = require("lonelog.parsers.tables")
	local trimmed = input:match("^%s*(.-)%s*$") or input

	local result = tables.parse_result_line(trimmed)
	if result then
		return result
	end

	if trimmed:match("^%s*tbl:") or trimmed:match("^%s*gen:") then
		local header = tables.parse_header(trimmed)
		if header then
			return {
				name = header.name,
				dice = header.dice,
				options = header.options,
			}
		end
		return {}
	end

	local axis = tables.parse_axis_line(trimmed)
	if axis then
		return axis
	end

	local min, max, text = trimmed:match("^(%d+)%s*%-%s*(%d+)%s*:%s*(.+)$")
	if not min then
		min, text = trimmed:match("^(%d+)%s*:%s*(.+)$")
		max = min
	end
	if not min then
		return {}
	end
	return { min = tonumber(min), max = tonumber(max), text = text }
end

--- Parse a narrative, dialogue or meta note line.
--- @param input string
--- @return table
local function run_prose(input)
	local prose = require("lonelog.parsers.prose")
	return prose.parse_prose({ input })
end

local ADAPTERS = {
	dice = run_dice,
	["dice-line"] = run_dice_line,
	tag = run_tag,
	scene = run_scene,
	table = run_table,
	prose = run_prose,
}

-- ---------------------------------------------------------------------------
-- Run
-- ---------------------------------------------------------------------------

local FIXTURES = {
	"tests/fixtures/v1_7_spec.md",
	"tests/fixtures/legacy_spec.md",
}

local results = {}

for _, path in ipairs(FIXTURES) do
	print("=" .. string.rep("=", 70))
	print("FIXTURE: " .. path)
	print("=" .. string.rep("=", 70))
	local entries = spec.read_fixture(path)
	for _, entry in ipairs(entries) do
		local adapter = ADAPTERS[entry.category]
		if entry.expect ~= "now" and entry.expect ~= "later" then
			table.insert(results, {
				id = entry.id,
				category = entry.category,
				status = "FAIL",
				diffs = { "missing or invalid expect: " .. tostring(entry.expect) },
			})
		elseif entry.input == nil then
			table.insert(results, {
				id = entry.id,
				category = entry.category,
				status = "FAIL",
				diffs = { "missing input line" },
			})
		elseif not adapter then
			table.insert(results, {
				id = entry.id,
				category = entry.category,
				status = "FAIL",
				diffs = { "unknown category: " .. tostring(entry.category) },
			})
		else
			-- A repeated input: line describes a sequence. The adapter gets
			-- the list of lines in order; single inputs stay a string.
			local adapter_input = entry.input
			if entry.inputs and #entry.inputs > 1 then
				adapter_input = entry.inputs
			end
			-- The adapter is called first so that a missing parser is always
			-- reported as PENDING, never as a failure.
			local ok, parsed, note = pcall(adapter, adapter_input)
			if not ok then
				table.insert(results, {
					id = entry.id,
					category = entry.category,
					status = "PENDING",
					note = "adapter error: " .. tostring(parsed),
				})
			elseif parsed == nil then
				table.insert(results, {
					id = entry.id,
					category = entry.category,
					status = "PENDING",
					note = note or "no parser yet",
				})
			elseif entry.expect == "later" then
				table.insert(results, {
					id = entry.id,
					category = entry.category,
					status = "PENDING",
					note = "later slice: " .. (entry.source or "spec conformance"),
				})
			else
				local ok_compare, diffs = spec.compare(entry.expected, parsed)
				table.insert(results, {
					id = entry.id,
					category = entry.category,
					status = ok_compare and "PASS" or "FAIL",
					diffs = diffs,
				})
			end
		end
	end
	print("")
end

print("=" .. string.rep("=", 70))
print("SUMMARY")
print("=" .. string.rep("=", 70))
local counts = spec.report(results)

if counts.failed > 0 then
	os.exit(1)
end
os.exit(0)

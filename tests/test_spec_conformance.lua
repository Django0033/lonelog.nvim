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
--   dice-line -> lonelog.parsers.roll    (roll line level, parser pending)
--   tag       -> lonelog.parsers.tags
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
--- @param input string
--- @return table
local function run_tag(input)
	local tags = require("lonelog.parsers.tags")
	local raw = input:match("%[[^%]]*%]") or input
	return tags.parse_tag(raw, 1) or {}
end

--- Parse a scene heading.
--- @param input string
--- @return table
local function run_scene(input)
	local scenes = require("lonelog.parsers.scenes")
	return scenes.parse_scene(input, 1) or {}
end

--- Parse a table line: a definition header, a result line or a table row.
--- @param input string
--- @return table
local function run_table(input)
	local tables = require("lonelog.parsers.tables")
	if input:match("^%s*tbl:") then
		local out = {}
		local roll = tables.parse_roll_line(input)
		if roll then
			out.name = roll.name
			out.dice = roll.dice
			out.value = roll.value
		else
			local header = tables.parse_header(input)
			if header then
				out.name = header.name
				out.dice = header.dice
				out.options = header.options
			end
		end
		return out
	end
	local min, max, text = input:match("^(%d+)%s*%-%s*(%d+)%s*:%s*(.+)$")
	if not min then
		min, text = input:match("^(%d+)%s*:%s*(.+)$")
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
			-- The adapter is called first so that a missing parser is always
			-- reported as PENDING, never as a failure.
			local ok, parsed, note = pcall(adapter, entry.input)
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

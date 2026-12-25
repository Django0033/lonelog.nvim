#!/usr/bin/env lua
-- Test script for the tag completion (lua/lonelog/completion.lua).
--
-- The completion offers the names of an element in the name position and the
-- values already known for that element in the value position.

package.path = package.path .. ";./lua/?.lua"

-- ---------------------------------------------------------------------------
-- Mock the Neovim API the completion uses
-- ---------------------------------------------------------------------------

local _lines = {}
local _cursor = { 1, 0 }
local _tick = 0
local _completed = nil

_G.vim = {
	api = {
		nvim_get_current_buf = function()
			return 1
		end,
		nvim_buf_get_changedtick = function()
			return _tick
		end,
		nvim_buf_get_lines = function(bufnr, start, ending, strict)
			if ending == nil or ending == -1 then
				return _lines
			end
			local out = {}
			for index = start + 1, ending do
				table.insert(out, _lines[index] or "")
			end
			return out
		end,
		nvim_win_get_cursor = function()
			return _cursor
		end,
	},
	fn = {
		complete = function(startcol, items)
			_completed = { startcol = startcol, items = items }
		end,
		pumvisible = function()
			return 0
		end,
	},
}

local completion = require("lonelog.completion")

local passed, failed = 0, 0

local function check(name, fn)
	local ok, msg = pcall(fn)
	if ok then
		print(string.format("PASS [%s]", name))
		passed = passed + 1
	else
		print(string.format("FAIL [%s] %s", name, tostring(msg)))
		failed = failed + 1
	end
end

-- Put the buffer in a known state and run the completion.
local function complete(lines, row, col)
	_lines = lines
	_cursor = { row, col }
	_tick = _tick + 1
	_completed = nil
	completion.complete_tag()
	return _completed
end

-- The words the completion offers.
local function words(items)
	local list = {}
	for _, item in ipairs(items or {}) do
		table.insert(list, item.word)
	end
	return list
end

local function offers(items, word)
	for _, offered in ipairs(words(items)) do
		if offered == word then
			return true
		end
	end
	return false
end

print("=== Completion: the values of the element being written ===")
print()

check("the plain values of the element are offered", function()
	local result = complete({ "[N:Jonah|friendly|injured]", "[N:Jonah|" }, 2, 10)
	if not result then
		error("the completion offered nothing", 0)
	end
	if not offers(result.items, "friendly") then
		error("the completion did not offer friendly", 0)
	end
	if not offers(result.items, "injured") then
		error("the completion did not offer injured", 0)
	end
end)

check("the categories of the element are offered", function()
	local result = complete({ "[N:Guardia|status:alert]", "[N:Guardia|" }, 2, 12)
	if not result then
		error("the completion offered nothing", 0)
	end
	if not offers(result.items, "status") then
		error("the completion did not offer the category status", 0)
	end
	if not offers(result.items, "alert") then
		error("the completion did not offer the member alert", 0)
	end
end)

check("the numeric fields of the element are offered", function()
	local result = complete({ "[PC:Alex|HP 8]", "[PC:Alex|" }, 2, 9)
	if not result then
		error("the completion offered nothing", 0)
	end
	if not offers(result.items, "HP") then
		error("the completion did not offer the field HP", 0)
	end
end)

print()
print("=== Completion: the name position ===")
print()

check("the name position still completes names", function()
	local result = complete({ "[N:Jonah|friendly]", "[N:" }, 2, 3)
	if not result then
		error("the completion offered nothing", 0)
	end
	if not offers(result.items, "Jonah") then
		error("the completion did not offer Jonah", 0)
	end
	if offers(result.items, "friendly") then
		error("the name position offered a value", 0)
	end
end)

print()
print(string.format("RESULTS: %d passed, %d failed", passed, failed))

if failed > 0 then
	os.exit(1)
end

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
local _pumvisible = 0
local _complete_calls = 0
local _buf_keymaps = {}

local function key_token(key)
	if key == "<C-n>" or key == "<C-N>" then
		return "\14"
	end
	if key == "<C-p>" or key == "<C-P>" then
		return "\16"
	end
	return key
end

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
		nvim_replace_termcodes = function(str)
			return key_token(str)
		end,
		nvim_buf_get_keymap = function(bufnr, mode)
			local out = {}
			for _, mapping in pairs(_buf_keymaps) do
				if mapping.buffer == bufnr and mapping.mode == mode then
					table.insert(out, mapping)
				end
			end
			return out
		end,
		nvim_buf_set_keymap = function(bufnr, mode, lhs, rhs, opts)
			opts = opts or {}
			_buf_keymaps[mode .. ":" .. key_token(lhs)] = {
				buffer = bufnr,
				mode = mode,
				lhs = lhs,
				rhs = rhs or "",
				callback = opts.callback,
				expr = opts.expr and 1 or 0,
				noremap = opts.noremap and 1 or 0,
				silent = opts.silent and 1 or 0,
				nowait = opts.nowait and 1 or 0,
				desc = opts.desc,
			}
		end,
		nvim_buf_del_keymap = function(bufnr, mode, lhs)
			local token = mode .. ":" .. key_token(lhs)
			if not _buf_keymaps[token] then
				error("no such mapping: " .. tostring(lhs))
			end
			_buf_keymaps[token] = nil
		end,
	},
	fn = {
		complete = function(startcol, items)
			_complete_calls = _complete_calls + 1
			_completed = { startcol = startcol, items = items }
		end,
		pumvisible = function()
			return _pumvisible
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

-- Simulate a TextChangedI autocmd firing while the completion menu may be open.
local function fallback(lines, row, col, pum)
	_lines = lines
	_cursor = { row, col }
	_tick = _tick + 1
	_pumvisible = pum or 0
	_completed = nil
	completion.try_complete()
	_pumvisible = 0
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

check("the name suggestion shows the element state across every occurrence", function()
	local result = complete({
		"[N:Jonah|friendly|wounded]",
		"[N:Jonah|+hostile]",
		"[N:Jonah|status:alert]",
		"[N:",
	}, 4, 3)
	if not result then
		error("the completion offered nothing", 0)
	end
	local menu
	for _, item in ipairs(result.items) do
		if item.word == "Jonah" then
			menu = item.menu
		end
	end
	if menu ~= "friendly, wounded, hostile, status: alert" then
		error("unexpected Jonah menu: " .. tostring(menu), 0)
	end
end)

print()
print("=== Completion: menu navigation and fallback ===")
print()

check("a visible completion menu is not re-completed", function()
	local first = complete({ "[N:Jonah|friendly|injured]", "[N:Jonah|" }, 2, 9)
	if not first then
		error("the initial completion offered nothing", 0)
	end
	local calls = _complete_calls
	fallback({ "[N:Jonah|friendly|injured]", "[N:Jonah|" }, 2, 9, 1)
	if _complete_calls ~= calls then
		error("the fallback re-completed while the menu was visible", 0)
	end
end)

check("an accepted completion is not reopened by the fallback", function()
	local first = complete({ "[N:Jonah|friendly|injured]", "[N:Jonah|" }, 2, 9)
	if not first then
		error("the initial completion offered nothing", 0)
	end
	local calls = _complete_calls
	local result = fallback({ "[N:Jonah|friendly|injured]", "[N:Jonah|friendly" }, 2, 17, 0)
	if _complete_calls ~= calls then
		error("the fallback reopened the menu the user just accepted", 0)
	end
	if result then
		error("the fallback offered a new menu", 0)
	end
end)

check("repeated fallback events keep the accepted menu closed", function()
	complete({ "[N:Jonah|friendly|injured]", "[N:Jonah|" }, 2, 9)
	local calls = _complete_calls
	fallback({ "[N:Jonah|friendly|injured]", "[N:Jonah|friendly" }, 2, 17, 0)
	fallback({ "[N:Jonah|friendly|injured]", "[N:Jonah|friendly" }, 2, 17, 0)
	if _complete_calls ~= calls then
		error("a repeated fallback event reopened the menu", 0)
	end
end)

check("a new edit after acceptance triggers completion again", function()
	complete({ "[N:Jonah|friendly|injured]", "[N:Jonah|" }, 2, 9)
	fallback({ "[N:Jonah|friendly|injured]", "[N:Jonah|friendly" }, 2, 17, 0)
	local calls = _complete_calls
	local result = fallback({ "[N:Jonah|friendly|injured]", "[N:Jonah|" }, 2, 9, 0)
	if _complete_calls == calls then
		error("a new edit did not trigger completion again", 0)
	end
	if not result then
		error("the new edit offered nothing", 0)
	end
end)

check("manual completion still works after a closed menu", function()
	complete({ "[N:Jonah|friendly|injured]", "[N:Jonah|" }, 2, 9)
	fallback({ "[N:Jonah|friendly|injured]", "[N:Jonah|friendly" }, 2, 17, 0)
	local calls = _complete_calls
	complete({ "[N:Jonah|friendly|injured]", "[N:Jonah|" }, 2, 9)
	if _complete_calls == calls then
		error("the manual completion did not run", 0)
	end
end)

print()
print("=== Completion: menu navigation keymaps ===")
print()

check("the open menu makes <C-n> and <C-p> navigate despite preset mappings", function()
	completion.complete_done()
	_buf_keymaps = {}
	local blink_next = function() return nil end
	local blink_prev = function() return nil end
	vim.api.nvim_buf_set_keymap(1, "i", "<C-n>", "", {
		callback = blink_next, expr = true, noremap = true, silent = true,
		desc = "blink.cmp: Select Next",
	})
	vim.api.nvim_buf_set_keymap(1, "i", "<C-p>", "", {
		callback = blink_prev, expr = true, noremap = true, silent = true,
		desc = "blink.cmp: Select Prev",
	})
	local result = complete({ "[N:Jonah|friendly]", "[N:" }, 2, 3)
	if not result then
		error("the completion offered nothing", 0)
	end
	local next_map = _buf_keymaps["i:\14"]
	local prev_map = _buf_keymaps["i:\16"]
	if not next_map or not next_map.callback then
		error("no <C-n> mapping was installed for the open menu", 0)
	end
	if next_map.callback() ~= "\14" then
		error("<C-n> did not pass the native key through", 0)
	end
	if not prev_map or prev_map.callback() ~= "\16" then
		error("<C-p> did not pass the native key through", 0)
	end
	completion.complete_done()
	if _buf_keymaps["i:\14"].callback ~= blink_next then
		error("the previous <C-n> mapping was not restored", 0)
	end
	if _buf_keymaps["i:\16"].callback ~= blink_prev then
		error("the previous <C-p> mapping was not restored", 0)
	end
end)

check("temporary navigation mappings are removed when there was none before", function()
	completion.complete_done()
	_buf_keymaps = {}
	local result = complete({ "[N:Jonah|friendly]", "[N:" }, 2, 3)
	if not result then
		error("the completion offered nothing", 0)
	end
	if not _buf_keymaps["i:\14"] or not _buf_keymaps["i:\16"] then
		error("the navigation mappings were not installed", 0)
	end
	completion.complete_done()
	if _buf_keymaps["i:\14"] or _buf_keymaps["i:\16"] then
		error("the temporary navigation mappings were not removed", 0)
	end
end)

print()
print(string.format("RESULTS: %d passed, %d failed", passed, failed))

if failed > 0 then
	os.exit(1)
end

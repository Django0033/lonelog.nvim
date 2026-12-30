#!/usr/bin/env lua

package.path = package.path .. ";./lua/?.lua"
local M = require("lonelog.addons.dungeon.room_state")

local passed, failed = 0, 0

print("Testing room state functions:")
print("==============================")

local function check(name, got, expected)
	if got == expected then
		print("PASS " .. name)
		passed = passed + 1
	else
		local g = type(got) == "table" and "table" or tostring(got)
		local e = type(expected) == "table" and "table" or tostring(expected)
		print(string.format("FAIL %s: got %s, expected %s", name, g, e))
		failed = failed + 1
	end
end

local function check_table(name, got, expected)
	local ok = type(got) == "table" and type(expected) == "table" and #got == #expected
	if ok then
		for i = 1, #got do
			if got[i] ~= expected[i] then
				ok = false
				break
			end
		end
	end
	if ok then
		print("PASS " .. name)
		passed = passed + 1
	else
		print("FAIL " .. name)
		failed = failed + 1
	end
end

-- ============================================================
-- parse_states
-- ============================================================

do
	local states = M.parse_states("[R:3|cleared,looted|almacen]")
	check_table("parse: two states", states, { "cleared", "looted" })
end

do
	local states = M.parse_states("[R:1|active]")
	check_table("parse: single state", states, { "active" })
end

do
	local states = M.parse_states("[R:4||barracks]")
	check_table("parse: empty state defaults to unexplored", states, { "unexplored" })
end

do
	local states = M.parse_states("[R:5]")
	check_table("parse: no pipe after ID defaults to unexplored", states, { "unexplored" })
end

do
	local states = M.parse_states("[R:2|cleared,looted,locked,trapped|cavern]")
	check_table("parse: four states", states, { "cleared", "looted", "locked", "trapped" })
end

do
	local states = M.parse_states("[R:3|cleared,looted|almacen|exits N:R1]")
	check_table("parse: with exits field", states, { "cleared", "looted" })
end

-- ============================================================
-- build_tag
-- ============================================================

do
	local tag = M.build_tag("[R:3|cleared,looted|almacen]", { "active" })
	check("build: single state", tag, "[R:3|active|almacen]")
end

do
	local tag = M.build_tag("[R:3|cleared|almacen]", { "cleared", "looted" })
	check("build: add state", tag, "[R:3|cleared,looted|almacen]")
end

do
	local tag = M.build_tag("[R:3|cleared,looted|almacen|exits N:R1]", { "trapped", "locked" })
	check("build: preserves exits", tag, "[R:3|trapped,locked|almacen|exits N:R1]")
end

do
	local tag = M.build_tag("[R:1|cleared]", {})
	check("build: empty states defaults to unexplored", tag, "[R:1|unexplored]")
end

do
	local tag = M.build_tag("[R:1|cleared|looted|room]", {})
	check("build: empty states with extra pipes", tag, "[R:1|unexplored|looted|room]")
end

do
	local tag = M.build_tag("[R:3|unexplored|entrance]", { "cleared", "looted", "safe" })
	check("build: three states", tag, "[R:3|cleared,looted,safe|entrance]")
end

-- ============================================================
-- edit_room_state picker routing
-- ============================================================

do
	local old_vim, old_ui = _G.vim, package.loaded["lonelog.ui"]
	local pick_args, written
	local lines = { "[R:1|active|entry]" }
	package.loaded["lonelog.ui"] = { pick = function(args) pick_args = args end }
	_G.vim = {
		api = {
			nvim_get_current_buf = function() return 1 end,
			nvim_win_get_cursor = function() return { 1, 0 } end,
			nvim_buf_get_lines = function(_, first, last)
				if last == -1 then return lines end
				return { lines[first + 1] }
			end,
			nvim_buf_set_lines = function(_, _, _, _, replacement)
				written = replacement[1]
			end,
		},
		notify = function() end,
		log = { levels = { INFO = 1, WARN = 2 } },
	}
	M.edit_room_state()
	check("state: routes through ui.pick", pick_args ~= nil, true)
	check("state: title", pick_args.title, "Toggle room state")
	check("state: all options", #pick_args.items, 8)
	local cleared
	for _, item in ipairs(pick_args.items) do
		if item.state == "cleared" then cleared = item end
	end
	pick_args.on_select(cleared)
	check("state: toggled tag written", written, "[R:1|active,cleared|entry]")
	_G.vim = old_vim
	package.loaded["lonelog.ui"] = old_ui
end


-- ============================================================
-- v1.2 status: category
-- ============================================================

do
	local states = M.parse_states("[R:3|status:cleared, looted|almacen]")
	check_table("v1.2 parse: status category", states, { "cleared", "looted" })
end

do
	local states = M.parse_states("[R:8|level:2|status:active|sala|exits:N R2]")
	check_table("v1.2 parse: status with reordered fields", states, { "active" })
end

do
	local states = M.parse_states("[R:3|status:+looted|almacen]")
	check_table("v1.2 parse: additive status", states, { "looted" })
end

do
	local tag = M.build_tag("[R:3|status:cleared, looted|almacen|exits:N R2]", { "active" })
	check("v1.2 build: keeps status category and other fields", tag,
		"[R:3|status:active|almacen|exits:N R2]")
end

do
	local tag = M.build_tag("[R:3|status:active|almacen]", { "cleared", "looted" })
	check("v1.2 build: multiple states", tag,
		"[R:3|status:cleared, looted|almacen]")
end

do
	local tag = M.build_tag("[R:8|level:2|status:active|sala]", { "cleared" })
	check("v1.2 build: preserves field order", tag,
		"[R:8|level:2|status:cleared|sala]")
end

do
	local old_vim, old_ui = _G.vim, package.loaded["lonelog.ui"]
	local pick_args, written
	local lines = { "[R:1|status:active|entry|exits:N R2]" }
	package.loaded["lonelog.ui"] = { pick = function(args) pick_args = args end }
	_G.vim = {
		api = {
			nvim_get_current_buf = function() return 1 end,
			nvim_win_get_cursor = function() return { 1, 0 } end,
			nvim_buf_get_lines = function(_, first, last)
				if last == -1 then return lines end
				return { lines[first + 1] }
			end,
			nvim_buf_set_lines = function(_, _, _, _, replacement)
				written = replacement[1]
			end,
		},
		notify = function() end,
		log = { levels = { INFO = 1, WARN = 2 } },
	}
	M.edit_room_state()
	local cleared
	for _, item in ipairs(pick_args.items) do
		if item.state == "cleared" then cleared = item end
	end
	pick_args.on_select(cleared)
	check("v1.2 edit: writes status category and preserves exits", written,
		"[R:1|status:active, cleared|entry|exits:N R2]")
	_G.vim = old_vim
	package.loaded["lonelog.ui"] = old_ui
end

-- ============================================================

print()
print(string.format("RESULTS: %d passed, %d failed", passed, failed))

if failed > 0 then
	os.exit(1)
end

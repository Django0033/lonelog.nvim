#!/usr/bin/env lua
-- Test script for the native split browser (lua/lonelog/ui/buffer.lua).
--
-- The group browser must be usable with the keyboard: the cursor starts on
-- the first group, <CR> opens it without a forced prompt, / searches, and
-- q/<Esc> close.

package.path = package.path .. ";./lua/?.lua"

local passed, failed = 0, 0

local function check(name, fn)
	local ok, err = pcall(fn)
	if ok then
		print("  PASS " .. name)
		passed = passed + 1
	else
		print("  FAIL " .. name)
		print("    " .. tostring(err))
		failed = failed + 1
	end
end

local function assert_eq(actual, expected, message)
	if actual ~= expected then
		error((message or "values differ") .. ": expected " .. tostring(expected)
			.. ", got " .. tostring(actual), 2)
	end
end

local function assert_true(value, message)
	if not value then
		error(message or "expected a truthy value", 2)
	end
end

local function reset_vim()
	local state = {
		next_buf = 1,
		next_win = 100,
		next_changed = 0,
		next_win_id = 10,
		windows = {},
		current_win = 1,
		focused_buf = nil,
		lines = {},
		options = {},
		win_options = {},
		names = {},
		cursors = {},
		keymaps = {},
		closed = {},
		notified = {},
		input_response = "",
		input_prompts = {},
		cmd_calls = {},
	}

	state.windows[state.current_win] = { buf = 0 }

	_G.vim = {
		o = { lines = 40, columns = 120 },
		log = { levels = { INFO = 3, WARN = 2, ERROR = 1 } },
		cmd = function(cmd)
			state.cmd_calls[#state.cmd_calls + 1] = cmd
			if cmd == "botright vnew" then
				state.next_win_id = state.next_win_id + 1
				local win = state.next_win_id
				state.windows[win] = { buf = 0 }
				state.current_win = win
				state.cursors[0] = { 1, 0 }
			end
		end,
		notify = function(msg, level)
			state.notified[#state.notified + 1] = { msg = msg, level = level }
		end,
		tbl_filter = function(fn, t)
			local out = {}
			for _, v in ipairs(t) do
				if fn(v) then out[#out + 1] = v end
			end
			return out
		end,
		api = {
			nvim_get_current_buf = function()
				return state.windows[state.current_win] and state.windows[state.current_win].buf or 0
			end,
			nvim_get_current_win = function()
				return state.current_win
			end,
			nvim_create_buf = function()
				local buf = state.next_buf
				state.next_buf = state.next_buf + 1
				state.lines[buf] = {}
				state.options[buf] = {}
				return buf
			end,
			nvim_buf_set_lines = function(buf, start, finish, strict, lines)
				state.lines[buf] = vim.deepcopy(lines)
			end,
			nvim_buf_get_lines = function(buf)
				return vim.deepcopy(state.lines[buf] or {})
			end,
			nvim_buf_set_option = function(buf, name, value)
				state.options[buf] = state.options[buf] or {}
				state.options[buf][name] = value
			end,
			nvim_buf_set_name = function(buf, name)
				state.names[buf] = name
			end,
			nvim_win_set_buf = function(win, buf)
				local target = win == 0 and state.current_win or win
				if state.windows[target] then
					state.windows[target].buf = buf
				end
				state.focused_buf = buf
			end,
			nvim_win_set_width = function() end,
			nvim_win_set_option = function(win, name, value)
				local target = win == 0 and state.current_win or win
				state.win_options[target] = state.win_options[target] or {}
				state.win_options[target][name] = value
			end,
			nvim_win_is_valid = function(win)
				return state.closed[win] ~= true
			end,
			nvim_win_close = function(win)
				local target = win == 0 and state.current_win or win
				state.closed[target] = true
				if state.current_win == target then
					state.current_win = 1
				end
			end,
			nvim_win_set_cursor = function(win, pos)
				local target = win == 0 and state.current_win or win
				if target == 0 or not state.windows[target] then
					state.cursors[0] = { pos[1], pos[2] }
				end
				state.cursors[0] = { pos[1], pos[2] }
			end,
			nvim_win_get_cursor = function(win)
				return state.cursors[0] or { 1, 0 }
			end,
		},
		fn = {
			line = function(expr)
				if expr == "." then
					local cursor = state.cursors[0] or { 1, 0 }
					return cursor[1]
				end
				return 0
			end,
			input = function(prompt)
				state.input_prompts[#state.input_prompts + 1] = prompt
				return state.input_response
			end,
		},
		keymap = {
			set = function(mode, lhs, rhs, opts)
				local buf = opts and opts.buffer or 0
				state.keymaps[buf] = state.keymaps[buf] or {}
				state.keymaps[buf][mode .. ":" .. lhs] = rhs
			end,
		},
		deepcopy = function(t)
			if type(t) ~= "table" then
				return t
			end
			local copy = {}
			for k, v in pairs(t) do
				copy[k] = vim.deepcopy(v)
			end
			return copy
		end,
	}

	return state
end

local function load_buffer()
	package.loaded["lonelog.ui.buffer"] = nil
	return require("lonelog.ui.buffer")
end

local function sample_groups()
	return {
		{ name = "All Tags", label = "All Tags (3)", items = { "a", "b", "c" } },
		{ name = "NPCs", label = "NPCs (2)", items = { "a", "b" } },
		{ name = "Locations", label = "Locations (1)", items = { "c" } },
	}
end

local function opened_buf(state)
	return state.windows[state.current_win].buf
end

print("================================================================================")
print("BUFFER.lua — NATIVE GROUP BROWSER")
print("================================================================================")

check("the cursor starts on the first group line with cursorline enabled", function()
	local state = reset_vim()
	local buf_util = load_buffer()
	buf_util.open_group_browser({
		title = "Lonelog Tags",
		groups = sample_groups(),
		format_item = tostring,
		on_select = function() end,
	})
	local buf = opened_buf(state)
	local lines = state.lines[buf]
	assert_eq(lines[1], "  Lonelog Tags", "title line")
	assert_eq(lines[3], "    All Tags (3)", "first group line")
	assert_eq(state.cursors[0][1], 3, "cursor starts on the first group")
	local win = state.current_win
	assert_eq(state.win_options[win].cursorline, true, "cursorline")
end)

check("<CR> on the first group opens it without any search prompt", function()
	local state = reset_vim()
	local buf_util = load_buffer()
	local selected = nil
	buf_util.open_group_browser({
		title = "Lonelog Tags",
		groups = sample_groups(),
		format_item = function(item) return "tag:" .. item end,
		on_select = function(item) selected = item end,
		group_filter = function(items) return items end,
	})
	local maps = state.keymaps[opened_buf(state)]
	assert_true(maps["n:<CR>"], "<CR> mapping")
	maps["n:<CR>"]()
	assert_eq(#state.input_prompts, 0, "no forced prompt")
	local item_buf = opened_buf(state)
	local item_lines = state.lines[item_buf]
	assert_eq(item_lines[1], "  tag:a", "first item line")
	assert_eq(state.cursors[0][1], 1, "item cursor starts on the first item")
	local item_maps = state.keymaps[item_buf]
	item_maps["n:<CR>"]()
	assert_eq(selected, "a", "selected item")
end)

check("<CR> on the title or blank line does nothing and does not crash", function()
	local state = reset_vim()
	local buf_util = load_buffer()
	buf_util.open_group_browser({
		title = "Lonelog Tags",
		groups = sample_groups(),
		format_item = tostring,
		on_select = function() end,
	})
	local group_buf = opened_buf(state)
	local maps = state.keymaps[group_buf]
	for _, line in ipairs({ 1, 2 }) do
		state.cursors[0] = { line, 0 }
		maps["n:<CR>"]()
	end
	assert_eq(state.closed[state.current_win], nil, "window stays open")
	assert_eq(#state.input_prompts, 0, "no prompt")
end)

check("j and k move between group lines and stay in range", function()
	local state = reset_vim()
	local buf_util = load_buffer()
	buf_util.open_group_browser({
		title = "Lonelog Tags",
		groups = sample_groups(),
		format_item = tostring,
		on_select = function() end,
	})
	local maps = state.keymaps[opened_buf(state)]
	assert_eq(state.cursors[0][1], 3, "starts at first group")
	maps["n:k"]()
	assert_eq(state.cursors[0][1], 3, "k clamps at first group")
	maps["n:j"]()
	maps["n:j"]()
	assert_eq(state.cursors[0][1], 5, "moves down")
	maps["n:j"]()
	assert_eq(state.cursors[0][1], 5, "j clamps at last group")
	maps["n:k"]()
	assert_eq(state.cursors[0][1], 4, "moves up")
end)

check("q and <Esc> close the group browser", function()
	local state = reset_vim()
	local buf_util = load_buffer()
	buf_util.open_group_browser({
		title = "Lonelog Tags",
		groups = sample_groups(),
		format_item = tostring,
		on_select = function() end,
	})
	local group_buf = opened_buf(state)
	local maps = state.keymaps[group_buf]
	local group_win = state.current_win
	maps["n:q"]()
	assert_eq(state.closed[group_win], true, "q closes")

	state = reset_vim()
	buf_util = load_buffer()
	buf_util.open_group_browser({
		title = "Lonelog Tags",
		groups = sample_groups(),
		format_item = tostring,
		on_select = function() end,
	})
	group_buf = opened_buf(state)
	group_win = state.current_win
	state.keymaps[group_buf]["n:<Esc>"]()
	assert_eq(state.closed[group_win], true, "<Esc> closes")
end)

check("/ searches inside the current group and opens the filtered items", function()
	local state = reset_vim()
	local buf_util = load_buffer()
	local selected = nil
	buf_util.open_group_browser({
		title = "Lonelog Tags",
		groups = sample_groups(),
		format_item = tostring,
		on_select = function(item) selected = item end,
		group_filter = function(items, query)
			return vim.tbl_filter(function(item)
				return item:lower():find(query:lower(), 1, true) ~= nil
			end, items)
		end,
	})
	state.input_response = "b"
	local group_buf = opened_buf(state)
	state.keymaps[group_buf]["n:/"]()
	assert_eq(#state.input_prompts, 1, "search prompt")
	assert_true(state.input_prompts[1]:find("All Tags", 1, true), "names the group")
	local item_buf = opened_buf(state)
	assert_eq(#state.lines[item_buf], 1, "one filtered item")
	state.keymaps[item_buf]["n:<CR>"]()
	assert_eq(selected, "b", "selected filtered item")
end)

check("a group with no matches notifies and keeps the browser open", function()
	local state = reset_vim()
	local buf_util = load_buffer()
	buf_util.open_group_browser({
		title = "Lonelog Tags",
		groups = sample_groups(),
		format_item = tostring,
		on_select = function() end,
		group_filter = function() return {} end,
	})
	state.input_response = "zzz"
	local group_buf = opened_buf(state)
	local group_win = state.current_win
	state.keymaps[group_buf]["n:/"]()
	assert_eq(state.closed[group_win], nil, "browser stays open")
	assert_true(#state.notified >= 1, "notified")
end)

check("tags browser orders groups deterministically and shows resolved state", function()
	local state = reset_vim()
	package.loaded["lonelog.cache"] = {
		get = function()
			return {
				states = {
					{
						type = "N",
						name = "Jonah",
						values = { "friendly", "wounded" },
						categories = {},
						numerics = {},
					},
					{
						type = "L",
						name = "Cave",
						values = { "dark" },
						categories = {},
						numerics = {},
					},
				},
			}
		end,
	}
	package.loaded["lonelog.parsers.tags"] = nil
	local tags = require("lonelog.parsers.tags")
	local all_tags = {
		{ type = "L", name = "Cave", line = 2, tags = { "dark" }, changes = {}, additions = {}, removals = {} },
		{ type = "N", name = "Jonah", line = 1, tags = { "friendly" }, changes = {}, additions = {}, removals = {} },
	}
	tags.show_tags_browser(all_tags)
	local group_buf = opened_buf(state)
	local lines = state.lines[group_buf]
	assert_eq(lines[3], "    All Tags (2)", "All Tags group")
	assert_eq(lines[4], "    NPCs (1)", "NPCs before Locations")
	assert_eq(lines[5], "    Locations (1)", "Locations after NPCs")
	assert_eq(state.cursors[0][1], 3, "cursor starts on the first group")

	state.keymaps[group_buf]["n:<CR>"]()
	local all_buf = opened_buf(state)
	local all_lines = state.lines[all_buf]
	assert_eq(#all_lines, 2, "two tags in All Tags")
	local jonah_line
	for _, line in ipairs(all_lines) do
		if line:find("Jonah", 1, true) then
			jonah_line = line
		end
	end
	assert_true(jonah_line ~= nil, "Jonah is listed")
	assert_true(jonah_line:find("friendly", 1, true) ~= nil, "raw value is listed")
	assert_true(jonah_line:find("wounded", 1, true) ~= nil, "resolved state is shown")
end)

local function jonah_tags_fixture()
	package.loaded["lonelog.cache"] = {
		get = function()
			return {
				states = {
					{
						type = "N",
						name = "Jonah",
						values = { "friendly", "wounded", "hostile" },
						categories = { status = { "alert" } },
						numerics = {},
					},
				},
			}
		end,
	}
	package.loaded["lonelog.parsers.tags"] = nil
	local tags = require("lonelog.parsers.tags")
	local all_tags = {
		{ type = "N", name = "Jonah", line = 83, tags = { "friendly", "wounded" }, changes = {}, additions = {}, removals = {} },
		{ type = "N", name = "Jonah", line = 84, tags = {}, changes = {}, additions = { "+hostile" }, removals = {} },
		{ type = "N", name = "Jonah", line = 85, tags = { "status:alert" }, changes = {}, additions = {}, removals = {} },
	}
	return tags, all_tags
end

check("tags browser shows one row per entity without repeating its state values", function()
	local state = reset_vim()
	local tags, all_tags = jonah_tags_fixture()
	tags.show_tags_browser(all_tags)
	local group_buf = opened_buf(state)
	state.cursors[0] = { 4, 4 }
	state.keymaps[group_buf]["n:<CR>"]()
	local item_buf = opened_buf(state)
	local item_lines = state.lines[item_buf]
	assert_eq(#item_lines, 1, "one row per entity")
	local row = item_lines[1]
	assert_true(row:find("Jonah", 1, true) ~= nil, "entity is listed")
	assert_true(
		row:find("state: friendly, wounded, hostile, status: alert", 1, true) ~= nil,
		"resolved state is shown"
	)
	local _, alert_count = row:gsub("alert", "")
	assert_eq(alert_count, 1, "status value is not repeated in the row")
end)

check("tags browser search matches values from any occurrence of an entity", function()
	local state = reset_vim()
	local tags, all_tags = jonah_tags_fixture()
	tags.show_tags_browser(all_tags)
	local group_buf = opened_buf(state)
	state.cursors[0] = { 4, 4 }
	state.input_response = "alert"
	state.keymaps[group_buf]["n:/"]()
	local item_buf = opened_buf(state)
	local item_lines = state.lines[item_buf]
	assert_eq(#item_lines, 1, "consolidated entity matches the later occurrence")
	assert_true(item_lines[1]:find("Jonah", 1, true) ~= nil, "Jonah is listed")
end)

check("the NPCs group opens with only NPC tags", function()
	local state = reset_vim()
	package.loaded["lonelog.cache"] = {
		get = function() return { states = {} } end,
	}
	package.loaded["lonelog.parsers.tags"] = nil
	local tags = require("lonelog.parsers.tags")
	local all_tags = {
		{ type = "L", name = "Cave", line = 2, tags = {}, changes = {}, additions = {}, removals = {} },
		{ type = "N", name = "Jonah", line = 1, tags = {}, changes = {}, additions = {}, removals = {} },
	}
	tags.show_tags_browser(all_tags)
	local group_buf = opened_buf(state)
	state.cursors[0] = { 4, 4 }
	state.keymaps[group_buf]["n:<CR>"]()
	local item_buf = opened_buf(state)
	local item_lines = state.lines[item_buf]
	assert_eq(#item_lines, 1, "one NPC")
	assert_true(item_lines[1]:find("Jonah", 1, true) ~= nil, "NPC item")
	assert_true(item_lines[1]:find("Cave", 1, true) == nil, "no Location in NPC group")
end)

check("scenes browser orders groups deterministically", function()
	local state = reset_vim()
	package.loaded["lonelog.parsers.scenes"] = nil
	local scenes = require("lonelog.parsers.scenes")
	local all_scenes = {
		{ type = "thread", type_label = "Thread", scene_id = "T1-S1", line = 3, sort_key = "001001.000001" },
		{ type = "main", type_label = "Main", scene_id = "S1", line = 1, sort_key = "000001.000" },
		{ type = "flashback", type_label = "Flashback", scene_id = "S2a", line = 2, sort_key = "000002.01" },
	}
	scenes.show_scenes_browser(all_scenes)
	local group_buf = opened_buf(state)
	local lines = state.lines[group_buf]
	assert_eq(lines[3], "    All Scenes (3)", "All Scenes group")
	assert_eq(lines[4], "    Main Scenes (1)", "main first")
	assert_eq(lines[5], "    Flashbacks (1)", "flashback second")
	assert_eq(lines[6], "    Thread Scenes (1)", "thread last")
end)

print()
print(string.format("RESULTS: %d passed, %d failed", passed, failed))
if failed > 0 then
	os.exit(1)
end

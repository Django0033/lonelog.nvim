#!/usr/bin/env lua
-- Test script for the floating result window (lua/lonelog/ui/floating.lua).
--
-- The float is a read-only view: it closes with 'q' or <Esc>, mentions its
-- keys on one footer line, and never lets the footer leak into copied or
-- inserted content.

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
		lines = {},
		options = {},
		keymaps = {},
		highlights = {},
		closed = {},
		notified = {},
		setreg = {},
		current_buf = 7,
		current_win = 1,
		columns = 120,
		lines_count = 40,
		buf_name = "/tmp/session.md",
		win_by_buf = {},
	}

	_G.vim = {
		o = { columns = state.columns, lines = state.lines_count },
		split = function(s, sep)
			local out = {}
			for part in s:gmatch("[^" .. sep .. "]+") do
				out[#out + 1] = part
			end
			return out
		end,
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
		log = { levels = { ERROR = 1, WARN = 2, INFO = 3 } },
		notify = function(msg, level)
			state.notified[#state.notified + 1] = { msg = msg, level = level }
		end,
		cmd = function() end,
		api = {
			nvim_get_current_buf = function()
				return state.current_buf
			end,
			nvim_get_current_win = function()
				return state.current_win
			end,
			nvim_buf_get_name = function(bufnr)
				if bufnr == state.current_buf then
					return state.buf_name
				end
				return ""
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
			nvim_open_win = function(buf)
				local win = state.next_win
				state.next_win = state.next_win + 1
				state.win_by_buf[buf] = win
				return win
			end,
			nvim_set_current_win = function(win)
				state.current_win = win
			end,
			nvim_win_is_valid = function(win)
				return state.closed[win] ~= true
			end,
			nvim_win_close = function(win)
				state.closed[win] = true
			end,
			nvim_buf_add_highlight = function(buf, ns, group, line, col_start, col_end)
				state.highlights[#state.highlights + 1] = {
					buf = buf,
					group = group,
					line = line,
				}
			end,
		},
		keymap = {
			set = function(mode, lhs, rhs, opts)
				local buf = opts and opts.buffer or 0
				state.keymaps[buf] = state.keymaps[buf] or {}
				state.keymaps[buf][mode .. ":" .. lhs] = rhs
			end,
		},
		fn = {
			setreg = function(reg, text)
				state.setreg[#state.setreg + 1] = { reg = reg, text = text }
			end,
			bufwinid = function(buf)
				return state.win_by_buf[buf] or -1
			end,
		},
	}

	return state
end

local function load_floating()
	package.loaded["lonelog.ui.floating"] = nil
	package.loaded["lonelog.config"] = nil
	package.preload["lonelog.config"] = function()
		return {
			get = function()
				return { float = { border = "rounded", height = 0.4, width = 0.6 } }
			end,
		}
	end
	return require("lonelog.ui.floating")
end

print("================================================================================")
print("FLOATING.lua — READ-ONLY RESULT WINDOW")
print("================================================================================")

check("the float buffer is read-only and scratch", function()
	local state = reset_vim()
	local floating = load_floating()
	local buf = floating.show_dice_result({ display = "2d6[3, 4] = 7" })
	local opts = state.options[buf]
	assert_eq(opts.modifiable, false, "modifiable")
	assert_eq(opts.readonly, true, "readonly")
	assert_eq(opts.buftype, "nofile", "buftype")
	assert_eq(opts.swapfile, false, "swapfile")
end)

check("the footer is a single line that mentions q, <Esc>, y and <CR>", function()
	local state = reset_vim()
	local floating = load_floating()
	local buf = floating.show_dice_result({ display = "2d6[3, 4] = 7" })
	local footer_lines = {}
	for _, line in ipairs(state.lines[buf]) do
		if line:find("Press", 1, true) then
			footer_lines[#footer_lines + 1] = line
		end
	end
	assert_eq(#footer_lines, 1, "footer lines")
	local footer = footer_lines[1]
	assert_true(footer:find("q", 1, true), "footer mentions q")
	assert_true(footer:find("<Esc>", 1, true), "footer mentions <Esc>")
	assert_true(footer:find("y", 1, true), "footer mentions y")
	assert_true(footer:find("<CR>", 1, true), "footer mentions <CR>")
end)

check("the footer omits <CR> when the buffer is not markdown", function()
	local state = reset_vim()
	state.buf_name = "/tmp/notes.txt"
	local floating = load_floating()
	local buf = floating.show_dice_result({ display = "2d6[3, 4] = 7" })
	local footer
	for _, line in ipairs(state.lines[buf]) do
		if line:find("Press", 1, true) then
			footer = line
		end
	end
	assert_true(footer, "footer exists")
	assert_true(not footer:find("<CR>", 1, true), "footer omits <CR>")
end)

check("q and <Esc> both close the floating window", function()
	local state = reset_vim()
	local floating = load_floating()
	local buf = floating.show_dice_result({ display = "2d6[3, 4] = 7" })
	local win = state.win_by_buf[buf]
	local maps = state.keymaps[buf]
	assert_true(maps["n:q"], "q mapping")
	assert_true(maps["n:<Esc>"], "<Esc> mapping")
	maps["n:q"]()
	assert_eq(state.closed[win], true, "q closes")
	-- reopen and close with Esc
	state.win_by_buf = {}
	local buf2 = floating.show_dice_result({ display = "2d6[3, 4] = 7" })
	local win2 = state.win_by_buf[buf2]
	state.keymaps[buf2]["n:<Esc>"]()
	assert_eq(state.closed[win2], true, "<Esc> closes")
end)

check("the footer never becomes copied or inserted content", function()
	local state = reset_vim()
	local floating = load_floating()
	local buf = floating.show_dice_result({ display = "2d6[3, 4] = 7" })
	local win = state.win_by_buf[buf]
	local latest_win, content = floating.get_latest_content()
	assert_eq(latest_win, win, "latest window")
	assert_eq(#content, 1, "insert content count")
	assert_eq(content[1], "2d6[3, 4] = 7", "insert content")
	state.keymaps[buf]["n:y"]()
	assert_eq(#state.setreg, 1, "clipboard writes")
	assert_eq(state.setreg[1].text, "2d6[3, 4] = 7", "copied text")
	assert_true(not state.setreg[1].text:find("Press", 1, true), "no footer in copy")
end)

print()
print(string.format("RESULTS: %d passed, %d failed", passed, failed))
if failed > 0 then
	os.exit(1)
end

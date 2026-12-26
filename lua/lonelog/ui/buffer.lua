-- Utility to open a vertical split buffer with selectable items

local M = {}

function M.open(lines, opts)
	opts = opts or {}
	local buf = vim.api.nvim_create_buf(false, true)
	vim.api.nvim_buf_set_lines(buf, 0, -1, false, lines)
	vim.api.nvim_buf_set_option(buf, "modifiable", false)
	vim.api.nvim_buf_set_option(buf, "bufhidden", "wipe")

	vim.cmd("botright vnew")
	local win = vim.api.nvim_get_current_win()
	vim.api.nvim_win_set_buf(0, buf)
	vim.api.nvim_win_set_width(0, opts.width or 40)
	vim.api.nvim_buf_set_name(buf, opts.title or "Lonelog")
	vim.api.nvim_win_set_option(win, "cursorline", true)
	vim.api.nvim_win_set_cursor(win, { 1, 0 })

	vim.keymap.set("n", "q", function()
		vim.api.nvim_win_close(win, true)
	end, { buffer = buf, nowait = true, silent = true })
	vim.keymap.set("n", "<Esc>", function()
		vim.api.nvim_win_close(win, true)
	end, { buffer = buf, nowait = true, silent = true })

	if opts.on_select then
		vim.keymap.set("n", "<CR>", function()
			local line = vim.fn.line(".")
			if line < 1 or line > #(opts.items or lines) then return end
			vim.api.nvim_win_close(win, true)
			opts.on_select((opts.items or lines)[line])
		end, { buffer = buf, nowait = true, silent = true })
	end

	return buf
end

function M.open_items(items, format_fn, on_select, title)
	local lines = {}
	for _, item in ipairs(items) do
		local display = format_fn(item):gsub("\n.*$", " [...]")
		table.insert(lines, "  " .. display)
	end
	return M.open(lines, {
		title = title,
		items = items,
		width = 50,
		on_select = on_select,
	})
end

function M.open_group_browser(opts)
	local lines = { "  " .. opts.title, "" }
	local group_info = {}
	local group_start = #lines + 1
	for _, g in ipairs(opts.groups) do
		table.insert(lines, "    " .. g.label)
		table.insert(group_info, { name = g.name, items = g.items })
	end
	local group_end = group_start + #group_info - 1
	table.insert(lines, "")
	table.insert(lines, "  j/k move  <CR> select  / search  q close")

	local buf = vim.api.nvim_create_buf(false, true)
	vim.api.nvim_buf_set_lines(buf, 0, -1, false, lines)
	vim.api.nvim_buf_set_option(buf, "modifiable", false)
	vim.api.nvim_buf_set_option(buf, "bufhidden", "wipe")

	vim.cmd("botright vnew")
	local win = vim.api.nvim_get_current_win()
	vim.api.nvim_win_set_buf(0, buf)
	vim.api.nvim_win_set_width(0, 40)
	vim.api.nvim_buf_set_name(buf, opts.title)
	vim.api.nvim_win_set_option(win, "cursorline", true)
	if #group_info > 0 then
		vim.api.nvim_win_set_cursor(win, { group_start, 4 })
	end

	local function close_window()
		if vim.api.nvim_win_is_valid(win) then
			vim.api.nvim_win_close(win, true)
		end
	end

	local function current_group()
		local line = vim.fn.line(".")
		if line < group_start or line > group_end then
			return nil
		end
		return group_info[line - group_start + 1]
	end

	local function move(delta)
		if #group_info == 0 then return end
		local target = vim.fn.line(".") + delta
		if target < group_start then target = group_start end
		if target > group_end then target = group_end end
		vim.api.nvim_win_set_cursor(win, { target, 4 })
	end

	local function open_group(group, query)
		local items = group.items
		if query and query ~= "" then
			if not opts.group_filter then
				return
			end
			items = opts.group_filter(items, query)
			if #items == 0 then
				vim.notify("No tags match", vim.log.levels.INFO)
				return
			end
		end
		close_window()
		M.open_items(items, opts.format_item, function(item)
			opts.on_select(item)
		end, group.name)
	end

	vim.keymap.set("n", "<CR>", function()
		local group = current_group()
		if not group then return end
		open_group(group)
	end, { buffer = buf, nowait = true, silent = true })
	vim.keymap.set("n", "<Enter>", function()
		local group = current_group()
		if not group then return end
		open_group(group)
	end, { buffer = buf, nowait = true, silent = true })
	vim.keymap.set("n", "/", function()
		local group = current_group()
		if not group then return end
		local query = vim.fn.input("Search " .. group.name .. ": ")
		open_group(group, query)
	end, { buffer = buf, nowait = true, silent = true })
	vim.keymap.set("n", "j", function() move(1) end, { buffer = buf, nowait = true, silent = true })
	vim.keymap.set("n", "k", function() move(-1) end, { buffer = buf, nowait = true, silent = true })
	vim.keymap.set("n", "q", close_window, { buffer = buf, nowait = true, silent = true })
	vim.keymap.set("n", "<Esc>", close_window, { buffer = buf, nowait = true, silent = true })
end

return M

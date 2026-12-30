local M = {}

local function trim(text)
	return (text:gsub("^%s+", ""):gsub("%s+$", ""))
end

local function parse_exit_pair(token)
	token = trim(token):gsub("^[%+%-]%s*", "")
	if token == "" then
		return nil
	end

	-- Directionless entry: "R4" (and a plain "4" as a fallback).
	if not token:find("%s") and not token:find(":", 1, true) then
		local id = token:match("^R([%w%-]+)$") or token:match("^([%w%-]+)$")
		if id then
			return { id = id }
		end
	end

	local dir, rest = token:match("^([%a]+):%s*(.+)$")
	if not dir then
		dir, rest = token:match("^([%a]+)%s+(.+)$")
	end
	if not dir then
		return nil
	end

	rest = trim(rest)
	if rest:sub(1, 1):upper() == "R" then
		rest = rest:sub(2)
	end
	local id, extra = rest:match("^([%w%-]+)%s*(.*)$")
	if not id or id == "" then
		return nil
	end
	local entry = { dir = dir:upper(), id = id }
	local desc = trim(extra or "")
	if desc ~= "" then
		entry.desc = desc
	end
	return entry
end

function M.parse_exits(raw_tag)
	local inner = tostring(raw_tag or ""):match("^%[R:(.*)%]$")
	if not inner then
		return {}
	end

	for field in inner:gmatch("([^|]+)") do
		local exits_str = field:match("^exits:%s*(.*)$")
			or field:match("^exits%s+(.+)$")
		if exits_str then
			local result = {}
			for pair in exits_str:gmatch("([^,]+)") do
				local entry = parse_exit_pair(pair)
				if entry then
					table.insert(result, entry)
				end
			end
			return result
		end
	end
	return {}
end

function M.find_room_tag_on_line(line)
	return line:match("%[R:[^%]]+%]")
end

function M.collect_room_data(lines)
	local by_id = {}
	for ln, line in ipairs(lines) do
		for raw in line:gmatch("%[R:[^%]]+%]") do
			local id = raw:match("^%[R:([^|]+)")
			if id then
				by_id[id] = {
					line = ln,
					raw = raw,
					exits = M.parse_exits(raw),
				}
			end
		end
	end
	return by_id
end

function M.navigate_to_room()
	local bufnr = vim.api.nvim_get_current_buf()
	local cursor = vim.api.nvim_win_get_cursor(0)
	local cur_line = vim.api.nvim_buf_get_lines(bufnr, cursor[1] - 1, cursor[1], false)[1]
	if not cur_line then
		return
	end

	local raw = M.find_room_tag_on_line(cur_line)
	if not raw then
		vim.notify("lonelog: No room tag found at cursor", vim.log.levels.INFO)
		return
	end

	local exits = M.parse_exits(raw)
	if #exits == 0 then
		vim.notify("lonelog: No exits defined for this room", vim.log.levels.INFO)
		return
	end

	local room_lines = vim.api.nvim_buf_get_lines(bufnr, 0, -1, false)
	local rooms = M.collect_room_data(room_lines)

	local choices = {}
	for _, exit in ipairs(exits) do
		local label
		if exit.dir then
			label = exit.dir .. " -> R" .. exit.id
		else
			label = "R" .. exit.id
		end
		local target = rooms[exit.id]
		if target then
			local desc = target.raw:match("^%[R:[^||]*|([^%]]*)") or ""
			label = label .. " (" .. desc .. ")"
		end
		table.insert(choices, {
			label = label,
			exit = exit,
			target = target,
		})
	end

	require("lonelog.ui").pick({
		title = "Navigate to room",
		items = choices,
		format_item = function(item) return item.label end,
		on_select = function(choice)
			if not choice then
				return
			end
			if not choice.target then
				vim.notify("lonelog: Room R:" .. choice.exit.id .. " not found in buffer", vim.log.levels.WARN)
				return
			end
			vim.api.nvim_win_set_cursor(0, { choice.target.line, 0 })
			vim.cmd("normal! zz")
		end,
	})
end

return M

-- NOTE: `is_dead` is duplicated in `parsers/combat.lua`.
-- Consolidation opportunity: extract to a shared utility module if both
-- call-sites are ever needed simultaneously in production.
local M = {}

local function trim(text)
	return (text:gsub("^%s+", ""):gsub("%s+$", ""))
end

local function is_dead(field)
	local lower = tostring(field or ""):lower()
	if lower:match("^dead") then
		return true
	end
	local n = lower:match("^hp (%-?%d+)")
	return n and tonumber(n) <= 0
end

local function is_dead_fields(fields)
	for _, field in ipairs(fields or {}) do
		if is_dead(field) then
			return true
		end
	end
	return false
end

local function find_marker_at(line, needle, init)
	return line:find(needle, init or 1, true)
end

function M.find_combat_block(lines, cursor_row)
	local start_line

	for i, line in ipairs(lines) do
		if find_marker_at(line, "[COMBAT]") then
			start_line = i
		end
		if find_marker_at(line, "[/COMBAT]") then
			if start_line and cursor_row >= start_line and cursor_row <= i then
				return start_line, i
			end
			start_line = nil
		end
	end

	return nil, nil
end

function M.find_highest_round(lines, start, finish)
	local highest = 0

	for i = start, finish do
		local round = lines[i]:match("^Rd(%d+)") or lines[i]:match("^R(%d+)")
		if round then
			local n = tonumber(round)
			if n and n > highest then
				highest = n
			end
		end
	end

	return highest
end

local function parse_roster_tag(tag_type, content)
	local fields = {}
	for part in content:gmatch("[^|]+") do
		table.insert(fields, trim(part))
	end
	local name = fields[1] or ""
	if name == "" then
		return nil
	end
	local stat_fields = {}
	for index = 2, #fields do
		table.insert(stat_fields, fields[index])
	end
	return {
		type = tag_type,
		name = name,
		field = stat_fields[1] or "",
		fields = stat_fields,
	}
end

function M.collect_roster(lines, start, finish)
	local roster = {}

	for i = start, finish do
		for tag_type, content in lines[i]:gmatch("%[([%a]+):([^%]]+)%]") do
			if tag_type == "PC" or tag_type == "F" or tag_type == "N" then
				local entry = parse_roster_tag(tag_type, content)
				if entry and not is_dead_fields(entry.fields) then
					table.insert(roster, entry)
				end
			end
		end
	end

	return roster
end

function M.build_roster_line(round_num, roster)
	local parts = {}
	for _, entry in ipairs(roster) do
		local fields = entry.fields
		local text
		if type(fields) == "table" and #fields > 0 then
			text = table.concat(fields, "|")
		else
			text = entry.field or ""
		end
		table.insert(parts, string.format("[%s:%s|%s]", entry.type, entry.name, text))
	end

	local tags_str = table.concat(parts, " ")
	return string.format("Rd%d Roster: %s", round_num, tags_str)
end

function M.insert_round(with_roster)
	local buf = 0
	local lines = vim.api.nvim_buf_get_lines(buf, 0, -1, false)
	local cursor_row = vim.fn.line(".")

	local start_line, end_line = M.find_combat_block(lines, cursor_row)
	if not start_line then
		vim.notify("lonelog: No combat block found", vim.log.levels.WARN)
		return
	end

	local highest = M.find_highest_round(lines, start_line, end_line)
	local round_num = highest + 1

	local insert_row = cursor_row - 1

	if with_roster then
		local roster = M.collect_roster(lines, start_line, end_line)
		local roster_line = M.build_roster_line(round_num, roster)
		vim.api.nvim_buf_set_lines(buf, insert_row, insert_row, false, { roster_line })
		vim.api.nvim_win_set_cursor(0, { cursor_row, #roster_line })
	else
		local round_text = "Rd" .. round_num
		vim.api.nvim_buf_set_lines(buf, insert_row, insert_row, false, { round_text })
		vim.api.nvim_win_set_cursor(0, { cursor_row, #round_text })
	end

	vim.cmd("startinsert!")
end

return M

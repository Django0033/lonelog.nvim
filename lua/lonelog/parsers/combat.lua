local M = {}

local function trim(text)
	return (text:gsub("^%s+", ""):gsub("%s+$", ""))
end

--- Check if a stats field indicates death.
--- A combatant is dead if the field starts with "dead" (case-insensitive)
--- or matches `HP N` where N ≤ 0.
---@param field string
---@return boolean
function M.is_dead(field)
	local lower = tostring(field or ""):lower()
	if lower:match("^dead") then
		return true
	end
	local n = lower:match("^hp (%-?%d+)")
	if n then
		return tonumber(n) <= 0
	end
	return false
end

local function is_dead_fields(fields)
	for _, field in ipairs(fields or {}) do
		if M.is_dead(field) then
			return true
		end
	end
	return false
end

local function split_fields(content)
	local fields = {}
	for part in content:gmatch("[^|]+") do
		table.insert(fields, trim(part))
	end
	return fields
end

local function map_tag_type(tag_type)
	local upper = tostring(tag_type or ""):upper()
	if upper == "PC" then
		return "PC"
	end
	if upper == "N" then
		return "N"
	end
	if upper == "F" then
		return "foe"
	end
	return nil
end

--- Build a combatant entry from a `[TYPE:Name|fields...]` tag content.
---@param tag_type string
---@param content string
---@param line_num number
---@return table|nil
local function parse_combatant(tag_type, content, line_num)
	local mapped = map_tag_type(tag_type)
	if not mapped then
		return nil
	end
	local fields = split_fields(content)
	local name = trim(fields[1] or "")
	if name == "" then
		return nil
	end
	local stats = {}
	for index = 2, #fields do
		table.insert(stats, fields[index])
	end
	return {
		type = mapped,
		name = name,
		stats = stats,
		line = line_num or 0,
		is_dead = is_dead_fields(stats),
	}
end

--- Update an existing combatant's stats or insert a new one.
---@param combatants table[]
---@param tag_type string
---@param content string
---@param line_num number
local function update_combatant(combatants, tag_type, content, line_num)
	local parsed = parse_combatant(tag_type, content, line_num)
	if not parsed then
		return
	end
	for _, c in ipairs(combatants) do
		if c.name == parsed.name and c.type == parsed.type then
			c.stats = parsed.stats
			c.line = parsed.line
			c.is_dead = parsed.is_dead
			return
		end
	end
	table.insert(combatants, parsed)
end

--- Parse every combatant tag in a piece of text.
---@param text string
---@param combatants table[]
---@param line_num number
local function parse_tags(text, combatants, line_num)
	for tag_type, content in text:gmatch("%[([%a]+):([^%]]+)%]") do
		if map_tag_type(tag_type) then
			update_combatant(combatants, tag_type, content, line_num)
		end
	end
end

--- Parse a roster line like "Rd1 Roster: [PC:Kael|HP 8] [F:Jefe|HP 12]"
--- and add/update living combatants (dead entries excluded).
---@param line string
---@param combatants table[]
---@param line_num number
local function parse_roster_line(line, combatants, line_num)
	for tag_type, content in line:gmatch("%[([%a]+):([^%]]+)%]") do
		local mapped = map_tag_type(tag_type)
		if mapped then
			local parsed = parse_combatant(tag_type, content, line_num)
			if parsed and not parsed.is_dead then
				update_combatant(combatants, tag_type, content, line_num)
			end
		end
	end
end

--- Classify a non-delimiter, non-round line within a combat block.
---@param line string
---@return string type
local function classify_action(line)
	if line:match("^@") then
		return "narrative"
	end
	if line:match("^d:") then
		return "dice"
	end
	if line:match("^%*") then
		return "note"
	end
	if line:match("%[PC:[^%]]+%]") or line:match("%[F:[^%]]+%]")
		or line:match("%[N:[^%]]+%]") then
		return "tag"
	end
	return "action"
end

local function new_block(start_line)
	return {
		start_line = start_line,
		end_line = nil,
		current_round = 0,
		is_closed = false,
		combatants = {},
		rounds = {},
		actions = {},
	}
end

local function record_round(block, number, line_num)
	block.current_round = math.max(block.current_round, number)
	if #block.rounds > 0 and block.rounds[#block.rounds].number == number then
		return block.rounds[#block.rounds]
	end
	local entry = { number = number, line = line_num, roster_lines = {} }
	table.insert(block.rounds, entry)
	return entry
end

local function process_plain_content(block, text, line_num)
	local trimmed = trim(text)
	if trimmed == "" then
		return
	end
	parse_tags(trimmed, block.combatants, line_num)
	table.insert(block.actions, {
		type = classify_action(trimmed),
		content = trimmed,
		line = line_num,
	})
end

local function process_segment(block, segment, line_num)
	local trimmed = trim(segment)
	if trimmed == "" then
		return
	end

	local roster_num = trimmed:match("^Rd(%d+)%s+Roster:")
		or trimmed:match("^R(%d+)%s+Roster:")
	if roster_num then
		local number = tonumber(roster_num)
		if number then
			local round = record_round(block, number, line_num)
			table.insert(round.roster_lines, line_num)
			parse_roster_line(trimmed, block.combatants, line_num)
		end
		return
	end

	local rd_num, rd_pos = trimmed:match("^Rd(%d+)()")
	local round_num, rest_start
	if rd_num then
		round_num, rest_start = rd_num, rd_pos
	else
		local r_num, r_pos = trimmed:match("^R(%d+)()")
		if r_num then
			round_num, rest_start = r_num, r_pos
		end
	end
	if round_num then
		local number = tonumber(round_num)
		if number then
			record_round(block, number, line_num)
			local rest = trim(trimmed:sub(rest_start))
			if rest ~= "" then
				process_plain_content(block, rest, line_num)
			end
		end
		return
	end

	process_plain_content(block, trimmed, line_num)
end

--- Parse combat `[COMBAT]`/`[/COMBAT]` blocks from a buffer or line list.
---@param bufnr? number|string[] Buffer number or lines array
---@return table[] Array of CombatBlock objects
function M.parse_combat_blocks(bufnr)
	local lines
	if type(bufnr) == "table" then
		lines = bufnr
	else
		bufnr = bufnr or vim.api.nvim_get_current_buf()
		lines = vim.api.nvim_buf_get_lines(bufnr, 0, -1, false)
	end

	local blocks = {}
	local current = nil

	for line_num, line in ipairs(lines) do
		local pos = 1
		local len = #line
		while pos <= len do
			local start_at = line:find("[COMBAT]", pos, true)
			local end_at = line:find("[/COMBAT]", pos, true)
			if not start_at and not end_at then
				break
			end

			local marker_at, marker_end, kind
			if start_at and (not end_at or start_at < end_at) then
				marker_at = start_at
				marker_end = start_at + #"[COMBAT]" - 1
				kind = "start"
			else
				marker_at = end_at
				marker_end = end_at + #"[/COMBAT]" - 1
				kind = "end"
			end

			if current then
				process_segment(current, line:sub(pos, marker_at - 1), line_num)
			end

			if kind == "start" then
				current = new_block(line_num)
				table.insert(blocks, current)
			elseif current then
				current.end_line = line_num
				current.is_closed = true
				current = nil
			end

			pos = marker_end + 1
		end

		if current then
			process_segment(current, line:sub(pos), line_num)
		end
	end

	return blocks
end

return M

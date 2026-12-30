local ALL_STATES = {
	"unexplored", "active", "cleared", "looted",
	"locked", "trapped", "safe", "collapsed",
}

local M = {}

local function trim(text)
	return (text:gsub("^%s+", ""):gsub("%s+$", ""))
end

local function split_fields(inner)
	local fields = {}
	local start = 1
	while true do
		local pos = inner:find("|", start, true)
		if not pos then
			table.insert(fields, inner:sub(start))
			break
		end
		table.insert(fields, inner:sub(start, pos - 1))
		start = pos + 1
	end
	return fields
end

local function split_states(state_str)
	local states = {}
	for value in tostring(state_str or ""):gmatch("([^,]+)") do
		local state = trim(value)
		if state ~= "" then
			table.insert(states, state)
		end
	end
	return states
end

local function find_status_field(fields)
	for index = 2, #fields do
		local value = fields[index]:match("^status:%s*(.*)$")
		if value then
			return index, value
		end
	end
	return nil, nil
end

function M.parse_states(raw_tag)
	local inner = tostring(raw_tag or ""):match("^%[R:(.*)%]$")
	if not inner then
		return { "unexplored" }
	end
	local fields = split_fields(inner)

	local _, status_value = find_status_field(fields)
	if status_value then
		local value = trim(status_value):gsub("^[%+%-]%s*", "")
		local states = split_states(value)
		if #states == 0 then
			return { "unexplored" }
		end
		return states
	end

	-- Legacy positional state: the second field after the ID.
	local state_str = fields[2]
	if not state_str or trim(state_str) == "" or state_str:match("^exits%s+") then
		return { "unexplored" }
	end
	local states = split_states(state_str)
	if #states == 0 then
		return { "unexplored" }
	end
	return states
end

function M.build_tag(raw_tag, new_states)
	local inner = tostring(raw_tag or ""):match("^%[R:(.*)%]$")
	if not inner then
		return raw_tag
	end
	local fields = split_fields(inner)
	if #fields < 2 then
		return raw_tag
	end

	local states = new_states or {}
	local state_str = "unexplored"
	if #states > 0 then
		state_str = table.concat(states, ",")
	end

	local status_index, original_status = find_status_field(fields)
	if status_index then
		if #states > 0 and (original_status or ""):find(", ", 1, true) then
			state_str = table.concat(states, ", ")
		elseif #states > 1 then
			state_str = table.concat(states, ", ")
		end
		fields[status_index] = "status:" .. state_str
	else
		-- Legacy positional state lives in field 2.
		fields[2] = state_str
	end

	return "[R:" .. table.concat(fields, "|") .. "]"
end

function M.edit_room_state()
	local bufnr = vim.api.nvim_get_current_buf()
	local cursor = vim.api.nvim_win_get_cursor(0)
	local cur_line = vim.api.nvim_buf_get_lines(bufnr, cursor[1] - 1, cursor[1], false)[1]
	if not cur_line then
		return
	end

	local raw_tag = cur_line:match("%[R:[^%]]+%]")
	if not raw_tag then
		vim.notify("lonelog: No room tag found at cursor", vim.log.levels.INFO)
		return
	end

	local current = M.parse_states(raw_tag)
	local current_set = {}
	for _, s in ipairs(current) do
		current_set[s] = true
	end

	local choices = {}
	for _, state in ipairs(ALL_STATES) do
		local prefix = current_set[state] and "[X]" or "[ ]"
		table.insert(choices, {
			label = prefix .. " " .. state,
			state = state,
		})
	end

	require("lonelog.ui").pick({
		title = "Toggle room state",
		items = choices,
		format_item = function(item) return item.label end,
		on_select = function(choice)
			if not choice then
				return
			end
			local new_states = {}
			local found = false
			for _, s in ipairs(current) do
				if s == choice.state then
					found = true
				else
					table.insert(new_states, s)
				end
			end
			if not found then
				table.insert(new_states, choice.state)
			end
			local new_tag = M.build_tag(raw_tag, new_states)
			local line = vim.api.nvim_buf_get_lines(bufnr, cursor[1] - 1, cursor[1], false)[1]
			if line then
				local new_line = line:gsub("%[R:[^%]]+%]", new_tag, 1)
				vim.api.nvim_buf_set_lines(bufnr, cursor[1] - 1, cursor[1], false, { new_line })
			end
		end,
	})
end

return M

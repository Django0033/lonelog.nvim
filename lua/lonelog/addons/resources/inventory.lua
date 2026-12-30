local tag_util = require("lonelog.addons.resources.tag_util")

local M = {}

local function count_body(field)
	local body = field:match("^×(.*)$")
	if not body then
		body = field:match("^[xX](.*)$")
	end
	return body
end

local function parse_count_field(field)
	local body = count_body(field)
	if not body then
		return nil, nil
	end
	local old_value, new_value = body:match("^(%d+)%s*[>→]%s*(%d+)$")
	if old_value and new_value then
		return tonumber(new_value), "set"
	end
	local number = body:match("^(%d+)$")
	if number then
		return tonumber(number), "set"
	end
	local sign, amount = body:match("^([%+%-])(%d+)$")
	if sign and amount then
		local value = tonumber(amount)
		if sign == "-" then
			value = -value
		end
		return value, "delta"
	end
	return nil, nil
end

local function find_count_field(fields)
	for index = 2, #fields do
		local value, kind = parse_count_field(fields[index])
		if value then
			return index, value, kind
		end
	end
	-- Legacy plain numeric quantity in the last field.
	local last = #fields
	if last >= 2 and fields[last]:match("^%d+$") then
		return last, tonumber(fields[last]), "set"
	end
	return nil, nil, nil
end

local function current_quantity(fields, count_index, value, kind)
	if kind == "set" then
		return value
	end
	-- A relative field on its own starts from the absolute value when present,
	-- otherwise from zero; prefer the absolute count field if one exists.
	for index = 2, #fields do
		if index ~= count_index then
			local absolute = parse_count_field(fields[index])
			if absolute then
				return absolute
			end
		end
	end
	return value
end

local function replace_on_cursor(bufnr, cursor, line, new_line)
	vim.api.nvim_buf_set_lines(bufnr, cursor[1] - 1, cursor[1], false, { new_line })
	return new_line
end

function M.inv_delta()
	local bufnr = vim.api.nvim_get_current_buf()
	local cursor = vim.api.nvim_win_get_cursor(0)
	local line = vim.api.nvim_buf_get_lines(bufnr, cursor[1] - 1, cursor[1], false)[1]
	if not line then
		return
	end

	local tag = tag_util.find_tag_at_cursor(line, cursor[2], "Inv")
	if not tag then
		vim.notify("lonelog: No [Inv:] tag found on this line", vim.log.levels.INFO)
		return
	end

	local fields = tag_util.split_fields(tag.inner)
	local count_index, value, kind = find_count_field(fields)
	if not count_index then
		vim.notify("lonelog: No numeric quantity to adjust in inventory tag", vim.log.levels.INFO)
		return
	end
	local qty = current_quantity(fields, count_index, value, kind)

	vim.ui.input({ prompt = "Delta (e.g. -1, +2): " }, function(delta)
		if not delta or delta == "" then return end
		local cleaned = delta:gsub("%s+", "")
		local amount = tonumber(cleaned)
		if not amount or amount == 0 then return end
		local new_qty = math.max(0, qty + amount)
		fields[count_index] = "×" .. tostring(new_qty)
		local new_tag = "[Inv:" .. table.concat(fields, "|") .. "]"
		local new_line = replace_on_cursor(bufnr, cursor, line, tag_util.replace_tag(line, tag, new_tag))
		vim.notify("lonelog: " .. tag.raw .. " -> " .. new_tag, vim.log.levels.INFO)
		return new_line
	end)
end

function M.item_state()
	local bufnr = vim.api.nvim_get_current_buf()
	local cursor = vim.api.nvim_win_get_cursor(0)
	local line = vim.api.nvim_buf_get_lines(bufnr, cursor[1] - 1, cursor[1], false)[1]
	if not line then
		return
	end

	local tag = tag_util.find_tag_at_cursor(line, cursor[2], "Inv")
	if not tag then
		vim.notify("lonelog: No [Inv:] tag found on this line", vim.log.levels.INFO)
		return
	end

	local fields = tag_util.split_fields(tag.inner)
	local item_name = fields[1] or ""
	local count_index = find_count_field(fields)
	local count_field = count_index and fields[count_index] or nil
	local props = {}
	for index = 2, #fields do
		if index ~= count_index then
			table.insert(props, fields[index])
		end
	end

	local prop_str = #props > 0 and table.concat(props, "|") or "(none)"
	vim.ui.input({ prompt = "Item state for " .. item_name .. " (current: " .. prop_str .. "): " }, function(input)
		if not input or input == "" then return end
		local new_props = {}
		for _, p in ipairs(props) do
			new_props[p] = true
		end
		for change in input:gmatch("%S+") do
			local add = change:match("^%+(.+)$")
			if add then new_props[add] = true end
			local remove = change:match("^%-(.+)$")
			if remove then new_props[remove] = nil end
		end
		local result = {}
		for p in pairs(new_props) do
			table.insert(result, p)
		end
		table.sort(result)

		local new_fields = { item_name }
		if count_field then
			table.insert(new_fields, count_field)
		end
		for _, p in ipairs(result) do
			table.insert(new_fields, p)
		end
		local new_tag = "[Inv:" .. table.concat(new_fields, "|") .. "]"
		replace_on_cursor(bufnr, cursor, line, tag_util.replace_tag(line, tag, new_tag))
		vim.notify("lonelog: " .. tag.raw .. " -> " .. new_tag, vim.log.levels.INFO)
	end)
end

return M

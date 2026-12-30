local tag_util = require("lonelog.addons.resources.tag_util")

local M = {}

function M.wealth_delta()
	local bufnr = vim.api.nvim_get_current_buf()
	local cursor = vim.api.nvim_win_get_cursor(0)
	local line = vim.api.nvim_buf_get_lines(bufnr, cursor[1] - 1, cursor[1], false)[1]
	if not line then
		return
	end

	local tag = tag_util.find_tag_at_cursor(line, cursor[2], "Wealth")
	if not tag then
		vim.notify("lonelog: No [Wealth:] tag found on this line", vim.log.levels.INFO)
		return
	end

	local fields = tag_util.split_fields(tag.inner)
	local currencies = {}
	for index = 2, #fields do
		local name, val = fields[index]:match("^(%a+)%s+(%d+)$")
		if name and val then
			table.insert(currencies, {
				index = index,
				name = name,
				value = tonumber(val),
				raw = fields[index],
			})
		end
	end

	if #currencies == 0 then
		vim.notify("lonelog: No currency values found in wealth tag", vim.log.levels.INFO)
		return
	end

	local function apply_delta(currency, amount)
		local new_value = currency.value + amount
		fields[currency.index] = currency.name .. " " .. new_value
		local new_tag = "[Wealth:" .. table.concat(fields, "|") .. "]"
		local new_line = tag_util.replace_tag(line, tag, new_tag)
		vim.api.nvim_buf_set_lines(bufnr, cursor[1] - 1, cursor[1], false, { new_line })
		vim.notify("lonelog: " .. currency.raw .. " -> " .. new_value, vim.log.levels.INFO)
	end

	local function prompt_delta(currency)
		vim.ui.input({ prompt = "Delta for " .. currency.name .. " (e.g. +15, -8): " }, function(delta)
			if not delta or delta == "" then return end
			local cleaned = delta:gsub("%s+", "")
			local amount = tonumber(cleaned)
			if not amount or amount == 0 then return end
			apply_delta(currency, amount)
		end)
	end

	if #currencies == 1 then
		prompt_delta(currencies[1])
		return
	end

	local items = {}
	for _, c in ipairs(currencies) do
		table.insert(items, c.name .. " " .. c.value)
	end
	require("lonelog.ui").pick({
		title = "Select currency",
		items = items,
		format_item = function(item) return item end,
		on_select = function(choice)
			if not choice then return end
			for _, c in ipairs(currencies) do
				if c.name .. " " .. c.value == choice then
					prompt_delta(c)
					return
				end
			end
		end,
	})
end

return M

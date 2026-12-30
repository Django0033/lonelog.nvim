local tag_util = require("lonelog.addons.resources.tag_util")

local M = {}

local DEGRADE_CHAIN = {
	d12 = "d10",
	d10 = "d8",
	d8 = "d6",
	d6 = "d4",
	d4 = "depleted",
}

function M.roll_supply()
	local bufnr = vim.api.nvim_get_current_buf()
	local cursor = vim.api.nvim_win_get_cursor(0)
	local line = vim.api.nvim_buf_get_lines(bufnr, cursor[1] - 1, cursor[1], false)[1]
	if not line then
		return
	end

	local tag = tag_util.find_tag_at_cursor(line, cursor[2], "PC")
	if not tag then
		vim.notify("lonelog: No [PC:] tag found on this line", vim.log.levels.INFO)
		return
	end
	local pc_tag = tag.raw

	local supply = pc_tag:match("Supply (d%d+)")
	if not supply then
		vim.notify("lonelog: No Supply die found in PC tag", vim.log.levels.INFO)
		return
	end

	local sides = tonumber(supply:match("%d+"))
	if not sides then
		return
	end

	local dice = require("lonelog.dice")
	local result, err = dice.roll("1d" .. sides)
	if not result then
		vim.notify("lonelog: " .. tostring(err), vim.log.levels.ERROR)
		return
	end

	local degraded = false
	local new_supply
	if result.total <= 2 then
		new_supply = DEGRADE_CHAIN[supply]
		degraded = new_supply ~= nil
	end

	local new_tag = pc_tag
	if degraded then
		new_tag = pc_tag:gsub("Supply " .. supply, "Supply " .. new_supply)
		local new_line = tag_util.replace_tag(line, tag, new_tag)
		vim.api.nvim_buf_set_lines(bufnr, cursor[1] - 1, cursor[1], false, { new_line })
	end

	local msg = string.format("Supply %s = %d", supply, result.total)
	if degraded then
		msg = msg .. " -> " .. new_supply
	end
	vim.notify("lonelog: " .. msg, vim.log.levels.INFO)
end

return M

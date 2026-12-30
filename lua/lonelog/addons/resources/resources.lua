-- Snapshot helpers for the resources status block.

local M = {}

function M.build_block(inv_items, wealth_items, pc_items)
	local parts = {}
	for _, item in ipairs(pc_items or {}) do
		table.insert(parts, item)
	end
	for _, item in ipairs(wealth_items or {}) do
		table.insert(parts, item)
	end
	for _, item in ipairs(inv_items or {}) do
		table.insert(parts, item)
	end
	if #parts == 0 then
		return {}
	end
	return { "[RESOURCES] " .. table.concat(parts, " ") .. " [/RESOURCES]" }
end

function M.collect_items(bufnr)
	bufnr = bufnr or vim.api.nvim_get_current_buf()
	local lines = vim.api.nvim_buf_get_lines(bufnr, 0, -1, false)
	local inv_items, wealth_items, pc_items = {}, {}, {}
	for _, line in ipairs(lines) do
		for tag_type, content in line:gmatch("%[([%a]+):([^%]]+)%]") do
			if tag_type == "Inv" then
				table.insert(inv_items, "[" .. tag_type .. ":" .. content .. "]")
			elseif tag_type == "Wealth" then
				table.insert(wealth_items, "[" .. tag_type .. ":" .. content .. "]")
			elseif tag_type == "PC" then
				table.insert(pc_items, "[" .. tag_type .. ":" .. content .. "]")
			end
		end
	end
	return inv_items, wealth_items, pc_items
end

function M.insert_block()
	local bufnr = vim.api.nvim_get_current_buf()
	local cursor = vim.api.nvim_win_get_cursor(0)
	local inv_items, wealth_items, pc_items = M.collect_items(bufnr)
	local block = M.build_block(inv_items, wealth_items, pc_items)
	if #block == 0 then
		vim.notify("lonelog: No inventory or wealth tags found", vim.log.levels.INFO)
		return
	end
	vim.api.nvim_buf_set_lines(bufnr, cursor[1], cursor[1], false, block)
end

local wealth = require("lonelog.addons.resources.wealth")
local inventory = require("lonelog.addons.resources.inventory")
local slots = require("lonelog.addons.resources.slots")

M.wealth_delta = wealth.wealth_delta
M.inv_delta = inventory.inv_delta
M.item_state = inventory.item_state
M.slot_insert = slots.slot_insert
M.slot_summary = slots.slot_summary

return M

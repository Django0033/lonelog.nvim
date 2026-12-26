-- Optional Snacks picker adapter.
--
-- Snacks is not a dependency: when it is not installed, open() returns false
-- and the picker falls back to the native sidebar.

local M = {}

---@param opts table {title, items, format_item, on_select}
---@return boolean ok, string|nil err
function M.open(opts)
	opts = opts or {}
	local ok, snacks = pcall(require, "snacks")
	if not ok or type(snacks) ~= "table" then
		return false, "snacks unavailable"
	end
	local ok_picker, picker = pcall(function() return snacks.picker end)
	if not ok_picker or not picker or type(picker.pick) ~= "function" then
		return false, "snacks picker unavailable"
	end

	local format_item = opts.format_item or tostring
	local items = opts.items or {}
	local snacks_items = {}
	for _, item in ipairs(items) do
		table.insert(snacks_items, {
			text = format_item(item),
			data = item,
		})
	end

	local ok_open, err = pcall(function()
		picker.pick({
			title = opts.title or "Select",
			items = snacks_items,
			format = "text",
			confirm = function(current_picker, item)
				current_picker:close()
				if item and opts.on_select then
					vim.schedule(function()
						opts.on_select(item.data)
					end)
				end
			end,
		})
	end)
	if not ok_open then
		return false, tostring(err)
	end
	return true
end

return M

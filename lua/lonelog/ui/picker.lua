local M = {}

function M.telescope_pick(items, opts)
	local pickers = require("telescope.pickers")
	local finders = require("telescope.finders")
	local conf = require("telescope.config").values
	local actions = require("telescope.actions")
	local action_state = require("telescope.actions.state")

	pickers.new({}, {
		sorting_strategy = "ascending",
		prompt_title = opts.title or "Select",
		finder = finders.new_table({
			results = items,
			entry_maker = function(item)
				return {
					value = item,
					display = opts.format_item(item),
					ordinal = opts.format_item(item),
				}
			end,
		}),
		sorter = conf.generic_sorter({}),
		attach_mappings = function(prompt_bufnr, map)
			actions.select_default:replace(function()
				actions.close(prompt_bufnr)
				local selection = action_state.get_selected_entry()
				if selection then
					vim.schedule(function()
						opts.on_select(selection.value)
					end)
				end
			end)
			return true
		end,
	}):find()
end

local function open_native(options, items, format_item, on_select)
	require("lonelog.ui.sidebar").open(options.title or "Select", items, {
		format_item = format_item,
		on_select = on_select,
	})
end

local function try_telescope(options, items, format_item, on_select)
	local ok = pcall(M.telescope_pick, items, {
		title = options.title or "Select",
		format_item = format_item,
		on_select = on_select,
	})
	return ok
end

local function try_snacks(options, items, format_item, on_select)
	local ok, result = pcall(function()
		return require("lonelog.ui.snacks").open({
			title = options.title or "Select",
			items = items,
			format_item = format_item,
			on_select = on_select,
		})
	end)
	return ok and result == true
end

-- Pick items using the configured backend (Telescope, Snacks or native)
---@param options table {items, format_item, on_select, title}
function M.pick(options)
	options = options or {}
	local items = options.items or {}
	local format_item = options.format_item or tostring
	local on_select = options.on_select or function() end

	local backend = require("lonelog.config").resolve_picker()
	if backend == "telescope" then
		if try_telescope(options, items, format_item, on_select) then
			return
		end
	elseif backend == "snacks" then
		if try_snacks(options, items, format_item, on_select) then
			return
		end
	end
	open_native(options, items, format_item, on_select)
end

return M

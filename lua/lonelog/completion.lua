local M = {}

-- Cache per buffer: maps bufnr -> { changedtick, names }
-- names is a table of type_key -> name[] (e.g. N -> { "Jonah", "Alice" })
-- every entry also carries the values known for the elements of that type
local cache = {}

-- Offers already shown, per buffer. The TextChangedI fallback uses this to
-- tell an accepted completion apart from a new edit, so accepting a match
-- (or navigating with <C-n>/<C-p>) does not immediately reopen the menu.
local offers = {}

-- The state reached by accepting an offer, per buffer. Repeated fallback
-- events in this exact state stay quiet until the buffer changes again.
local accepted = {}

local function remember_offer(bufnr, row, col, line, startcol, items)
	local base = line:sub(1, startcol - 1)
	local suffix = line:sub(col + 2)
	local lines = {}
	for _, item in ipairs(items) do
		lines[base .. item.word .. suffix] = true
	end
	offers[bufnr] = { row = row, lines = lines }
	accepted[bufnr] = nil
end

function M.refresh_completions(bufnr)
	bufnr = bufnr or 0
	local changedtick = vim.api.nvim_buf_get_changedtick(bufnr)
	local entry = cache[bufnr]
	if entry and changedtick == entry.changedtick then
		return
	end

	local tags_mod = require("lonelog.parsers.tags")
	local tags = tags_mod.parse_tags(bufnr)

	local groups = {}
	for _, tag in ipairs(tags) do
		if tag.name and tag.name ~= "" then
			-- The type is indexed in upper case, the way it is written.
			local type_key = tostring(tag.type):upper()
			groups[type_key] = groups[type_key] or {}
			if not groups[type_key][tag.name] then
				groups[type_key][tag.name] = tag.tags
			end
		end
	end

	-- The values known for every element: its plain values, its categories
	-- with their members and its numeric fields.
	local states = require("lonelog.parsers.tag_state").resolve(tags)
	local values = {}
	for _, state in ipairs(states) do
		local type_key = tostring(state.type):upper()
		values[type_key] = values[type_key] or {}

		local list, seen = {}, {}
		local function add(item)
			if type(item) == "string" and item ~= "" and not seen[item] then
				seen[item] = true
				table.insert(list, item)
			end
		end
		for _, value in ipairs(state.values or {}) do
			add(value)
		end
		for category, members in pairs(state.categories or {}) do
			add(category)
			for _, member in ipairs(members) do
				add(member)
			end
		end
		for field in pairs(state.numerics or {}) do
			add(field)
		end
		table.sort(list)
		values[type_key][state.name] = list
	end

	local fresh = {}
	for type_key, name_map in pairs(groups) do
		local list = {}
		for name in pairs(name_map) do
			table.insert(list, name)
		end
		table.sort(list)
		fresh[type_key] = { names = list, tags_by_name = name_map }
	end
	for type_key, name_map in pairs(values) do
		fresh[type_key] = fresh[type_key] or { names = {}, tags_by_name = {} }
		fresh[type_key].values = name_map
	end

	cache[bufnr] = { changedtick = changedtick, names = fresh }
end

-- The values known for the element being written.
local function value_items(entry, type_key, name, query)
	local known = entry.names[type_key]
	if not known or not known.values then
		return {}
	end

	local list = known.values[name]
	if not list then
		-- The name may be written with another case.
		local lower = name:lower()
		for element, values in pairs(known.values) do
			if element:lower() == lower then
				list = values
				break
			end
		end
	end
	if not list then
		return {}
	end

	local q = query:gsub("%]$", ""):lower()
	local items = {}
	for _, value in ipairs(list) do
		if q == "" or value:lower():find(q, 1, true) then
			table.insert(items, { word = value, menu = name })
		end
	end
	return items
end

function M.complete_tag()
	local cursor = vim.api.nvim_win_get_cursor(0)
	local row, col = cursor[1] - 1, cursor[2]
	local line = vim.api.nvim_buf_get_lines(0, row, row + 1, false)[1]
	if not line then
		return
	end

	local before_cursor = line:sub(1, col + 1)

	-- The tag being written starts at the last bracket before the cursor that
	-- opens a tag.
	local s
	local search_from = 1
	while true do
		local from = before_cursor:find("[", search_from, true)
		if not from then
			break
		end
		if before_cursor:sub(from):match("^%[((#?)[%w]+:)") then
			s = from
		end
		search_from = from + 1
	end
	if not s then
		return
	end
	local rest = before_cursor:sub(s)

	local bufnr = vim.api.nvim_get_current_buf()
	M.refresh_completions(bufnr)

	local entry = cache[bufnr]
	if not entry then
		return
	end

	-- The value position: the text after a pipe belongs to an element.
	local hash, type_key, name, query = rest:match("^%[(#?)([%w]+):([^%|]*)%|(.*)$")
	if hash ~= nil then
		local items = value_items(entry, type_key:upper(), name, query)
		if #items == 0 then
			return
		end
		-- The value starts right after the pipe.
		local pipe = rest:find("|", 1, true)
		remember_offer(bufnr, row, col, line, s + pipe, items)
		vim.fn.complete(s + pipe, items)
		return
	end

	-- The name position.
	local name_hash, name_type, name_query = rest:match("^%[(#?)([%w]+):([^|]*)%s*$")
	if name_hash == nil then
		return
	end
	name_query = name_query:gsub("%]$", "")

	local type_upper = name_type:upper()
	local all = entry.names[type_upper]
	if not all then
		return
	end
	local name_list = all.names
	if #name_list == 0 then
		return
	end

	local q = name_query:lower()
	local matches = {}
	for _, name in ipairs(name_list) do
		if q == "" or name:lower():find(q, 1, true) then
			table.insert(matches, name)
		end
	end

	if #matches == 0 then
		return
	end

	table.sort(matches, function(a, b)
		local al, bl = a:lower(), b:lower()
		if al == q and bl ~= q then
			return true
		end
		if al ~= q and bl == q then
			return false
		end
		if al:sub(1, #q) == q and bl:sub(1, #q) ~= q then
			return true
		end
		if al:sub(1, #q) ~= q and bl:sub(1, #q) == q then
			return false
		end
		return al < bl
	end)

	local items = {}
	for _, name in ipairs(matches) do
		local tag_list = all.tags_by_name[name] or {}
		local menu = #tag_list > 0 and table.concat(tag_list, ", ") or nil
		table.insert(items, { word = name, menu = menu })
	end

	-- startcol: 1-indexed position of first char to replace (right after :)
	-- s = position of [, hash = # or "", type_key = N/L/PC/...
	-- s + #hash + #type_key = position of :
	-- s + #hash + #type_key + 2 = position after : and its following char
	local startcol = s + #name_hash + #name_type + 2
	remember_offer(bufnr, row, col, line, startcol, items)
	vim.fn.complete(startcol, items)
end

function M.try_complete()
	if vim.fn.pumvisible() > 0 then
		return
	end

	local bufnr = vim.api.nvim_get_current_buf()
	local cursor = vim.api.nvim_win_get_cursor(0)
	local row, col = cursor[1] - 1, cursor[2]
	local line = vim.api.nvim_buf_get_lines(0, row, row + 1, false)[1]

	-- The fallback must not reopen a menu the user just accepted.
	local snap = accepted[bufnr]
	if snap and snap.row == row and snap.line == line and snap.col == col then
		return
	end

	local offer = offers[bufnr]
	if offer and offer.row == row and line and offer.lines[line] then
		accepted[bufnr] = { row = row, line = line, col = col }
		offers[bufnr] = nil
		return
	end
	offers[bufnr] = nil
	accepted[bufnr] = nil

	local ok, err = pcall(M.complete_tag)
	if not ok then
		vim.notify("lonelog: Completion error: " .. tostring(err), vim.log.levels.ERROR)
	end
end

return M

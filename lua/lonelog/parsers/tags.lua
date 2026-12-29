local M = {}

-- Map tag type keys to human-readable names
local TAG_TYPES = {
	N = { label = "NPC", plural = "NPCs" },
	L = { label = "Location", plural = "Locations" },
	E = { label = "Event", plural = "Events" },
	PC = { label = "PC", plural = "Player Characters" },
	THREAD = { label = "Thread", plural = "Threads" },
	CLOCK = { label = "Clock", plural = "Clocks" },
	TRACK = { label = "Track", plural = "Tracks" },
	TIMER = { label = "Timer", plural = "Timers" },
	INV = { label = "Inventory", plural = "Inventory" },
	WEALTH = { label = "Wealth", plural = "Wealth" },
	R = { label = "Room", plural = "Rooms" },
	F = { label = "Foe", plural = "Foes" },
}
M.TAG_TYPES = TAG_TYPES

-- Stable order for tag groups in pickers and the group browser.
local TYPE_ORDER = { "N", "L", "E", "PC", "THREAD", "CLOCK", "TRACK", "TIMER", "INV", "WEALTH", "R", "F" }
local TYPE_RANK = {}
for index, key in ipairs(TYPE_ORDER) do
	TYPE_RANK[key] = index
end

local function sorted_summary_keys(summary)
	local keys = {}
	for key in pairs(summary) do
		table.insert(keys, key)
	end
	table.sort(keys, function(a, b)
		local rank_a, rank_b = TYPE_RANK[a], TYPE_RANK[b]
		if rank_a and rank_b then
			return rank_a < rank_b
		end
		if rank_a then
			return true
		end
		if rank_b then
			return false
		end
		return tostring(a) < tostring(b)
	end)
	return keys
end

local function state_index(states)
	local by_key = {}
	for _, state in ipairs(states or {}) do
		by_key[tostring(state.type) .. "\0" .. tostring(state.name)] = state
	end
	return by_key
end

-- Consolidate tag occurrences into one entry per element (type and name).
--
-- The picker navigates elements: one element is one row no matter how many
-- tags mention it. The first occurrence gives the row its line and identity;
-- every occurrence contributes its raw values so search and the state-less
-- display still see all of them. The parsed tags are not mutated.
local function consolidate_tags(tags)
	local entries, by_key = {}, {}
	for _, tag in ipairs(tags or {}) do
		local key = tostring(tag.type) .. "\0" .. tostring(tag.name)
		local entry = by_key[key]
		if not entry then
			entry = {
				type = tag.type,
				type_label = tag.type_label,
				type_text = tag.type_text,
				normalized_type = tag.normalized_type,
				name = tag.name,
				line = tag.line,
				is_reference = tag.is_reference,
				is_multiline = tag.is_multiline or false,
				tags = {},
				changes = {},
				additions = {},
				removals = {},
				counter = tag.counter,
				count = tag.count,
				body = tag.body,
				raw = tag.raw,
			}
			by_key[key] = entry
			table.insert(entries, entry)
		elseif entry.is_reference and not tag.is_reference then
			-- Prefer a definition over a reference for the row identity.
			entry.is_reference = false
			entry.line = tag.line
		end
		entry.is_multiline = entry.is_multiline or tag.is_multiline or false
		for _, value in ipairs(tag.tags or {}) do table.insert(entry.tags, value) end
		for _, value in ipairs(tag.changes or {}) do table.insert(entry.changes, value) end
		for _, value in ipairs(tag.additions or {}) do table.insert(entry.additions, value) end
		for _, value in ipairs(tag.removals or {}) do table.insert(entry.removals, value) end
	end
	return entries
end

local function format_resolved_state(state)
	if type(state) ~= "table" then
		return nil
	end
	local parts = {}
	for _, value in ipairs(state.values or {}) do
		table.insert(parts, tostring(value))
	end
	local categories = {}
	for category in pairs(state.categories or {}) do
		table.insert(categories, category)
	end
	table.sort(categories)
	for _, category in ipairs(categories) do
		local members = state.categories[category] or {}
		if #members > 0 then
			table.insert(parts, category .. ": " .. table.concat(members, ", "))
		else
			table.insert(parts, category)
		end
	end
	local fields = {}
	for field in pairs(state.numerics or {}) do
		table.insert(fields, field)
	end
	table.sort(fields)
	for _, field in ipairs(fields) do
		local value = state.numerics[field]
		local maximum = state.numeric_max and state.numeric_max[field]
		local text = tostring(value)
		if maximum then
			text = text .. "/" .. tostring(maximum)
		end
		table.insert(parts, field .. "=" .. text)
	end
	if type(state.count) == "number" then
		table.insert(parts, "#" .. tostring(state.count))
	end
	if type(state.counter) == "table" then
		local current = state.counter.current or 0
		local text = tostring(current)
		if state.counter.max then
			text = text .. "/" .. tostring(state.counter.max)
		end
		table.insert(parts, "counter " .. text)
	end
	if state.state then
		table.insert(parts, tostring(state.state))
	end
	if #parts == 0 then
		return nil
	end
	return table.concat(parts, ", ")
end

-- The normalised type of every known type: the type as Appendix D section
-- D.5.6 writes it. It is what keeps a clock and an event apart.
local NORMALIZED_TYPES = {
	N = "N",
	L = "L",
	E = "E",
	PC = "PC",
	THREAD = "Thread",
	CLOCK = "Clock",
	TRACK = "Track",
	TIMER = "Timer",
	INV = "INV",
	WEALTH = "WEALTH",
	R = "R",
	F = "F",
}

-- The normalised type of a type key.
---@param type_key string
---@return string
function M.normalized_type(type_key)
	return NORMALIZED_TYPES[type_key] or type_key
end

-- The types that carry a counter.
local PROGRESS_TYPES = {
	CLOCK = true,
	TRACK = true,
	TIMER = true,
}

local function trim(text)
	return (text:gsub("^%s+", ""):gsub("%s+$", ""))
end

-- Split the counter a progress element carries in its name: "Alerta 3/6",
-- "Aire 4", "Sospecha+1" or "Amanecer-1".
-- The counter is returned in the normalised form the resolver reads: an
-- absolute counter carries its current value and its maximum, a relative one
-- carries the delta it adds.
local function split_counter_name(name)
	local label, current, maximum = name:match("^(.-)%s+(%d+)/(%d+)$")
	if label and trim(label) ~= "" then
		return trim(label), { kind = "absolute", current = tonumber(current), max = tonumber(maximum) }
	end
	label, current = name:match("^(.-)%s+(%d+)$")
	if label and trim(label) ~= "" then
		return trim(label), { kind = "absolute", current = tonumber(current) }
	end
	local sign, amount
	label, sign, amount = name:match("^(.-)([+-])(%d+)$")
	if label and trim(label) ~= "" then
		local delta = tonumber(amount)
		if sign == "-" then delta = -delta end
		return trim(label), { kind = "relative", delta = delta }
	end
	return name, nil
end

-- The text a counter is written with, the way the pickers show it.
---@param counter table|nil
---@return string|nil
function M.counter_text(counter)
	if type(counter) ~= "table" then return nil end
	if counter.kind == "relative" then
		local delta = counter.delta or 0
		return (delta < 0 and "-" or "+") .. tostring(math.abs(delta))
	end
	local text = tostring(counter.current or 0)
	if counter.max then text = text .. "/" .. tostring(counter.max) end
	return text
end

-- Parse all Lonelog tags from a buffer
---@param bufnr number|nil Buffer number (default:current)
---@return table Array of parsed tags
function M.parse_tags(bufnr)
	bufnr = bufnr or vim.api.nvim_get_current_buf()
	return M.parse_lines(vim.api.nvim_buf_get_lines(bufnr, 0, -1, false))
end

-- Parse the Lonelog tags of a list of lines.
---@param lines string[]
---@return table Array of parsed tags
function M.parse_lines(lines)
	local tags = {}
	local i = 1
	while i <= #lines do
		local line = lines[i]

		-- Check for multi-line tag start: line has [TYPE: but no ]
		if line:match("^%[[%#]?%w+:") and not line:match("%]") then
			local ml_lines = { line }
			local j = i + 1
			local found_close = false
			while j <= #lines do
				table.insert(ml_lines, lines[j])
				if lines[j]:match("^%s*%]%s*$") then
					found_close = true
					break
				end
				j = j + 1
			end

			if found_close then
				local raw = table.concat(ml_lines, "\n")
				local parsed = M.parse_tag(raw, i)
				if parsed then
					table.insert(tags, parsed)
				end
				i = j
			end
		else
			-- Single-line tag matching
			for match in line:gmatch("%[[%#]?%w+:%s*[^%]]+%]") do
				local parsed = M.parse_tag(match, i)
				if parsed then
					table.insert(tags, parsed)
				end
			end
		end

		i = i + 1
	end
	return tags
end

-- Normalize multi-line tag format to single-line:
-- [N:Name\n  | content1\n  | content2\n] -> [N:Name|content1|content2]
function M._normalize_multiline(raw)
	local first = raw:match("^%[(.-)%s*\n")
	if not first then
		return raw
	end
	local pipes = {}
	for line in raw:gmatch("[^\n]+") do
		local content = line:match("^%s*|%s*(.-)%s*$")
		if content and content ~= "" then
			table.insert(pipes, content)
		end
	end
	if #pipes == 0 then
		return "[" .. first .. "]"
	end
	return "[" .. first .. "|" .. table.concat(pipes, "|") .. "]"
end

-- Parse a single tag string into an object
-- raw: the raw tag text like "[N:Jonah|friendly]" or multi-line content
-- line_num: line number where tag appears
--
-- The type is the normalised one: an event written with a counter is the
-- deprecated clock shape of Appendix E section E.3, so it is read as a clock.
-- The name never carries the counter, and the deprecated shapes a name may
-- carry are split out and read with their current meaning.
function M.parse_tag(raw, line_num)
	-- Normalize multi-line to single-line format
	local is_multiline = raw:match("\n") ~= nil
	if is_multiline then
		raw = M._normalize_multiline(raw)
	end

	-- Check if it's a reference tag (starts with [#)
	local is_ref = raw:match("%[[%#]?") == "[#"
	-- Remove brackets
	local content = raw:gsub("^%[[%#]?", ""):gsub("%]$", "")
	-- Get the tag type (first word before colon). A type the plugin does not
	-- know is still a tag: it is read as a tag whose type is that name.
	local type_text = content:match("^(%w+)")
	if not type_text then
		return nil
	end
	local known_type = TAG_TYPES[type_text:upper()]
	local type_key = known_type and type_text:upper() or type_text
	-- Get everything after the type
	local rest = content:sub(#type_text + 2)
	-- Split the name from the values by the first pipe
	local name, body = rest:match("^([^%|]+)%|(.*)$")
	if not name then
		name = rest
		body = ""
	end
	name = trim(name)
	-- The name is mandatory
	if name == "" then
		return nil
	end

	local tag_value = require("lonelog.parsers.tag_value")
	local counter, embedded

	if PROGRESS_TYPES[type_key] then
		-- The name of a progress element carries the counter.
		local base, parsed = split_counter_name(name)
		name = base
		counter = parsed
	elseif type_key == "E" then
		-- The deprecated clock shape: an event written with a counter is a
		-- clock, so it is read as one.
		local base, parsed = split_counter_name(name)
		if parsed then
			name = base
			counter = parsed
			type_key = "CLOCK"
			known_type = TAG_TYPES.CLOCK
		end
	else
		-- The name of the other elements may carry a deprecated shape: a count,
		-- an arithmetic amount or a total without an owner.
		local base, value = tag_value.split_deprecated_name(name, type_key)
		name = base
		embedded = value
	end

	-- Parse the values of the tag, in the order they are written
	local values = tag_value.parse_values(body, { type = type_key })
	if embedded then
		table.insert(values, 1, embedded)
	end

	-- Parse tags into categories
	local tags, changes, adds, removes = {}, {}, {}, {}
	for t in body:gmatch("[^%|]+") do
		local tag = trim(t)
		if tag:match("→") then
			table.insert(changes, tag) -- Change tracking
		elseif tag:match("^%+") then
			table.insert(adds, tag) -- Addition
		elseif tag:match("^%-") then
			table.insert(removes, tag) -- Removal
		else
			table.insert(tags, tag)
		end
	end
	-- The counter stays visible among the values, next to the normalised form
	local counter_text = M.counter_text(counter)
	if counter_text then
		table.insert(tags, 1, counter_text)
	end

	return {
		type = type_key,
		type_label = known_type and known_type.label or type_text,
		type_text = type_text,
		normalized_type = M.normalized_type(type_key),
		name = name,
		tags = tags,
		changes = changes,
		additions = adds,
		removals = removes,
		values = values,
		counter = counter,
		count = embedded and embedded.kind == "count_set" and embedded.amount or nil,
		body = body,
		is_reference = is_ref,
		is_multiline = is_multiline or false,
		line = line_num,
		raw = raw,
	}
end

-- Format tag for display in picker
function M.format_tag_display(tag, state)
	local parts =
		{ "L" .. tag.line .. " | " .. (tag.is_reference and "#" or "") .. "[" .. tag.type .. "] " .. tag.name }
	local state_text = format_resolved_state(state)
	if state_text then
		table.insert(parts, " | state: " .. state_text)
	else
		-- Without a resolved state the raw values are the only content; with
		-- one they are already represented there and repeating them would
		-- duplicate values such as status:alert in the same row.
		if tag.is_multiline and #tag.tags > 0 then
			table.insert(parts, "\n" .. string.rep(" ", 8) .. "├─ " .. table.concat(tag.tags, "\n" .. string.rep(" ", 8) .. "├─ "))
		end
		if not tag.is_multiline and #tag.tags > 0 then
			table.insert(parts, " | " .. table.concat(tag.tags, ", "))
		end
		if #tag.changes > 0 then
			table.insert(parts, " | " .. table.concat(tag.changes, ", "))
		end
		if #tag.additions > 0 then
			table.insert(parts, " | " .. table.concat(tag.additions, ", "))
		end
		if #tag.removals > 0 then
			table.insert(parts, " | " .. table.concat(tag.removals, ", "))
		end
	end
	return table.concat(parts, "")
end

-- Count tags by unique name
function M.tags_summary(tags)
	local s = {}
	local seen = {}
	for _, t in ipairs(tags) do
		local known = TAG_TYPES[t.type]
		-- A type the plugin does not know is still a tag: it is counted
		-- under its own name.
		s[t.type] = s[t.type] or { label = known and known.plural or t.type, count = 0 }
		local key = (t.name or ""):lower()
		seen[t.type] = seen[t.type] or {}
		if not seen[t.type][key] then
			seen[t.type][key] = true
			s[t.type].count = s[t.type].count + 1
		end
	end
	return s
end

-- Show picker for navigating tags
function M.show_tags_picker()
	local bufnr = vim.api.nvim_get_current_buf()
	local name = vim.api.nvim_buf_get_name(bufnr)
	if name == "" then
		vim.notify("lonelog: No file name", vim.log.levels.WARN)
		return
	end
	local cached = require("lonelog.cache").get(bufnr)
	local file_tags = cached.tags
	if #file_tags == 0 then
		vim.notify("lonelog: No tags found", vim.log.levels.INFO)
		return
	end
	table.sort(file_tags, function(a, b)
		return a.line < b.line
	end)

	-- Use the native browser only when the native picker is selected.
	if require("lonelog.config").resolve_picker() == "native" then
		M.show_tags_browser(file_tags, cached.states)
		return
	end

	-- Build type filter picker
	local states_by_key = state_index(cached.states)
	local entries = consolidate_tags(file_tags)
	local summary = M.tags_summary(file_tags)
	local type_items, key_by_label = {}, {}
	local total_unique = 0
	for _, v in pairs(summary) do
		total_unique = total_unique + v.count
	end
	table.insert(type_items, "All Tags (" .. total_unique .. ")")
	key_by_label["All Tags (" .. total_unique .. ")"] = "all"
	for _, k in ipairs(sorted_summary_keys(summary)) do
		local v = summary[k]
		local label = v.label .. " (" .. v.count .. ")"
		table.insert(type_items, label)
		key_by_label[label] = k
	end
	local ui_pick = require("lonelog.ui").pick
	ui_pick({
		title = "Filter by Type",
		items = type_items,
		format_item = function(item) return item end,
		on_select = function(choice)
			if not choice then
				return
			end
			local key = key_by_label[choice]
			local filtered = key == "all" and entries
				or vim.tbl_filter(function(t)
					return t.type == key
				end, entries)
			local items = {}
			for _, t in ipairs(filtered) do
				local state = states_by_key[tostring(t.type) .. "\0" .. tostring(t.name)]
				table.insert(items, { tag = t, display = M.format_tag_display(t, state) })
			end
			ui_pick({
				title = "Lonelog Tags",
				items = items,
				format_item = function(item) return item.display end,
				on_select = function(c)
					if c then
						vim.api.nvim_win_set_cursor(0, { c.tag.line, 0 })
					end
				end,
			})
		end,
	})
end

local buf_util = require("lonelog.ui.buffer")

function M.show_tags_browser(all_tags, states)
	if states == nil then
		local ok, cached = pcall(function()
			return require("lonelog.cache").get(vim.api.nvim_get_current_buf())
		end)
		states = ok and type(cached) == "table" and cached.states or {}
	end
	local states_by_key = state_index(states)
	local entries = consolidate_tags(all_tags)
	local summary = M.tags_summary(all_tags)
	local groups = {}
	local total_unique = 0
	for _, v in pairs(summary) do
		total_unique = total_unique + v.count
	end
	table.insert(groups, {
		label = "All Tags (" .. total_unique .. ")",
		name = "All Tags",
		items = entries,
	})
	for _, k in ipairs(sorted_summary_keys(summary)) do
		local v = summary[k]
		local filtered = vim.tbl_filter(function(t) return t.type == k end, entries)
		table.insert(groups, {
			label = v.label .. " (" .. v.count .. ")",
			name = v.label,
			items = filtered,
		})
	end

	buf_util.open_group_browser({
		title = "Lonelog Tags",
		groups = groups,
		format_item = function(tag)
			return M.format_tag_display(tag, states_by_key[tostring(tag.type) .. "\0" .. tostring(tag.name)])
		end,
		on_select = function(tag)
			vim.api.nvim_win_set_cursor(0, { tag.line, 0 })
		end,
		group_filter = function(items, query)
			local q = query:lower()
			return vim.tbl_filter(function(t)
				if t.name and t.name:lower():find(q, 1, true) then
					return true
				end
				for _, tag in ipairs(t.tags or {}) do
					if tag:lower():find(q, 1, true) then
						return true
					end
				end
				return false
			end, items)
		end,
	})
end

-- Native sidebar picker for tags
return M

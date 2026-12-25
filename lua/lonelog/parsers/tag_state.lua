-- The state resolver of a Lonelog tag.
--
-- A pure function over tables: it reads the parsed tags in document order and
-- resolves, for every element they mention, the state that the tags describe.
-- The plain values, the categories with their members, the numeric fields, the
-- count, the counter of a progress element and the single state of a thread.
-- Later tags accumulate over earlier ones (Appendix D section D.5.4).
--
-- It never touches the buffer, the Neovim API or any global state, so it can
-- be tested without a single mock.

local M = {}

-- U+2192 RIGHTWARDS ARROW: the unicode arrow of a replacement.
local RIGHT_ARROW = "\226\134\146"

-- The types that carry a counter.
local PROGRESS_TYPES = { CLOCK = true, TRACK = true, TIMER = true }

local function trim(text)
	return (text:gsub("^%s+", ""):gsub("%s+$", ""))
end

-- A state with every field of the shape, empty.
local function new_state(type_, name)
	return {
		type = type_,
		name = name,
		values = {},
		categories = {},
		numerics = {},
		numeric_max = {},
		mention_count = 0,
		lines = {},
		-- True while the plain values known about the element come only from
		-- the deprecated single-value shape of Appendix E section E.3: a plain
		-- value where the tag now expects a category. It is the scope of the
		-- slot: a plain value written in that shape replaces the value known,
		-- any other plain value accumulates.
		single_value_slot = true,
	}
end

-- The value model reports the deprecated single-value shape: the value is a
-- plain value where the tag expected a category, so it carries the flag and
-- the name of the shape it was read from.
local function is_deprecated_shape(value)
	return value.deprecated == true and type(value.deprecated_shape) == "string"
end

-- Add a value to a list, unless it is already there.
local function add_unique(list, value)
	for _, item in ipairs(list) do
		if item == value then return end
	end
	table.insert(list, value)
end

-- Take a value out of a list.
local function remove_from(list, value)
	for index, item in ipairs(list) do
		if item == value then
			table.remove(list, index)
			return true
		end
	end
	return false
end

-- Split a text that carries a replacement: old>new, old->new or old→new.
local function split_replacement(text)
	local old, new = text:match("^(.-)%->%s*(.-)$")
	if not old then old, new = text:match("^(.-)" .. RIGHT_ARROW .. "%s*(.-)$") end
	if not old then old, new = text:match("^(.-)%>%s*(.-)$") end
	if not old then return nil, nil end
	old, new = trim(old), trim(new)
	if old == "" or new == "" then return nil, nil end
	return old, new
end

-- The counter a progress element carries in its name: "Alerta 3/6", "Aire 4",
-- "Sospecha+1" or "Amanecer-1".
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
		return trim(label), { kind = "relative", delta = sign == "-" and -delta or delta }
	end
	return name, nil
end

-- The values of a tag that does not carry them parsed.
local function values_from_raw(raw, type_key)
	local body = type(raw) == "string" and raw:match("%|([^%]]*)") or nil
	if not body then return {} end
	return require("lonelog.parsers.tag_value").parse_values(body, { type = type_key })
end

-- Read the tag: its type, its name, its values and the counter it carries.
local function prepare_tag(tag)
	local tag_value = require("lonelog.parsers.tag_value")
	local type_key = tostring(tag.type or ""):upper()
	local name = tag.name or ""
	local counter, embedded = tag.counter, nil

	if PROGRESS_TYPES[type_key] then
		-- The name of a progress element carries the counter.
		local base, parsed = split_counter_name(name)
		name, counter = base, counter or parsed
	else
		-- The name of the other elements may carry a deprecated shape: a count,
		-- an arithmetic amount or a total without an owner.
		local base, value = tag_value.split_deprecated_name(name, type_key)
		name, embedded = base, value
	end

	local values = type(tag.values) == "table" and tag.values or values_from_raw(tag.raw, type_key)
	return {
		type = tag.type,
		type_key = type_key,
		name = name,
		values = values,
		counter = counter,
		embedded = embedded,
		count = tag.count,
		line = tag.line,
	}
end

-- Apply the counter of a tag to the state.
local function apply_counter(state, counter)
	if type(counter) ~= "table" then return end
	if counter.kind == "relative" then
		local delta = counter.delta
		if type(delta) ~= "number" then delta = type(counter.amount) == "number" and counter.amount or 0 end
		local previous = state.counter or {}
		state.counter = { current = (previous.current or 0) + delta, max = previous.max }
	else
		local current = counter.current
		state.counter = { current = type(current) == "number" and current or 0, max = counter.max }
	end
end

-- Apply a category value: it replaces what the category held, unless one of
-- its members carries a replacement, which replaces that member instead.
local function apply_category(state, value)
	local members = value.members or {}
	local carries_replacement = false
	for _, member in ipairs(members) do
		if split_replacement(member) then carries_replacement = true end
	end

	if not carries_replacement then
		local copy = {}
		for index, member in ipairs(members) do
			copy[index] = member
		end
		state.categories[value.category] = copy
		return
	end

	local category = state.categories[value.category] or {}
	for _, member in ipairs(members) do
		local old, new = split_replacement(member)
		if old then
			local replaced = false
			for index, current in ipairs(category) do
				if current == old then
					category[index] = new
					replaced = true
				end
			end
			if not replaced then table.insert(category, new) end
		else
			table.insert(category, member)
		end
	end
	state.categories[value.category] = category
end

---Apply one value to one state.
---
---The effect of every kind is the one Appendix D section D.5.4 gives it: a
---plain value adds a value, a removal takes one out, a replacement replaces
---one, a category value replaces what the category held, a category addition
---and removal work inside it, a numeric set fixes a field, a numeric
---adjustment changes it, a count set fixes the count, a count adjustment
---changes it, and a thread state replaces the single state of the thread.
---@param state table
---@param value table
---@return table state
function M.apply_value(state, value)
	if type(value) ~= "table" then return state end
	local kind = value.kind

	if kind == "plain" then
		-- The deprecated single-value slot: a plain value replaces the only
		-- value known when the value in hand is the deprecated shape and the
		-- plain values known so far come only from that shape.
		local deprecated = is_deprecated_shape(value)
		if deprecated and state.single_value_slot and #state.values == 1 then
			state.values[1] = value.value
			state.single_value_slot = true
		else
			add_unique(state.values, value.value)
			state.single_value_slot = state.single_value_slot and deprecated
		end
	elseif kind == "plain_add" then
		-- An explicit addition always accumulates, in the slot case as much as
		-- in the accumulation case, so it ends the slot.
		add_unique(state.values, value.value)
		state.single_value_slot = false
	elseif kind == "removal" then
		if not remove_from(state.values, value.value) then
			for _, members in pairs(state.categories) do
				if remove_from(members, value.value) then break end
			end
		end
	elseif kind == "replacement" then
		local replaced = false
		for index, current in ipairs(state.values) do
			if current == value.old then
				state.values[index] = value.new
				replaced = true
			end
		end
		if not replaced then add_unique(state.values, value.new) end
		-- The value that comes in is not from the deprecated shape.
		state.single_value_slot = false
	elseif kind == "category" then
		apply_category(state, value)
		state.single_value_slot = false
	elseif kind == "category_add" then
		local category = state.categories[value.category] or {}
		for _, member in ipairs(value.members or {}) do
			add_unique(category, member)
		end
		state.categories[value.category] = category
		state.single_value_slot = false
	elseif kind == "category_remove" then
		local category = state.categories[value.category] or {}
		for _, member in ipairs(value.members or {}) do
			remove_from(category, member)
		end
		state.categories[value.category] = category
		state.single_value_slot = false
	elseif kind == "numeric_set" then
		if value.field then
			state.numerics[value.field] = value.amount
			if value.max then state.numeric_max[value.field] = value.max end
		end
	elseif kind == "numeric_adjust" then
		if value.field and type(value.amount) == "number" then
			local current = state.numerics[value.field]
			state.numerics[value.field] = (type(current) == "number" and current or 0) + value.amount
		end
	elseif kind == "count_set" then
		if type(value.amount) == "number" then state.count = value.amount end
	elseif kind == "count_adjust" then
		if type(value.amount) == "number" then
			local current = state.count
			state.count = (type(current) == "number" and current or 0) + value.amount
		end
	elseif kind == "thread_state" then
		state.state = value.new
	end

	return state
end

---Resolve the state of every element mentioned by the tags.
---
---The tags are applied in document order: a later tag is applied on top of the
---state built from the earlier ones, so the tags accumulate.
---@param tags table[] the parsed tags, in document order
---@return table[] the resolved states, in first-mention order
function M.resolve(tags)
	if type(tags) ~= "table" then return {} end

	local states, order = {}, {}

	for _, tag in ipairs(tags) do
		if type(tag) == "table" and not tag.is_reference then
			local prepared = prepare_tag(tag)
			local key = prepared.type_key .. "\0" .. prepared.name

			local state = states[key]
			if not state then
				state = new_state(prepared.type, prepared.name)
				states[key] = state
				table.insert(order, key)
			end

			local line = type(prepared.line) == "number" and prepared.line or 0
			if state.first_seen == nil or line < state.first_seen then state.first_seen = line end
			if state.last_seen == nil or line > state.last_seen then state.last_seen = line end
			state.mention_count = state.mention_count + 1
			table.insert(state.lines, line)

			apply_counter(state, prepared.counter)
			if prepared.embedded then M.apply_value(state, prepared.embedded) end
			if type(prepared.count) == "number" then state.count = prepared.count end
			for _, value in ipairs(prepared.values) do
				M.apply_value(state, value)
			end
		end
	end

	local resolved = {}
	for _, key in ipairs(order) do
		table.insert(resolved, states[key])
	end
	return resolved
end

return M

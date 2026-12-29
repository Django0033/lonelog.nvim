-- Fixture reader, comparison helper and reporter for the Lonelog
-- specification conformance harness.
--
-- Fixture format (see tests/fixtures/*.md):
--
--   ### <entry-id>
--   source: <spec section>
--   expect: now | later
--   category: dice | dice-line | tag | scene | table | prose
--   input: <literal line or expression>
--   <key>: <expected value>
--
-- An entry may repeat its `input:` line to describe a sequence of input
-- lines (for example two tags of the same element). The adapter receives the
-- list of lines in order instead of a single string.
--
-- Expected value conventions:
--   * a list is written comma separated: "rolls: 4, 3"
--   * "nil" means the component must be absent
--   * a leading "~" means the component must contain the rest of the value
--   * the "count." prefix asks for the length of a list component
--
-- This file is only used by the conformance test scripts. It is not required
-- by any production source code.

local M = {}

--- Keys whose list value is compared without taking the order into account.
M.ORDER_INSENSITIVE_KEYS = {
	["context.help"] = true,
	["context.hinder"] = true,
}

--- Keys that are metadata of the entry itself, not expected components.
local RESERVED_KEYS = {
	source = true,
	expect = true,
	category = true,
	input = true,
}

--- Split a comma separated list value into its parts.
--- @param value string
--- @return string[]
local function split_list(value)
	local parts = {}
	for part in value:gmatch("([^,]+)") do
		table.insert(parts, (part:gsub("^%s+", ""):gsub("%s+$", "")))
	end
	return parts
end

--- Join a list into the canonical comma separated representation.
--- @param list table
--- @return string
local function join_list(list)
	local parts = {}
	for _, value in ipairs(list) do
		table.insert(parts, tostring(value))
	end
	return table.concat(parts, ", ")
end

--- Resolve a dotted path inside a table.
--- Numeric segments index arrays.
--- @param root table|nil
--- @param path string
--- @return any
local function resolve(root, path)
	local current = root
	for segment in path:gmatch("[^.]+") do
		if type(current) ~= "table" then
			return nil
		end
		local index = tonumber(segment)
		if index ~= nil then
			-- Numeric segments index arrays and are zero based.
			local value = rawget(current, index + 1)
			if value ~= nil then
				current = value
			else
				current = current[segment]
			end
		else
			current = current[segment]
		end
	end
	return current
end

--- Describe a value for the failure report.
--- @param value any
--- @return string
local function describe(value)
	if type(value) == "table" then
		return "{" .. join_list(value) .. "}"
	end
	if value == nil then
		return "nil"
	end
	return tostring(value)
end

--- Compare a single expected value with an actual component.
--- @param want string Expected value, verbatim from the fixture
--- @param got any Actual component
--- @param key string Dotted key path, used for the order sensitivity
--- @return boolean
local function compare_value(want, got, key)
	if want == "nil" then
		return got == nil
	end
	if want:sub(1, 1) == "~" then
		if got == nil then
			return false
		end
		return tostring(got):find(want:sub(2), 1, true) ~= nil
	end
	if type(got) == "table" then
		local parts = split_list(want)
		if #parts == #got then
			local actual = {}
			for index, value in ipairs(got) do
				actual[index] = tostring(value)
			end
			if M.ORDER_INSENSITIVE_KEYS[key] then
				table.sort(actual)
				table.sort(parts)
			end
			for index = 1, #parts do
				if actual[index] ~= parts[index] then
					return false
				end
			end
			return true
		end
		return join_list(got) == want
	end
	if got == nil then
		return false
	end
	return tostring(got) == want
end

--- Compare an expected component map with the actual parsed table.
--- @param expected table Map of dotted key path to expected value
--- @param actual table Parsed component table
--- @return boolean ok, string[] diffs
function M.compare(expected, actual)
	local diffs = {}
	local keys = {}
	for key in pairs(expected) do
		table.insert(keys, key)
	end
	table.sort(keys)

	for _, key in ipairs(keys) do
		local want = expected[key]
		if key:sub(1, 6) == "count." then
			local list = resolve(actual, key:sub(7))
			if type(list) ~= "table" then
				table.insert(diffs, string.format("%s: expected a list of %s items, got %s", key, want, describe(list)))
			elseif tostring(#list) ~= tostring(want) then
				table.insert(diffs, string.format("%s: expected %s items, got %d", key, want, #list))
			end
		else
			local got = resolve(actual, key)
			if not compare_value(want, got, key) then
				table.insert(diffs, string.format("%s: expected %s, got %s", key, want, describe(got)))
			end
		end
	end

	return #diffs == 0, diffs
end

--- Parse a fixture file into a list of entries.
--- @param path string Path of the fixture file
--- @return table[] entries
function M.read_fixture(path)
	local handle = assert(io.open(path, "r"), "cannot open fixture: " .. path)
	local lines = {}
	for line in handle:lines() do
		table.insert(lines, line)
	end
	handle:close()

	local entries = {}
	local current = nil

	for _, line in ipairs(lines) do
		local id = line:match("^###%s+(%S+)%s*$")
		if id then
			if current then
				table.insert(entries, current)
			end
			current = { id = id, expected = {}, inputs = {} }
		elseif current then
			if line:sub(1, 6) == "input:" then
				local value = line:sub(7)
				if value:sub(1, 1) == " " then
					value = value:sub(2)
				end
				current.input = value
				table.insert(current.inputs, value)
			else
				local key, value = line:match("^(.-):%s+(.*)$")
				if key and not RESERVED_KEYS[key] then
					current.expected[key] = value
				elseif key == "source" then
					current.source = value
				elseif key == "expect" then
					current.expect = value
				elseif key == "category" then
					current.category = value
				end
			end
		end
	end

	if current then
		table.insert(entries, current)
	end

	return entries
end

--- Print one line per entry and return the counters.
--- @param results table[] Array of { id, category, status, note, diffs }
--- @return table counts
function M.report(results)
	local counts = { total = #results, passed = 0, pending = 0, failed = 0 }
	local pending_categories = {}
	local seen = {}

	for _, result in ipairs(results) do
		local category = result.category or "?"
		if result.status == "PASS" then
			counts.passed = counts.passed + 1
			print(string.format("PASS    %s [%s]", result.id, category))
		elseif result.status == "PENDING" then
			counts.pending = counts.pending + 1
			print(string.format("PENDING %s [%s] - %s", result.id, category, result.note or "not implemented yet"))
			if not seen[category] then
				seen[category] = true
				table.insert(pending_categories, category)
			end
		else
			counts.failed = counts.failed + 1
			print(string.format("FAIL    %s [%s]", result.id, category))
			for _, diff in ipairs(result.diffs or {}) do
				print("         " .. diff)
			end
		end
	end

	print("")
	print(string.format("total entries: %d", counts.total))
	print(string.format("PASS: %d", counts.passed))
	print(string.format("PENDING: %d", counts.pending))
	print(string.format("FAIL: %d", counts.failed))
	if #pending_categories > 0 then
		print("pending categories: " .. table.concat(pending_categories, ", "))
	else
		print("pending categories: none")
	end

	return counts
end

return M

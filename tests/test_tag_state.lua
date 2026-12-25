#!/usr/bin/env lua
-- Test script for the tag state resolver (lua/lonelog/parsers/tag_state.lua).
-- The module is pure: tables in, resolved states out. No Neovim API, no mocks.

package.path = package.path .. ";./lua/?.lua"

local tag_value = require("lonelog.parsers.tag_value")
local tag_state = require("lonelog.parsers.tag_state")

local passed, failed = 0, 0

-- U+00D7 MULTIPLICATION SIGN: the character that writes a count.
local MULT = "\195\151"

local function check(name, fn)
	local ok, msg = pcall(fn)
	if ok then
		print(string.format("PASS [%s]", name))
		passed = passed + 1
	else
		print(string.format("FAIL [%s] %s", name, tostring(msg)))
		failed = failed + 1
	end
end

local function expect(got, want, what)
	if got ~= want then
		error(string.format("%s: got %s, expected %s", what, tostring(got), tostring(want)), 0)
	end
end

local function expect_list(got, want, what)
	if type(got) ~= "table" then
		error(string.format("%s: expected a list, got %s", what, type(got)), 0)
	end
	expect(#got, #want, what .. " length")
	for i = 1, #want do
		expect(got[i], want[i], string.format("%s[%d]", what, i))
	end
end

-- Build a tag the way the adapter does: a type, a name and the values.
local function tag(type_, name, values_text, line)
	return {
		type = type_,
		name = name,
		values = tag_value.parse_values(values_text or "", { type = type_ }),
		line = line or 1,
	}
end

-- Resolve the tags of a case: every spec is {type, name, values, line}.
local function resolve(specs)
	local tags = {}
	for index, spec in ipairs(specs) do
		tags[index] = tag(spec[1], spec[2], spec[3], spec[4])
	end
	return tag_state.resolve(tags)
end

-- The state of an element.
local function state_of(states, type_, name)
	for _, state in ipairs(states) do
		if state.type == type_ and state.name == name then return state end
	end
	error(string.format("no state for %s:%s", tostring(type_), tostring(name)), 0)
end

-- A field of a state, by its path: "values", "numerics.HP", "categories.status".
local function at(state, path)
	local value = state
	for key in path:gmatch("[^.]+") do value = value[key] end
	return value
end

-- A list field of the state of an element.
local function expect_at(states, type_, name, path, want)
	expect_list(at(state_of(states, type_, name), path), want, path)
end

print("Testing the tag state resolver:")
print("==============================")

-- The shape of the state and the occurrence metadata

check("the state of an element", function()
	local states = tag_state.resolve({ tag("N", "Jonah", "friendly|wounded"), tag("PC", "Jonah", "HP 8") })
	expect(#states, 2, "state count")
	expect(states[1].type, "N", "first type")
	expect(states[1].name, "Jonah", "first name")
	expect(states[2].type, "PC", "second type")
	expect(states[2].name, "Jonah", "second name")
end)

check("the state carries the occurrence metadata", function()
	local states = resolve({ { "N", "Elara", "friendly", 6 }, { "N", "Elara", "injured", 7 }, { "N", "Elara", "captured", 18 } })
	local state = state_of(states, "N", "Elara")
	expect(state.first_seen, 6, "first_seen")
	expect(state.last_seen, 18, "last_seen")
	expect(state.mention_count, 3, "mention_count")
	expect_list(state.lines, { 6, 7, 18 }, "lines")
end)

check("the state has the documented shape", function()
	local state = state_of(resolve({ { "N", "Jonah", "friendly" } }), "N", "Jonah")
	expect(type(state.values), "table", "values")
	expect(type(state.categories), "table", "categories")
	expect(type(state.numerics), "table", "numerics")
	expect(type(state.numeric_max), "table", "numeric_max")
	expect(state.count, nil, "count")
	expect(state.counter, nil, "counter")
	expect(state.state, nil, "thread state")
end)

-- The plain values of an element: the tags, the values it must hold, the element.

local VALUE_CASES = {
	{ "a later tag adds a value", { { "N", "Jonah", "friendly|injured" }, { "N", "Jonah", "captured" } }, { "friendly", "injured", "captured" }, "N", "Jonah" },
	{ "a later tag removes a value", { { "N", "Jonah", "friendly|injured" }, { "N", "Jonah", "-injured" } }, { "friendly" }, "N", "Jonah" },
	{ "a later tag replaces a value", { { "N", "Jonah", "friendly|injured" }, { "N", "Jonah", "friendly>hostile" } }, { "hostile", "injured" }, "N", "Jonah" },
	{ "a plain value is added once", { { "N", "Jonah", "friendly" }, { "N", "Jonah", "friendly" } }, { "friendly" }, "N", "Jonah" },
	{ "removing an unknown value changes nothing", { { "N", "Jonah", "friendly" }, { "N", "Jonah", "-captured" } }, { "friendly" }, "N", "Jonah" },
	{ "replacing an unknown value adds the new one", { { "N", "Jonah", "friendly" }, { "N", "Jonah", "hostile>wary" } }, { "friendly", "wary" }, "N", "Jonah" },
	{ "a category value replaces the category", { { "N", "Guardia", "status:alert|armed" }, { "N", "Guardia", "status:unconscious" } }, { "armed" }, "N", "Guardia" },
	{ "the deprecated sequence replaces the value", { { "N", "Guard", "alert" }, { "N", "Guard", "unconscious" } }, { "unconscious" }, "N", "Guard" },
	{ "the accumulation case still adds", { { "N", "Jonah", "friendly|injured" }, { "N", "Jonah", "captured" } }, { "friendly", "injured", "captured" }, "N", "Jonah" },
	{ "an explicit addition adds even in the slot case", { { "N", "Guard", "alert" }, { "N", "Guard", "+unconscious" } }, { "alert", "unconscious" }, "N", "Guard" },
	{ "an explicit category ends the slot", { { "N", "Jonah", "friendly" }, { "N", "Jonah", "status:alert" }, { "N", "Jonah", "captured" } }, { "friendly", "captured" }, "N", "Jonah" },
	{ "a single plain value of another type accumulates", { { "L", "Faro", "ruinado" }, { "L", "Faro", "tormenta" } }, { "ruinado", "tormenta" }, "L", "Faro" },
	{ "a single plain value of a player character accumulates", { { "PC", "Alex", "alert" }, { "PC", "Alex", "wary" } }, { "alert", "wary" }, "PC", "Alex" },
	{ "an unknown value resolves", { { "N", "Jonah", "!odd" } }, { "!odd" }, "N", "Jonah" },
}

for _, case in ipairs(VALUE_CASES) do
	check(case[1], function()
		expect_at(resolve(case[2]), case[4], case[5], "values", case[3])
	end)
end

-- The members of a category of an element.

local CATEGORY_CASES = {
	{ "a later tag replaces the value of a category", { { "N", "Guardia", "status:alert" }, { "N", "Guardia", "status:unconscious" } }, { "unconscious" }, "N", "Guardia" },
	{ "a category value replaces the category", { { "N", "Guardia", "status:alert|armed" }, { "N", "Guardia", "status:unconscious" } }, { "unconscious" }, "N", "Guardia" },
	{ "a category addition keeps the previous members", { { "N", "Guardia", "status:alert" }, { "N", "Guardia", "status:+armed" } }, { "alert", "armed" }, "N", "Guardia" },
	{ "a category removal takes one member out", { { "N", "Guardia", "status:alert,armed" }, { "N", "Guardia", "status:-armed" } }, { "alert" }, "N", "Guardia" },
	{ "replacing a category member", { { "N", "Guardia", "status:alert" }, { "N", "Guardia", "status:alert>unconscious" } }, { "unconscious" }, "N", "Guardia" },
}

for _, case in ipairs(CATEGORY_CASES) do
	check(case[1], function()
		expect_at(resolve(case[2]), case[4], case[5], "categories.status", case[3])
	end)
end

-- The numeric fields and the count of an element: the tags, the field, its value.

local FIELD_CASES = {
	{ "a later tag adjusts a numeric field", { { "PC", "Alex", "HP 8" }, { "PC", "Alex", "HP-2" } }, "numerics.HP", 6, "PC", "Alex" },
	{ "a numeric set fixes the field", { { "PC", "Alex", "HP 8" }, { "PC", "Alex", "HP 10" } }, "numerics.HP", 10, "PC", "Alex" },
	{ "a numeric adjustment from an unknown field counts from zero", { { "PC", "Alex", "Gold-5" } }, "numerics.Gold", -5, "PC", "Alex" },
	{ "a numeric field with a maximum keeps the maximum", { { "PC", "Alex", "HP 8/10" } }, "numeric_max.HP", 10, "PC", "Alex" },
	{ "a later tag adjusts a count", { { "N", "Bandits", MULT .. "6" }, { "N", "Bandits", MULT .. "-1" } }, "count", 5, "N", "Bandits" },
	{ "a count set fixes the count", { { "N", "Bandits", MULT .. "6" }, { "N", "Bandits", MULT .. "4" } }, "count", 4, "N", "Bandits" },
	{ "a count adjustment from an unknown count counts from zero", { { "N", "Bandits", MULT .. "-1" } }, "count", -1, "N", "Bandits" },
}

for _, case in ipairs(FIELD_CASES) do
	check(case[1], function()
		local state = state_of(resolve(case[2]), case[5], case[6])
		expect(at(state, case[3]), case[4], case[3])
	end)
end

check("order matters", function()
	local forwards = resolve({ { "N", "Jonah", "HP 8" }, { "N", "Jonah", "HP-2" } })
	expect(at(state_of(forwards, "N", "Jonah"), "numerics.HP"), 6, "HP forwards")
	-- The reverse order applies the adjustment first: -2, from a base of 0.
	expect(at(state_of(resolve({ { "N", "Jonah", "HP-2" } }), "N", "Jonah"), "numerics.HP"), -2, "HP from a base of 0")
	-- The set that follows fixes the field, as every set does.
	local backwards = resolve({ { "N", "Jonah", "HP-2" }, { "N", "Jonah", "HP 8" } })
	expect(at(state_of(backwards, "N", "Jonah"), "numerics.HP"), 8, "HP backwards")
end)

-- The counter of a progress element

check("an absolute counter", function()
	local state = state_of(resolve({ { "Clock", "Alerta 3/6", "" } }), "Clock", "Alerta")
	expect(state.counter.current, 3, "current")
	expect(state.counter.max, 6, "max")
end)

check("a timer counter", function()
	local state = state_of(resolve({ { "Timer", "Aire 4", "" } }), "Timer", "Aire")
	expect(state.counter.current, 4, "current")
	expect(state.counter.max, nil, "max")
end)

check("a relative counter adjusts the current value", function()
	local state = state_of(resolve({ { "Clock", "Sospecha 3/6", "" }, { "Clock", "Sospecha+1", "" } }), "Clock", "Sospecha")
	expect(state.counter.current, 4, "current")
	expect(state.counter.max, 6, "max")
end)

check("a relative counter from zero", function()
	local state = state_of(resolve({ { "Track", "Escape+2", "" } }), "Track", "Escape")
	expect(state.counter.current, 2, "current")
	expect(state.counter.max, nil, "max")
end)

check("a relative timer counter from zero", function()
	local states = resolve({ { "Timer", "Amanecer-1", "" } })
	expect(state_of(states, "Timer", "Amanecer").counter.current, -1, "current")
end)

check("the counter carried by the tag is applied", function()
	local states = tag_state.resolve({
		{ type = "Clock", name = "Sospecha", values = {}, line = 1, counter = { kind = "absolute", current = 3, max = 6 } },
		{ type = "Clock", name = "Sospecha", values = {}, line = 2, counter = { kind = "relative", delta = 1 } },
	})
	local state = state_of(states, "Clock", "Sospecha")
	expect(state.counter.current, 4, "current")
	expect(state.counter.max, 6, "max")
end)

-- The state of a thread

check("a thread carries a single state", function()
	local states = resolve({ { "Thread", "Escape", "Open" } })
	local state = state_of(states, "Thread", "Escape")
	expect(state.state, "Open", "state")
	expect(#state.values, 0, "plain values")
end)

check("a thread state is changed with a replacement", function()
	local states = resolve({ { "Thread", "Escape", "Open" }, { "Thread", "Escape", "Closed>Open" } })
	expect(state_of(states, "Thread", "Escape").state, "Open", "state")
end)

-- Resolution never fails

check("a deprecated shape resolves", function()
	local states = resolve({ { "N", "Bandits" .. MULT .. "6", "" } })
	local state = state_of(states, "N", "Bandits")
	expect(state.count, 6, "count")
end)

check("a reference tag changes nothing", function()
	local states = tag_state.resolve({
		tag("N", "Jonah", "friendly"),
		{ type = "N", name = "Jonah", values = tag_value.parse_values("captured", { type = "N" }), line = 2, is_reference = true },
	})
	local state = state_of(states, "N", "Jonah")
	expect_at(states, "N", "Jonah", "values", { "friendly" })
	expect(state.mention_count, 1, "mention_count")
end)

check("a tag that carries only its raw text resolves", function()
	local states = tag_state.resolve({ { type = "N", name = "Jonah", raw = "[N:Jonah|friendly|injured]", line = 1 } })
	expect_at(states, "N", "Jonah", "values", { "friendly", "injured" })
end)

print()
print(string.format("RESULTS: %d passed, %d failed", passed, failed))

if failed > 0 then
	os.exit(1)
end

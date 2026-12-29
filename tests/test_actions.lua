#!/usr/bin/env lua
-- Test script for the action actor notation (lua/lonelog/parsers/actions.lua).

package.path = package.path .. ";./lua/?.lua"

local actions = require("lonelog.parsers.actions")

local passed, failed = 0, 0

local function check(name, fn)
	local ok, err = pcall(fn)
	if ok then
		print("PASS [" .. name .. "]")
		passed = passed + 1
	else
		print("FAIL [" .. name .. "] " .. tostring(err))
		failed = failed + 1
	end
end

local function assert_eq(actual, expected, message)
	if actual ~= expected then
		error((message or "values differ") .. ": expected " .. tostring(expected)
			.. ", got " .. tostring(actual), 2)
	end
end

local function assert_true(value, message)
	if not value then
		error(message or "expected a truthy value", 2)
	end
end

check("a bare @ action is the primary PC", function()
	local parsed = actions.parse_action("@ Pick the lock")
	assert_true(parsed ~= nil, "action should parse")
	assert_eq(parsed.kind, "primary", "kind")
	assert_eq(parsed.actor, nil, "no named actor")
	assert_eq(parsed.text, "Pick the lock", "action text")
end)

check("a named actor action parses the actor", function()
	local parsed = actions.parse_action("@(Elara) Covers the door")
	assert_true(parsed ~= nil, "action should parse")
	assert_eq(parsed.kind, "actor", "kind")
	assert_eq(parsed.actor, "Elara", "actor")
	assert_eq(parsed.text, "Covers the door", "action text")
end)

check("a lead/assist action parses helper and roller", function()
	local parsed = actions.parse_action(
		"@(Elara > Jonah) Elara steadies the rope while Jonah climbs"
	)
	assert_true(parsed ~= nil, "action should parse")
	assert_eq(parsed.kind, "assist", "kind")
	assert_eq(parsed.helper, "Elara", "helper")
	assert_eq(parsed.roller, "Jonah", "roller")
	assert_eq(parsed.text, "Elara steadies the rope while Jonah climbs", "action text")
end)

check("a joint action parses the actors", function()
	local parsed = actions.parse_action("@(Elara+Jonah) Force open the barred door")
	assert_true(parsed ~= nil, "action should parse")
	assert_eq(parsed.kind, "joint", "kind")
	assert_eq(#parsed.actors, 2, "actor count")
	assert_eq(parsed.actors[1], "Elara", "first actor")
	assert_eq(parsed.actors[2], "Jonah", "second actor")
	assert_eq(parsed.text, "Force open the barred door", "action text")
end)

check("whitespace around actor names is trimmed", function()
	local named = actions.parse_action("  @(  Elara  )  Covers the door  ")
	assert_true(named ~= nil, "named action should parse")
	assert_eq(named.actor, "Elara", "named actor")
	assert_eq(named.text, "Covers the door", "named text")
end)

check("non-action lines are rejected", function()
	assert_eq(actions.parse_action("d: 2d6"), nil)
	assert_eq(actions.parse_action("T2-S1 *Archives* @(Jordan)"), nil)
	assert_eq(actions.parse_action(""), nil)
end)

print()
print(string.format("RESULTS: %d passed, %d failed", passed, failed))

if failed > 0 then
	os.exit(1)
end

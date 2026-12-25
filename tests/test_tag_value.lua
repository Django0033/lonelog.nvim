#!/usr/bin/env lua
-- Test script for the tag value model (lua/lonelog/parsers/tag_value.lua).
-- The module is pure: strings in, value objects out. No Neovim API, no mocks.

package.path = package.path .. ";./lua/?.lua"

local tag_value = require("lonelog.parsers.tag_value")

local passed = 0
local failed = 0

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

-- Parse a single value and return it.
local function one(raw, ctx)
  local values = tag_value.parse_values(raw, ctx)
  expect(#values, 1, string.format("value count for %q", raw))
  return values[1]
end

print("Testing the tag value model:")
print("==============================")

-- Value kinds and their syntax

local KIND_CASES = {
  { "plain value", "friendly", "plain", "friendly" },
  { "plain addition", "+captured", "plain_add", "captured" },
  { "removal", "-injured", "removal", "injured" },
  { "unknown value is read as a plain value", "!odd", "plain", "!odd" },
  { "category value", "status:alert", "category", "alert" },
  { "category addition", "status:+alert", "category_add", "alert" },
  { "category removal", "status:-alert", "category_remove", "alert" },
}

for _, case in ipairs(KIND_CASES) do
  check(case[1], function()
    local value = one(case[2])
    expect(value.kind, case[3], "kind")
    expect(value.value, case[4], "value")
  end)
end

local REPLACEMENT_CASES = {
  { "replacement with the greater-than arrow", "friendly>hostile" },
  { "replacement with the unicode arrow", "friendly→hostile" },
  { "replacement with the ascii arrow", "friendly->hostile" },
}

for _, case in ipairs(REPLACEMENT_CASES) do
  check(case[1], function()
    local value = one(case[2])
    expect(value.kind, "replacement", "kind")
    expect(value.old, "friendly", "old")
    expect(value.new, "hostile", "new")
  end)
end

-- Categories and their members

check("category with one member", function()
  local value = one("status:alert")
  expect(value.category, "status", "category")
  expect_list(value.members, { "alert" }, "members")
end)

check("category with several members", function()
  local value = one("trait:friendly,curious")
  expect(value.category, "trait", "category")
  expect_list(value.members, { "friendly", "curious" }, "members")
end)

check("category member keeps its own spelling", function()
  local value = one("trait:friendly")
  expect_list(value.members, { "friendly" }, "members")
  expect(value.members[1]:find("trait:", 1, true), nil, "member prefix")
end)

-- Numeric fields and counts

local NUMERIC_CASES = {
  { "numeric field set", "HP 8", "numeric_set", "HP", 8, nil },
  { "numeric field adjustment up", "HP+3", "numeric_adjust", "HP", 3, nil },
  { "numeric field adjustment down", "HP-2", "numeric_adjust", "HP", -2, nil },
  { "numeric field adjusted by a negative amount", "Gold-5", "numeric_adjust", "Gold", -5, nil },
  { "numeric field with a maximum", "cargas 2/5", "numeric_set", "cargas", 2, 5 },
}

for _, case in ipairs(NUMERIC_CASES) do
  check(case[1], function()
    local value = one(case[2])
    expect(value.kind, case[3], "kind")
    expect(value.field, case[4], "field")
    expect(value.amount, case[5], "amount")
    expect(value.max, case[6], "max")
  end)
end

check("field identity does not depend on position", function()
  local first = tag_value.parse_values("HP 8|Stress 0")
  local second = tag_value.parse_values("Stress 0|HP 8")
  expect(#first, 2, "value count")
  expect(#second, 2, "value count")
  -- The fields are the same, whichever order they are written in.
  local function fields(values)
    local pairs_list = {}
    for _, value in ipairs(values) do
      table.insert(pairs_list, value.field .. "=" .. value.amount)
    end
    table.sort(pairs_list)
    return pairs_list
  end
  expect_list(fields(second), fields(first), "fields")
end)

local COUNT_CASES = {
  { "count fixed", "×6", "count_set", 6 },
  { "count adjusted up", "×+2", "count_adjust", 2 },
  { "count adjusted down", "×-1", "count_adjust", -1 },
}

for _, case in ipairs(COUNT_CASES) do
  check(case[1], function()
    local value = one(case[2])
    expect(value.kind, case[3], "kind")
    expect(value.amount, case[4], "amount")
  end)
end

check("labelled number after a plain value", function()
  local values = tag_value.parse_values("friendly|HP 8")
  expect(#values, 2, "value count")
  expect(values[1].kind, "plain", "first kind")
  expect(values[1].value, "friendly", "first value")
  expect(values[2].kind, "numeric_set", "second kind")
  expect(values[2].field, "HP", "second field")
  expect(values[2].amount, 8, "second amount")
end)

-- Deprecated shapes carried by the name

local NAME_CASES = {
  { "count in the name", "Bandits×6", "N", "Bandits", "count_set", nil, 6 },
  { "arithmetic in the name", "Torch-1", "INV", "Torch", "count_adjust", nil, -1 },
  { "wealth arithmetic in the name", "Gold+15", "WEALTH", "Gold", "numeric_adjust", "Gold", 15 },
  { "wealth total without an owner", "Gold 45", "WEALTH", "Gold", "numeric_set", "Gold", 45 },
  { "party total without an owner", "Gold 150", "PARTY", "Gold", "numeric_set", "Gold", 150 },
}

for _, case in ipairs(NAME_CASES) do
  check(case[1], function()
    local name, value, deprecated = tag_value.split_deprecated_name(case[2], case[3])
    expect(name, case[4], "name")
    expect(deprecated, true, "deprecated")
    expect(value.kind, case[5], "kind")
    expect(value.field, case[6], "field")
    expect(value.amount, case[7], "amount")
    expect(value.deprecated, true, "value deprecated")
    expect(type(value.deprecated_shape), "string", "deprecated shape")
  end)
end

check("a name without a deprecated shape is left alone", function()
  local name, value, deprecated = tag_value.split_deprecated_name("Bandits", "N")
  expect(name, "Bandits", "name")
  expect(value, nil, "value")
  expect(deprecated, false, "deprecated")
end)

-- Deprecated shapes carried by a value

check("plain value where a category is now expected", function()
  local value = one("alert", { type = "N" })
  expect(value.kind, "plain", "kind")
  expect(value.value, "alert", "value")
  expect(value.deprecated, true, "deprecated")
  expect(type(value.deprecated_shape), "string", "deprecated shape")
end)

check("repeated thread state", function()
  local value = one("Closed", { type = "THREAD" })
  expect(value.kind, "thread_state", "kind")
  expect(value.value, "Closed", "value")
  expect(value.new, "Closed", "new")
  expect(value.deprecated, true, "deprecated")
  expect(type(value.deprecated_shape), "string", "deprecated shape")
end)

check("positional room values", function()
  local values = tag_value.parse_values("cleared|library", { type = "R" })
  expect(#values, 2, "value count")
  expect(values[1].kind, "category", "first kind")
  expect(values[1].category, "status", "first category")
  expect_list(values[1].members, { "cleared" }, "first members")
  expect(values[1].deprecated, true, "first deprecated")
  expect(type(values[1].deprecated_shape), "string", "first deprecated shape")
  expect(values[2].kind, "plain", "second kind")
  expect(values[2].value, "library", "second value")
  expect(values[2].deprecated, false, "second deprecated")
end)

check("an NPC tag with several plain values is not deprecated", function()
  local values = tag_value.parse_values("friendly|wounded", { type = "N" })
  expect(#values, 2, "value count")
  expect(values[1].kind, "plain", "first kind")
  expect(values[1].deprecated, false, "first deprecated")
  expect(values[2].kind, "plain", "second kind")
  expect(values[2].deprecated, false, "second deprecated")
end)

check("a plain value beside a category is not deprecated", function()
  local values = tag_value.parse_values("alert|status:unconscious", { type = "N" })
  expect(#values, 2, "value count")
  expect(values[1].kind, "plain", "first kind")
  expect(values[1].deprecated, false, "first deprecated")
  expect(values[2].kind, "category", "second kind")
  expect(values[2].deprecated, false, "second deprecated")
end)

print()
print(string.format("RESULTS: %d passed, %d failed", passed, failed))

if failed > 0 then
  os.exit(1)
end

#!/usr/bin/env lua
-- Test script for tags parser

vim = {
  deepcopy = function(t)
    local function deepcopy(obj)
      if type(obj) == 'table' then
        local copy = {}
        for k, v in pairs(obj) do
          copy[deepcopy(k)] = deepcopy(v)
        end
        return copy
      else
        return obj
      end
    end
    return deepcopy(t)
  end,
  api = {
    nvim_buf_get_lines = function() return {} end,
    nvim_buf_get_name = function() return "test.md" end,
    nvim_get_current_buf = function() return 1 end,
  },
  tbl_filter = function(fn, t) local r = {}; for _, v in ipairs(t) do if fn(v) then table.insert(r, v) end end; return r end,
  tbl_map = function(fn, t) local r = {}; for _, v in ipairs(t) do table.insert(r, fn(v)) end; return r end,
}

package.path = package.path .. ";./lua/?.lua"
local M = require("lonelog.ui.parsers").tags

-- Run tests
local test_cases = {
  { input = "[N:Jonah|friendly|wounded]", expected_type = "N", expected_name = "Jonah" },
  { input = "[N:Jonah]", expected_type = "N", expected_name = "Jonah" },
  { input = "[L:Library|dark|quiet]", expected_type = "L", expected_name = "Library" },
  -- The deprecated clock shape: an event written with a counter is a clock.
  { input = "[E:Alert 2/6]", expected_type = "CLOCK", expected_name = "Alert" },
  { input = "[PC:Alex|HP 8]", expected_type = "PC", expected_name = "Alex" },
  { input = "[Thread:Main Quest|Open]", expected_type = "THREAD", expected_name = "Main Quest" },
  { input = "[#N:Jonah]", expected_type = "N", expected_name = "Jonah", expected_ref = true },
  { input = "[N:Jonah| friendly → hostile]", expected_type = "N", expected_name = "Jonah" },
  { input = "[N:Jonah|+captured]", expected_type = "N", expected_name = "Jonah" },
  { input = "[N:Jonah|-wounded]", expected_type = "N", expected_name = "Jonah" },
  { input = "[Inv:Slot 1-2 | sniper rifle (d12)]", expected_type = "INV", expected_name = "Slot 1-2" },
  { input = "[R:1 | active | reception]", expected_type = "R", expected_name = "1" },
  { input = "[F: flesh blob | dead]", expected_type = "F", expected_name = "flesh blob" },
  { input = "[PC: Michael (Mirror) | hp 5/5]", expected_type = "PC", expected_name = "Michael (Mirror)" },
  -- Multi-line tags (raw format with newlines)
  { input = "[N:Name\n  | content1\n  | content2\n]", expected_type = "N", expected_name = "Name",
    expected_tags = {"content1", "content2"}, expected_multiline = true },
  { input = "[L:Cave\n  | dark\n  | damp\n]", expected_type = "L", expected_name = "Cave",
    expected_tags = {"dark", "damp"}, expected_multiline = true },
  { input = "[N:Solo\n  | alone\n]", expected_type = "N", expected_name = "Solo",
    expected_tags = {"alone"}, expected_multiline = true },
}

print("Testing parse_tag function:")
print("==============================")

local passed = 0
local failed = 0

for _, tc in ipairs(test_cases) do
  local result = M.parse_tag(tc.input, 1)
  
  if result then
    local ok = true
    local errors = {}
    
    if result.type ~= tc.expected_type then
      table.insert(errors, string.format("type: got %s, expected %s", result.type, tc.expected_type))
      ok = false
    end
    if result.name ~= tc.expected_name then
      table.insert(errors, string.format("name: got %s, expected %s", result.name, tc.expected_name))
      ok = false
    end
    if tc.expected_ref and not result.is_reference then
      table.insert(errors, "expected reference tag")
      ok = false
    end
    if tc.expected_ref == false and result.is_reference then
      table.insert(errors, "expected non-reference tag")
      ok = false
    end
    if tc.expected_multiline ~= nil and result.is_multiline ~= tc.expected_multiline then
      table.insert(errors, string.format("is_multiline: got %s, expected %s", tostring(result.is_multiline), tostring(tc.expected_multiline)))
      ok = false
    end
    if tc.expected_tags then
      local got = table.concat(result.tags, ",")
      local exp = table.concat(tc.expected_tags, ",")
      if got ~= exp then
        table.insert(errors, string.format("tags: got {%s}, expected {%s}", got, exp))
        ok = false
      end
    end
    
    if ok then
      print(string.format("PASS [%s] %s", tc.expected_type, tc.input))
      passed = passed + 1
    else
      print(string.format("FAIL [%s] %s", tc.expected_type, tc.input))
      for _, err in ipairs(errors) do
        print("  - " .. err)
      end
      failed = failed + 1
    end
  else
    print(string.format("FAIL [%s] %s - returned nil", tc.expected_type, tc.input))
    failed = failed + 1
  end
end

print()
print()
print("Testing _normalize_multiline function:")
print("=======================================")

-- Test _normalize_multiline directly
local ml_tests = {
  {
    input = "[N:Name\n  | content1\n  | content2\n]",
    expected = "[N:Name|content1|content2]",
  },
  {
    input = "[L:Cave\n  | dark\n  | damp\n]",
    expected = "[L:Cave|dark|damp]",
  },
  {
    input = "[N:Solo\n  | alone\n]",
    expected = "[N:Solo|alone]",
  },
  -- Single-line should pass through unchanged
  {
    input = "[N:Jonah|friendly]",
    expected = "[N:Jonah|friendly]",
  },
  -- Empty content lines (no pipe content)
  {
    input = "[N:Empty\n|\n]",
    expected = "[N:Empty]",
  },
}

for _, tc in ipairs(ml_tests) do
  local result = M._normalize_multiline(tc.input)
  if result == tc.expected then
    print(string.format("PASS normalize: %q", tc.input:gsub("\n", "\\n")))
    passed = passed + 1
  else
    print(string.format("FAIL normalize: %q\n  got:      %q\n  expected: %q", tc.input:gsub("\n", "\\n"), result, tc.expected))
    failed = failed + 1
  end
end

print()
print()
print("Testing the normalised type, the counter and the values:")
print("======================================================")

-- U+00D7 MULTIPLICATION SIGN: the character that writes a count.
local MULT = "\195\151"

-- Check a parsed tag against what the case expects.
local function check_tag(label, input, expected)
  local tag = M.parse_tag(input, 1)
  local errors = {}

  if not tag then
    table.insert(errors, "returned nil")
  else
    for _, field in ipairs({ "type", "normalized_type", "name" }) do
      if expected[field] ~= nil and tag[field] ~= expected[field] then
        table.insert(errors, string.format("%s: got %s, expected %s",
          field, tostring(tag[field]), tostring(expected[field])))
      end
    end
    if expected.counter then
      for key, want in pairs(expected.counter) do
        if not tag.counter or tag.counter[key] ~= want then
          table.insert(errors, string.format("counter %s: got %s, expected %s",
            key, tostring(tag.counter and tag.counter[key]), tostring(want)))
        end
      end
    elseif expected.no_counter and tag.counter then
      table.insert(errors, "counter: expected none")
    end
    if expected.value then
      local found
      for _, value in ipairs(tag.values or {}) do
        if value.kind == expected.value.kind then
          found = value
          break
        end
      end
      if not found then
        table.insert(errors, "values: expected a value of kind " .. expected.value.kind)
      else
        for key, want in pairs(expected.value) do
          if found[key] ~= want then
            table.insert(errors, string.format("value %s: got %s, expected %s",
              key, tostring(found[key]), tostring(want)))
          end
        end
      end
    end
  end

  if #errors == 0 then
    print(string.format("PASS %s: %s", label, input))
    passed = passed + 1
  else
    print(string.format("FAIL %s: %s", label, input))
    for _, err in ipairs(errors) do
      print("  - " .. err)
    end
    failed = failed + 1
  end
end

-- The core types, the counters, the deprecated shapes and the values.
local tag_cases = {
  { label = "a clock carries a counter", input = "[Clock:Alerta 3/6]",
    type = "CLOCK", normalized_type = "Clock", name = "Alerta",
    counter = { kind = "absolute", current = 3, max = 6 } },
  { label = "the deprecated event with a counter is a clock", input = "[E:Alerta 3/6]",
    type = "CLOCK", normalized_type = "Clock", name = "Alerta",
    counter = { kind = "absolute", current = 3, max = 6 } },
  { label = "an event carries no counter", input = "[E:Colapso del puente]",
    type = "E", normalized_type = "E", name = "Colapso del puente", no_counter = true },
  { label = "a track carries a counter", input = "[Track:Pistas 2/6]",
    type = "TRACK", normalized_type = "Track", name = "Pistas",
    counter = { kind = "absolute", current = 2, max = 6 } },
  { label = "a timer carries a counter without a maximum", input = "[Timer:Aire 4]",
    type = "TIMER", normalized_type = "Timer", name = "Aire",
    counter = { kind = "absolute", current = 4 } },
  { label = "a relative clock counter", input = "[Clock:Sospecha+1]",
    type = "CLOCK", normalized_type = "Clock", name = "Sospecha",
    counter = { kind = "relative", delta = 1 } },
  { label = "a relative track counter", input = "[Track:Escape+2]",
    type = "TRACK", normalized_type = "Track", name = "Escape",
    counter = { kind = "relative", delta = 2 } },
  { label = "a relative timer counter", input = "[Timer:Amanecer-1]",
    type = "TIMER", normalized_type = "Timer", name = "Amanecer",
    counter = { kind = "relative", delta = -1 } },
  { label = "a player character keeps its own type", input = "[PC:Alex|HP 8]",
    type = "PC", normalized_type = "PC", name = "Alex" },
  { label = "an npc keeps its own type", input = "[N:Jonah|friendly]",
    type = "N", normalized_type = "N", name = "Jonah" },
  { label = "a location keeps its own type", input = "[L:Faro|ruinado]",
    type = "L", normalized_type = "L", name = "Faro" },
  { label = "a thread keeps its own type", input = "[Thread:Escapar|Open]",
    type = "THREAD", normalized_type = "Thread", name = "Escapar",
    value = { kind = "thread_state", new = "Open" } },
  { label = "a thread state is changed with old>new", input = "[Thread:Escapar|Open>Closed]",
    type = "THREAD", normalized_type = "Thread", name = "Escapar",
    value = { kind = "thread_state", old = "Open", new = "Closed" } },
  { label = "the deprecated count in the name", input = "[N:Bandits" .. MULT .. "6]",
    type = "N", normalized_type = "N", name = "Bandits",
    value = { kind = "count_set", amount = 6 } },
  { label = "the deprecated count arithmetic in the name", input = "[Inv:Torch-1]",
    type = "INV", normalized_type = "INV", name = "Torch",
    value = { kind = "count_adjust", amount = -1 } },
  { label = "the deprecated total without an owner", input = "[Wealth:Gold 45]",
    type = "WEALTH", normalized_type = "WEALTH", name = "Gold",
    value = { kind = "numeric_set", field = "Gold", amount = 45 } },
  { label = "a count written as a value", input = "[N:Bandits|" .. MULT .. "6]",
    type = "N", normalized_type = "N", name = "Bandits",
    value = { kind = "count_set", amount = 6 } },
  { label = "an unknown type is still a tag", input = "[Quest:Mission|active]",
    type = "Quest", normalized_type = "Quest", name = "Mission",
    value = { kind = "plain", value = "active" } },
}

for _, tc in ipairs(tag_cases) do
  check_tag(tc.label, tc.input, tc)
end

-- The name is mandatory.
do
  local tag = M.parse_tag("[N:]", 1)
  if tag == nil then
    print("PASS an empty name yields no tag")
    passed = passed + 1
  else
    print("FAIL an empty name yields no tag - got a tag named " .. tostring(tag.name))
    failed = failed + 1
  end
end

print()
print()
print("Testing the single state of a thread:")
print("======================================")

-- Resolve the parsed tags the way the cache does.
local function resolve_tags(inputs)
  local tags = {}
  for index, input in ipairs(inputs) do
    table.insert(tags, M.parse_tag(input, index))
  end
  return require("lonelog.parsers.tag_state").resolve(tags)
end

local thread_cases = {
  { label = "the thread state is set",
    inputs = { "[Thread:Escapar de la ciudad|Open]" }, state = "Open" },
  { label = "the thread state is changed",
    inputs = { "[Thread:Escapar|Open]", "[Thread:Escapar|Open>Closed]" }, state = "Closed" },
  { label = "the deprecated repeated state",
    inputs = { "[Thread:Escape|Open]", "[Thread:Escape|Closed]" }, state = "Closed" },
}

for _, tc in ipairs(thread_cases) do
  local states = resolve_tags(tc.inputs)
  local state = states[1]
  if state and state.state == tc.state and #state.values == 0 then
    print(string.format("PASS %s", tc.label))
    passed = passed + 1
  else
    print(string.format("FAIL %s", tc.label))
    if state then
      print(string.format("  - state: got %s, expected %s", tostring(state.state), tc.state))
      print(string.format("  - values: expected none, got %d", #state.values))
    else
      print("  - no state was resolved")
    end
    failed = failed + 1
  end
end

print()
print(string.format("RESULTS: %d passed, %d failed", passed, failed))

if failed > 0 then
  os.exit(1)
end

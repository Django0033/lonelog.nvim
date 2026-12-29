#!/usr/bin/env lua

package.path = package.path .. ";./lua/?.lua"

local progress = require("lonelog.commands.progress")

local passed = 0
local failed = 0

local function test(name, fn)
  local ok, err = pcall(fn)
  if ok then
    print("  PASS " .. name)
    passed = passed + 1
  else
    print("  FAIL " .. name)
    print("    " .. tostring(err))
    failed = failed + 1
  end
  return ok
end

local function assert_eq(a, b, msg)
  if a ~= b then
    error((msg or "assertion failed") .. ": got " .. tostring(a) .. ", expected " .. tostring(b))
  end
end

local function assert_match(str, pattern, msg)
  if not str:match(pattern) then
    error((msg or "pattern match failed") .. ": '" .. tostring(str) .. "' does not match '" .. tostring(pattern) .. "'")
  end
end

local function assert_nil(val, msg)
  if val ~= nil then
    error((msg or "expected nil") .. ": got " .. tostring(val))
  end
end

print("=== find_in_lines ===")
print()

do
  local lines = { "[N:Jonah|friendly]", "[E:Alert 2/6]", "[Track:Escape 3/8]" }
  local result = progress.find_in_lines(lines, "E", "Alert")
  test("finds existing clock by name", function()
    assert_eq(result.line_num, 2)
    assert_eq(result.current, 2)
    assert_eq(result.max, 6)
    assert_eq(result.type_used, "E")
  end)
end

do
  local lines = { "[E:Alert 2/6]", "[E:Other 1/4]" }
  local result = progress.find_in_lines(lines, "E", "Other")
  test("finds second clock when multiple exist", function()
    assert_eq(result.line_num, 2)
    assert_eq(result.current, 1)
    assert_eq(result.max, 4)
  end)
end

do
  local lines = { "[Clock:Ritual 1/8]" }
  local result = progress.find_in_lines(lines, "E", "Ritual")
  test("finds Clock: alias as E type", function()
    assert_eq(result.line_num, 1)
    assert_eq(result.current, 1)
    assert_eq(result.max, 8)
  end)
end

do
  local lines = { "[E:Alert 2/6]" }
  local result = progress.find_in_lines(lines, "E", "alert")
  test("match is case-insensitive", function()
    assert_eq(result.line_num, 1)
    assert_eq(result.current, 2)
  end)
end

do
  local lines = { "[Track:Escape 3/8]" }
  local result = progress.find_in_lines(lines, "TRACK", "Escape")
  test("finds existing track", function()
    assert_eq(result.line_num, 1)
    assert_eq(result.current, 3)
    assert_eq(result.max, 8)
  end)
end

do
  local lines = { "[Timer:Dawn 3]" }
  local result = progress.find_in_lines(lines, "TIMER", "Dawn")
  test("finds existing timer (no max)", function()
    assert_eq(result.line_num, 1)
    assert_eq(result.current, 3)
    assert_eq(result.max, nil)
  end)
end

do
  local lines = { "[E:Alert 2/6]" }
  local result = progress.find_in_lines(lines, "E", "Nonexistent")
  test("returns nil when not found", function()
    assert_eq(result, nil)
  end)

do
  local lines = { "[N:Jonah|friendly] [E:Alert 2/6]" }
  local result = progress.find_in_lines(lines, "E", "Alert")
  test("finds progress tag even when other tags precede it on same line", function()
    assert_eq(result.line_num, 1)
    assert_eq(result.current, 2)
    assert_eq(result.max, 6)
  end)
end
end

do
  local lines = { "[Track:Ritual 2/6|urgent]" }
  local result = progress.find_in_lines(lines, "TRACK", "Ritual")
  test("finds track with pipe and tags", function()
    assert_eq(result.line_num, 1)
    assert_eq(result.current, 2)
    assert_eq(result.max, 6)
  end)
end

do
  local lines = { "[E: camp ritual 3/6]" }
  local result = progress.find_in_lines(lines, "E", "camp ritual")
  test("finds clock with spaces in name", function()
    assert_eq(result.line_num, 1)
    assert_eq(result.current, 3)
    assert_eq(result.max, 6)
  end)
end

print()
print("=== is_complete ===")
print()

test("clock at max is complete", function()
  assert_eq(progress.is_complete("E", 6, 6), true)
end)

test("clock below max is not complete", function()
  assert_eq(progress.is_complete("E", 3, 6), false)
end)

test("timer at zero is complete", function()
  assert_eq(progress.is_complete("TIMER", 0, nil), true)
end)

test("timer above zero is not complete", function()
  assert_eq(progress.is_complete("TIMER", 3, nil), false)
end)

test("clock with nil max is not complete", function()
  assert_eq(progress.is_complete("E", 5, nil), false)
end)

test("empty lines table returns nil", function()
  assert_eq(progress.find_in_lines({}, "E", "Test"), nil)
end)

print()
print("=== increment_in_lines (increments) ===")
print()

do
  local lines = { "[N:Jonah]", "[E:Alert 2/6]", "[Track:Escape 3/8]" }
  local result = progress.increment_in_lines(lines, "E", "Alert", 6)
  test("clock increments existing", function()
    assert_eq(result.action, "incremented")
    assert_eq(result.line_num, 2)
    assert_eq(result.new_value, 3)
    assert_match(lines[2], "E:Alert 3/6")
  end)
end

do
  local lines = { "[Track:Escape 3/8]" }
  local result = progress.increment_in_lines(lines, "TRACK", "Escape", 6)
  test("track increments existing", function()
    assert_eq(result.action, "incremented")
    assert_eq(result.new_value, 4)
    assert_match(lines[1], "Track:Escape 4/8")
  end)
end

do
  local lines = { "[Timer:Dawn 3]" }
  local result = progress.increment_in_lines(lines, "TIMER", "Dawn", nil)
  test("timer decrements existing", function()
    assert_eq(result.action, "incremented")
    assert_eq(result.new_value, 2)
    assert_match(lines[1], "Timer:Dawn 2")
  end)
end

do
  local lines = { "[Track:Ritual 2/6|urgent]" }
  local result = progress.increment_in_lines(lines, "TRACK", "Ritual", 6)
  test("track with pipe preserves tags after increment", function()
    assert_eq(result.action, "incremented")
    assert_eq(result.new_value, 3)
    assert_match(lines[1], "Track:Ritual 3/6|urgent")
  end)
end

print()
print("=== increment_in_lines (complete/existing) ===")
print()

do
  local lines = { "[E:Alert 6/6]" }
  local result = progress.increment_in_lines(lines, "E", "Alert", 6)
  test("clock at max returns insert_fresh", function()
    assert_eq(result.action, "insert_fresh")
    assert_eq(result.type_key, "E")
    assert_eq(result.name, "Alert")
  end)
end

do
  local lines = { "[Timer:Dawn 0]" }
  local result = progress.increment_in_lines(lines, "TIMER", "Dawn")
  test("timer at 0 returns insert_fresh", function()
    assert_eq(result.action, "insert_fresh")
    assert_eq(result.type_key, "TIMER")
    assert_eq(result.name, "Dawn")
  end)

  do
    local lines = { "[Timer:Step3 3]" }
    local result = progress.increment_in_lines(lines, "TIMER", "Step3", nil)
    test("timer with digit in name preserves name on decrement", function()
      assert_eq(result.action, "incremented")
      assert_eq(result.new_value, 2)
      assert_match(lines[1], "Timer:Step3 2")
      assert(not lines[1]:match("Timer:Step2"))
    end)
  end
end

do
  local lines = { "[E:Other 1/4]" }
  local result = progress.increment_in_lines(lines, "E", "Alert")
  test("not found returns insert_fresh", function()
    assert_eq(result.action, "insert_fresh")
    assert_eq(result.name, "Alert")
    assert_eq(result.max_default, 5)
  end)
end

print()
print("=== insert_fresh_tag ===")
print()

test("clock tag format", function()
  local tag = progress.insert_fresh_tag("E", "Alert", 5)
  assert_eq(tag, "[Clock:Alert 0/5]")
end)

test("clock tag with Clock: alias", function()
  local tag = progress.insert_fresh_tag("CLOCK", "Ritual", 8)
  assert_eq(tag, "[Clock:Ritual 0/8]")
end)

test("track tag format", function()
  local tag = progress.insert_fresh_tag("TRACK", "Escape", 8)
  assert_eq(tag, "[Track:Escape 0/8]")
end)

test("timer tag format", function()
  local tag = progress.insert_fresh_tag("TIMER", "Dawn", nil)
  assert_eq(tag, "[Timer:Dawn 0]")
end)

print()
print("=== increment_in_lines (through the resolved state) ===")
print()

do
  local lines = { "[Clock:Sospecha 3/6]" }
  local result = progress.increment_in_lines(lines, "CLOCK", "Sospecha", 6)
  test("clock increments from the resolved state", function()
    assert_eq(result.action, "incremented")
    assert_eq(result.line_num, 1)
    assert_eq(result.new_value, 4)
    assert_match(lines[1], "Clock:Sospecha 4/6")
  end)
end

do
  local lines = { "[Clock:Sospecha 2/6]", "[Clock:Sospecha+1]" }
  local result = progress.increment_in_lines(lines, "CLOCK", "Sospecha", 6)
  test("clock increments through a relative record", function()
    assert_eq(result.action, "incremented")
    assert_eq(result.new_value, 3)
    -- The relative record already carries the increment, so it is written as
    -- the resolved counter without adding the step again.
    assert_match(lines[2], "Clock:Sospecha 3/6")
  end)
end

do
  local lines = { "[Clock:Sospecha 2/6]", "[Clock:Sospecha+1]" }
  progress.increment_in_lines(lines, "CLOCK", "Sospecha", 6)
  local tags = require("lonelog.parsers.tags").parse_lines(lines)
  local states = require("lonelog.parsers.tag_state").resolve(tags)
  test("the state after materialising the relative record reads 3 of 6", function()
    assert_eq(#states, 1)
    assert_eq(states[1].counter.current, 3)
    assert_eq(states[1].counter.max, 6)
  end)
end

do
  local lines = { "[Clock:Sospecha 3/5]", "[Clock:Sospecha+1]" }
  local result = progress.increment_in_lines(lines, "CLOCK", "Sospecha", 5)
  test("a relative record is materialised without counting its increment twice", function()
    assert_eq(result.action, "incremented")
    assert_eq(result.new_value, 4)
    assert_match(lines[2], "Clock:Sospecha 4/5")
    local states = require("lonelog.parsers.tag_state").resolve(
      require("lonelog.parsers.tags").parse_lines(lines)
    )
    assert_eq(states[1].counter.current, 4)
    assert_eq(states[1].counter.max, 5)
  end)
end

do
  local lines = { "[Timer:Dawn 4]", "[Timer:Dawn-1]" }
  local result = progress.increment_in_lines(lines, "TIMER", "Dawn", nil)
  test("a relative timer record is materialised without counting it twice", function()
    assert_eq(result.action, "incremented")
    assert_eq(result.new_value, 3)
    assert_match(lines[2], "Timer:Dawn 3")
  end)
end

do
  local lines = { "[Clock:Sospecha 3/6]" }
  local result = progress.increment_in_lines(lines, "CLOCK", "Sospecha", 6)
  test("the increment reads the current value from the state", function()
    assert_eq(result.current, 3)
    assert_eq(result.max, 6)
  end)
end

print()
print("=== find_progress_tag_at_cursor ===")
print()

do
  local lines = { "[N:Jonah] [Clock:Sospecha 0/5] tail" }
  test("finds a clock tag under the cursor column", function()
    local tag = progress.find_progress_tag_at_cursor("E", lines, 1, 11)
    assert_eq(tag and tag.type, "CLOCK")
    assert_eq(tag and tag.name, "Sospecha")
  end)
  test("ignores a non-progress tag under the cursor", function()
    assert_nil(progress.find_progress_tag_at_cursor("E", lines, 1, 3))
  end)
  test("uses the only progress tag on the line when the cursor is outside tags", function()
    local tag = progress.find_progress_tag_at_cursor("CLOCK", lines, 1, #lines[1] + 1)
    assert_eq(tag and tag.name, "Sospecha")
  end)
end

do
  local lines = { "[Clock:A 0/5] [Timer:B 3]" }
  test("picks the tag under the cursor among several progress tags", function()
    local tag = progress.find_progress_tag_at_cursor("TIMER", lines, 1, 17)
    assert_eq(tag and tag.type, "TIMER")
    assert_eq(tag and tag.name, "B")
  end)
  test("does not match a progress tag of another type", function()
    assert_nil(progress.find_progress_tag_at_cursor("TRACK", lines, 1, 5))
  end)
end

do
  test("timer fresh tag uses the initial value", function()
    assert_eq(progress.insert_fresh_tag("TIMER", "Dawn", nil, 3), "[Timer:Dawn 3]")
  end)
  test("timer fresh tag keeps the zero default when no initial value is given", function()
    assert_eq(progress.insert_fresh_tag("TIMER", "Dawn", nil), "[Timer:Dawn 0]")
  end)
end

print()
print("=== do_insert_progress cursor detection ===")
print()

local helpers = require("lonelog.plugin.helpers")

do
  local old_vim = _G.vim
  local saved = {
    tag_at_cursor = progress.tag_at_cursor,
    check_needs_insert = progress.check_needs_insert,
    increment_progress = progress.increment_progress,
    insert_timer = progress.insert_timer,
  }
  local function restore()
    _G.vim = old_vim
    progress.tag_at_cursor = saved.tag_at_cursor
    progress.check_needs_insert = saved.check_needs_insert
    progress.increment_progress = saved.increment_progress
    progress.insert_timer = saved.insert_timer
  end
  local function mock_vim(queue)
    local inputs = {}
    _G.vim = {
      ui = {
        input = function(opts, cb)
          table.insert(inputs, opts.prompt)
          local value = table.remove(queue, 1)
          if value ~= nil then cb(value) end
        end,
      },
      notify = function() end,
      log = { levels = { INFO = 1, WARN = 2 } },
    }
    return inputs
  end

  test("lpc increments the clock under the cursor without prompting for a name", function()
    local inputs = mock_vim({})
    local called
    progress.tag_at_cursor = function(type_key)
      assert_eq(type_key, "E")
      return { type = "CLOCK", name = "Sospecha" }
    end
    progress.check_needs_insert = function() return false end
    progress.increment_progress = function(type_key, name, max_default)
      called = { type_key = type_key, name = name, max_default = max_default }
    end
    helpers.do_insert_progress("E", nil, 5, "Clock")
    restore()
    assert_eq(#inputs, 0)
    assert_eq(called.name, "Sospecha")
    assert_eq(called.type_key, "E")
    assert_eq(called.max_default, 5)
  end)

  test("lpi decrements the timer under the cursor without prompting", function()
    local inputs = mock_vim({})
    local called
    progress.tag_at_cursor = function()
      return { type = "TIMER", name = "Dawn" }
    end
    progress.check_needs_insert = function() return false end
    progress.increment_progress = function(type_key, name, max_default)
      called = { type_key = type_key, name = name, max_default = max_default }
    end
    helpers.do_insert_progress("TIMER", nil, 3, "Timer")
    restore()
    assert_eq(#inputs, 0)
    assert_eq(called.type_key, "TIMER")
    assert_eq(called.name, "Dawn")
  end)

  test("a fresh lpi asks for the initial value with default 3 and inserts it", function()
    local queue = { "Dawn", "" }
    local inputs = mock_vim(queue)
    local called
    progress.tag_at_cursor = function() return nil end
    progress.check_needs_insert = function() return true end
    progress.insert_timer = function(name, initial)
      called = { name = name, initial = initial }
    end
    helpers.do_insert_progress("TIMER", nil, 3, "Timer")
    restore()
    assert_eq(#inputs, 2)
    assert_match(inputs[1], "Timer name")
    assert_match(inputs[2], "Initial value %(default 3%)")
    assert_eq(called.name, "Dawn")
    assert_eq(called.initial, 3)
  end)

  test("a fresh lpi with an explicit value inserts that value", function()
    local queue = { "5" }
    local inputs = mock_vim(queue)
    local called
    progress.tag_at_cursor = function() return nil end
    progress.check_needs_insert = function() return true end
    progress.insert_timer = function(name, initial)
      called = { name = name, initial = initial }
    end
    helpers.do_insert_progress("TIMER", "Dawn", 3, "Timer")
    restore()
    assert_eq(#inputs, 1)
    assert_match(inputs[1], "Initial value %(default 3%)")
    assert_eq(called.name, "Dawn")
    assert_eq(called.initial, 5)
  end)

  test("without a cursor tag the name prompt still appears", function()
    local queue = { "New", "6" }
    local inputs = mock_vim(queue)
    local called
    progress.tag_at_cursor = function() return nil end
    progress.check_needs_insert = function() return true end
    progress.increment_progress = function(type_key, name, max_default)
      called = { type_key = type_key, name = name, max_default = max_default }
    end
    helpers.do_insert_progress("E", nil, 5, "Clock")
    restore()
    assert_eq(#inputs, 2)
    assert_match(inputs[1], "Clock name")
    assert_eq(called.name, "New")
    assert_eq(called.max_default, 6)
  end)
end

print()
print("=" .. string.rep("=", 60))
print(string.format("RESULTS: %d passed, %d failed", passed, failed))
print("=" .. string.rep("=", 60))

if failed > 0 then
  os.exit(1)
end

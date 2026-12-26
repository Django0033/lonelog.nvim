#!/usr/bin/env lua

-- ============================================================================
-- DICE ROLLER TEST SCRIPT
-- ============================================================================

-- Mock vim module for testing outside Neovim
package.path = package.path .. ";./lua/?.lua"

-- Create mock vim
_G.vim = {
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
  tbl_deep_extend = function(_, t1, t2)
    local result = {}
    for k, v in pairs(t1) do result[k] = v end
    for k, v in pairs(t2) do result[k] = v end
    return result
  end,
  o = { columns = 80, lines = 24 },
  fn = {
    getline = function() return "" end,
    col = function() return 1 end
  },
  api = {
    nvim_create_buf = function() return 1 end,
    nvim_buf_set_lines = function() end,
    nvim_buf_add_highlight = function() end,
    nvim_open_win = function() return 1 end,
    nvim_set_current_win = function() end,
    nvim_win_is_valid = function() return true end,
    nvim_win_close = function() end,
    nvim_create_user_command = function() end,
    nvim_exec_autocmds = function() end,
  },
  keymap = { set = function() end },
  notify = function() end,
  cmd = function() end,
  log = { levels = { ERROR = 1 } },
  split = function(s, p, o) local r={} for w in s:gmatch('[^'..p..']+') do table.insert(r,w) end return r end,
  tbl_keys = function(t) local r={} for k in pairs(t) do table.insert(r,k) end return r end,
  list_slice = function(list, first, last)
    local r = {}
    for i = first, last do
      if list[i] == nil then break end
      table.insert(r, list[i])
    end
    return r
  end,
}

-- Load the dice module
local dice = require("lonelog.dice")

-- Seed for reproducible tests
math.randomseed(12345)

local function test(name, notation, expected_parts)
  local result, err = dice.roll(notation)
  
  if err then
    print(string.format("FAIL [%s] %s: %s", name, notation, err))
    return false
  end
  
  local success = true
  local issues = {}
  
  if expected_parts.count and result.count ~= expected_parts.count then
    table.insert(issues, string.format("count: got %d, expected %d", result.count, expected_parts.count))
    success = false
  end
  
  if expected_parts.sides and result.sides ~= expected_parts.sides then
    table.insert(issues, string.format("sides: got %d, expected %d", result.sides, expected_parts.sides))
    success = false
  end
  
  if expected_parts.modifier and result.modifier ~= expected_parts.modifier then
    table.insert(issues, string.format("modifier: got %d, expected %d", result.modifier, expected_parts.modifier))
    success = false
  end
  
  if expected_parts.exploding ~= nil and result.exploding ~= expected_parts.exploding then
    table.insert(issues, string.format("exploding: got %s, expected %s", tostring(result.exploding), tostring(expected_parts.exploding)))
    success = false
  end
  
  if expected_parts.operator and result.operator ~= expected_parts.operator then
    table.insert(issues, string.format("operator: got %s, expected %s", tostring(result.operator), tostring(expected_parts.operator)))
    success = false
  end
  
  if expected_parts.display_match and not result.display:find(expected_parts.display_match, 1, true) then
    table.insert(issues, string.format("display missing: %s", expected_parts.display_match))
    success = false
  end

  if expected_parts.is_fate ~= nil and result.is_fate ~= expected_parts.is_fate then
    table.insert(issues, string.format("is_fate: got %s, expected %s", tostring(result.is_fate), tostring(expected_parts.is_fate)))
    success = false
  end
  
  if success then
    print(string.format("PASS [%s] %s -> %s", name, notation, result.display))
  else
    print(string.format("FAIL [%s] %s: %s", name, notation, table.concat(issues, ", ")))
  end
  
  return success
end

local function test_error(name, notation)
  local result, err = dice.roll(notation)
  
  if result and not err then
    print(string.format("FAIL [%s] %s: Expected error but got result", name, notation))
    return false
  end
  
  print(string.format("PASS [%s] %s -> Error: %s", name, notation, err or "unknown"))
  return true
end

print("=" .. string.rep("=", 70))
print("DICE ROLLER TEST SUITE")
print("=" .. string.rep("=", 70))
print()

local passed = 0
local failed = 0

-- Helper: run a test body, reporting PASS/FAIL with the assertion message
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

-- Helpers: numeric aggregates over a list of die results
local function max_of(list)
  local m = list[1]
  for _, v in ipairs(list) do
    if v > m then m = v end
  end
  return m
end

local function min_of(list)
  local m = list[1]
  for _, v in ipairs(list) do
    if v < m then m = v end
  end
  return m
end

local function sum_of(list)
  local s = 0
  for _, v in ipairs(list) do s = s + v end
  return s
end

-- Helper: position of the last occurrence of `needle` (plain text)
local function last_find(haystack, needle)
  local at = nil
  local from = 1
  while true do
    local found = haystack:find(needle, from, true)
    if not found then break end
    at = found
    from = found + 1
  end
  return at
end

print("--- Basic Dice Tests ---")
if test("basic", "2d6", { count = 2, sides = 6, modifier = 0 }) then passed = passed + 1 else failed = failed + 1 end
if test("single", "1d20", { count = 1, sides = 20, modifier = 0 }) then passed = passed + 1 else failed = failed + 1 end
if test("d100", "1d100", { count = 1, sides = 100, modifier = 0 }) then passed = passed + 1 else failed = failed + 1 end

print()
print("--- Modifier Tests ---")
if test("positive_mod", "2d6+3", { count = 2, sides = 6, modifier = 3 }) then passed = passed + 1 else failed = failed + 1 end
if test("negative_mod", "1d20-2", { count = 1, sides = 20, modifier = -2 }) then passed = passed + 1 else failed = failed + 1 end
if test("large_mod", "4d10+15", { count = 4, sides = 10, modifier = 15 }) then passed = passed + 1 else failed = failed + 1 end
if test("spaces", "2d6 + 3", { count = 2, sides = 6, modifier = 3 }) then passed = passed + 1 else failed = failed + 1 end

print()
print("--- Exploding Dice Tests ---")
if test("exploding", "4d6!", { count = 4, sides = 6, exploding = true }) then passed = passed + 1 else failed = failed + 1 end
if test("exploding_with_mod", "2d10!+5", { count = 2, sides = 10, modifier = 5, exploding = true }) then passed = passed + 1 else failed = failed + 1 end

print()
print("--- Advantage/Disadvantage Tests ---")
if test("advantage", "2d20kh1", { count = 2, sides = 20 }) then passed = passed + 1 else failed = failed + 1 end
if test("disadvantage", "2d20kl1", { count = 2, sides = 20 }) then passed = passed + 1 else failed = failed + 1 end

print()
print("--- Success Roll Tests ---")
if test("success", "6d6>>4", { count = 6, sides = 6, target = 4 }) then passed = passed + 1 else failed = failed + 1 end

print()
print("--- Sum vs Target Tests ---")
if test("sum_vs_target", "2d6>7", { count = 2, sides = 6 }) then passed = passed + 1 else failed = failed + 1 end
if test("sum_vs_target_fail", "1d20>15", { count = 1, sides = 20 }) then passed = passed + 1 else failed = failed + 1 end
if test("sum_vs_target_with_mod", "2d6+3>7", { count = 2, sides = 6 }) then passed = passed + 1 else failed = failed + 1 end
if test("sum_vs_target_neg_mod", "2d6-1>8", { count = 2, sides = 6 }) then passed = passed + 1 else failed = failed + 1 end

print()
print("--- Extended Comparison Tests ---")
if test("gte_success", "1d20>=15", { count = 1, sides = 20 }) then passed = passed + 1 else failed = failed + 1 end
if test("lte_fail", "1d20<=10", { count = 1, sides = 20 }) then passed = passed + 1 else failed = failed + 1 end
if test("vs_success", "1d100 vs 50", { count = 1, sides = 100 }) then passed = passed + 1 else failed = failed + 1 end
if test("vs_with_mod", "1d8+2 vs 12", { count = 1, sides = 8, modifier = 2 }) then passed = passed + 1 else failed = failed + 1 end

print()
print("--- Fate Dice Tests ---")
do
  local result = dice.roll("4df")
  local ok = result and result.is_fate == true
    and type(result.display) == "string"
    and result.display:match("%d+df%[")
  if ok then
    print("PASS [fate: 4df basic] " .. result.display)
    passed = passed + 1
  else
    print("FAIL [fate: 4df basic] got nil or invalid")
    failed = failed + 1
  end
end
do
  local result = dice.roll("4df+1")
  local ok = result and result.modifier == 1 and result.is_fate == true
  if ok then
    print("PASS [fate: 4df with modifier] " .. result.display)
    passed = passed + 1
  else
    print("FAIL [fate: 4df with modifier]")
    failed = failed + 1
  end
end
do
  local result = dice.roll("2df")
  local ok = result and result.count == 2 and result.is_fate == true
    and (result.display:match("^2df%[") ~= nil)
  if ok then
    print("PASS [fate: 2df count] " .. result.display)
    passed = passed + 1
  else
    print("FAIL [fate: 2df count]")
    failed = failed + 1
  end
end

print()
print("--- Error Cases ---")
if test_error("invalid_empty", "") then passed = passed + 1 else failed = failed + 1 end
if test_error("invalid_no_d", "2x6") then passed = passed + 1 else failed = failed + 1 end
if test_error("invalid_letters", "abc") then passed = passed + 1 else failed = failed + 1 end

print()
print("--- Roll History Tests ---")

-- Need to reset history module state between runs
-- Test get_history returns empty for unknown buffer
do
  local h = dice.get_history(9999)
  if type(h) == "table" and #h == 0 then
    print("PASS [history: get_history returns empty for unknown buffer]")
    passed = passed + 1
  else
    print("FAIL [history: get_history returns empty for unknown buffer] expected empty array, got " .. tostring(h))
    failed = failed + 1
  end
end

-- Test add_to_history then get_history returns the entry
do
  local test_bufnr = 42
  local test_result = { original = "2d6", count = 2, sides = 6, rolls = { 3, 4 }, total = 7, display = "2d6[3, 4] = 7" }
  dice.add_to_history(test_bufnr, test_result, 10)
  local h = dice.get_history(test_bufnr)
  if type(h) == "table" and #h == 1 then
    local entry = h[1]
    if entry.line == 10 and entry.bufnr == test_bufnr and entry.result.original == "2d6" and entry.result.total == 7 then
      print("PASS [history: add_to_history then get_history returns entry]")
      passed = passed + 1
    else
      print("FAIL [history: add_to_history entry structure wrong]")
      failed = failed + 1
    end
  else
    print("FAIL [history: add_to_history then get_history] expected array with 1 entry, got " .. #h)
    failed = failed + 1
  end
end

-- Test clear_history clears
do
  dice.clear_history(42)
  local h = dice.get_history(42)
  if type(h) == "table" and #h == 0 then
    print("PASS [history: clear_history clears]")
    passed = passed + 1
  else
    print("FAIL [history: clear_history] expected empty array, got " .. #h)
    failed = failed + 1
  end
end

-- Test per-buffer isolation
do
  dice.add_to_history(1, { original = "1d20", total = 15 }, 5)
  dice.add_to_history(2, { original = "2d6", total = 7 }, 8)
  dice.add_to_history(2, { original = "1d4", total = 3 }, 10)

  local h1 = dice.get_history(1)
  local h2 = dice.get_history(2)

  if #h1 == 1 and #h2 == 2 then
    if h1[1].result.original == "1d20" and h2[1].result.original == "2d6" and h2[2].result.original == "1d4" then
      print("PASS [history: per-buffer isolation]")
      passed = passed + 1
    else
      print("FAIL [history: per-buffer isolation - wrong entries]")
      failed = failed + 1
    end
  else
    print("FAIL [history: per-buffer isolation] expected h1:1, h2:2, got h1:" .. #h1 .. " h2:" .. #h2)
    failed = failed + 1
  end

  -- Clean up
  dice.clear_history(1)
  dice.clear_history(2)
end

-- Test multiple entries preserve insertion order (triangulation)
do
  dice.add_to_history(10, { original = "1d4", total = 3 }, 1)
  dice.add_to_history(10, { original = "1d6", total = 5 }, 2)
  dice.add_to_history(10, { original = "1d8", total = 7 }, 3)

  local h = dice.get_history(10)
  if #h == 3
    and h[1].result.original == "1d4" and h[1].line == 1
    and h[2].result.original == "1d6" and h[2].line == 2
    and h[3].result.original == "1d8" and h[3].line == 3
  then
    print("PASS [history: multiple entries preserve insertion order]")
    passed = passed + 1
  else
    print("FAIL [history: multiple entries preserve insertion order]")
    failed = failed + 1
  end
  dice.clear_history(10)
end

-- Test nil bufnr defaults to 0 (current buffer) (triangulation)
do
  dice.add_to_history(0, { original = "1d20", total = 10 }, 5)
  local h = dice.get_history(nil)
  if #h == 1 and h[1].line == 5 and h[1].result.total == 10 then
    print("PASS [history: nil bufnr defaults to 0]")
    passed = passed + 1
  else
    print("FAIL [history: nil bufnr defaults to 0]")
    failed = failed + 1
  end
  dice.clear_history(0)
end

print()
print("--- Keep/Drop Tests ---")
check("keep highest: 2d20kh1 counts one die and it is the highest", function()
  local result, err = dice.roll("2d20kh1")
  assert(result, err)
  assert(#result.rolls == 1, "expected 1 counted die, got " .. #result.rolls)
  assert(#result.kept == 1, "expected 1 kept die, got " .. #result.kept)
  local highest = max_of(result.all_rolls)
  assert(result.rolls[1] == highest,
    string.format("kept %d but the highest is %d", result.rolls[1], highest))
  assert(result.total == highest,
    string.format("total %d != %d", result.total, highest))
end)
check("keep lowest: 2d20kl1 counts one die and it is the lowest", function()
  local result, err = dice.roll("2d20kl1")
  assert(result, err)
  assert(#result.rolls == 1, "expected 1 counted die, got " .. #result.rolls)
  local lowest = min_of(result.all_rolls)
  assert(result.rolls[1] == lowest,
    string.format("kept %d but the lowest is %d", result.rolls[1], lowest))
  assert(result.total == lowest, string.format("total %d != %d", result.total, lowest))
end)
check("keep shorthand: 3d10k1 counts one die and it is the highest", function()
  local result, err = dice.roll("3d10k1")
  assert(result, err)
  assert(#result.rolls == 1, "expected 1 counted die, got " .. #result.rolls)
  local highest = max_of(result.all_rolls)
  assert(result.rolls[1] == highest,
    string.format("kept %d but the highest is %d", result.rolls[1], highest))
  assert(result.total == highest, string.format("total %d != %d", result.total, highest))
end)
check("drop lowest: 4d6dl1 counts three dice and drops the lowest", function()
  local result, err = dice.roll("4d6dl1")
  assert(result, err)
  assert(#result.rolls == 3, "expected 3 counted dice, got " .. #result.rolls)
  assert(#result.dropped == 1, "expected 1 dropped die, got " .. #result.dropped)
  assert(result.dropped[1] == min_of(result.all_rolls),
    "the dropped die is not the lowest one")
  assert(result.total == sum_of(result.rolls),
    string.format("total %d != %d", result.total, sum_of(result.rolls)))
end)
check("drop highest: 4d6dh1 counts three dice and drops the highest", function()
  local result, err = dice.roll("4d6dh1")
  assert(result, err)
  assert(#result.rolls == 3, "expected 3 counted dice, got " .. #result.rolls)
  assert(#result.dropped == 1, "expected 1 dropped die, got " .. #result.dropped)
  assert(result.dropped[1] == max_of(result.all_rolls),
    "the dropped die is not the highest one")
  assert(result.total == sum_of(result.rolls),
    string.format("total %d != %d", result.total, sum_of(result.rolls)))
end)
check("drop shorthand: 4d6d1 counts three dice and drops the lowest", function()
  local result, err = dice.roll("4d6d1")
  assert(result, err)
  assert(#result.rolls == 3, "expected 3 counted dice, got " .. #result.rolls)
  assert(result.dropped[1] == min_of(result.all_rolls),
    "the dropped die is not the lowest one")
end)

print()
print("--- Percentile Tests ---")
check("percentile: d% is a single die between 1 and 100", function()
  local result, err = dice.roll("d%")
  assert(result, err)
  assert(result.count == 1, "expected 1 die, got " .. tostring(result.count))
  assert(result.sides == 100, "expected 100 sides, got " .. tostring(result.sides))
  assert(#result.rolls == 1, "expected 1 roll, got " .. #result.rolls)
  assert(result.rolls[1] >= 1 and result.rolls[1] <= 100,
    "roll out of range: " .. tostring(result.rolls[1]))
  assert(result.total == result.rolls[1], "total does not match the roll")
end)

print()
print("--- Fate Tests ---")
check("fate: 4dF rolls -/0/+ faces and sums them", function()
  local result, err = dice.roll("4dF")
  assert(result, err)
  assert(result.is_fate == true, "expected a fate roll")
  assert(#result.rolls == 4, "expected 4 dice, got " .. #result.rolls)
  local expected = 0
  for _, r in ipairs(result.rolls) do
    assert(r == "-" or r == "0" or r == "+", "unexpected face: " .. tostring(r))
    if r == "+" then expected = expected + 1
    elseif r == "-" then expected = expected - 1 end
  end
  assert(result.total == expected,
    string.format("total %d != %d", result.total, expected))
end)
check("fate: dF uses the same faces as dF.2", function()
  local a, err_a = dice.roll("1dF")
  local b, err_b = dice.roll("1dF.2")
  assert(a, err_a)
  assert(b, err_b)
  assert(table.concat(a.fate_faces, ",") == table.concat(b.fate_faces, ","),
    "dF and dF.2 use different faces")
end)
check("fate: dF.1 has four blanks, one + and one -", function()
  local result, err = dice.roll("60dF.1")
  assert(result, err)
  assert(result.is_fate == true, "expected a fate roll")
  local blanks, plus, minus = 0, 0, 0
  for _, r in ipairs(result.rolls) do
    if r == "0" then blanks = blanks + 1
    elseif r == "+" then plus = plus + 1
    elseif r == "-" then minus = minus + 1 end
  end
  assert(blanks > plus, string.format("blanks %d <= plus %d", blanks, plus))
  assert(blanks > minus, string.format("blanks %d <= minus %d", blanks, minus))
end)

print()
print("--- Pool Tests ---")
check("pool: 5d6>=5 counts the dice showing 5 or 6", function()
  local result, err = dice.roll("5d6>=5")
  assert(result, err)
  assert(result.operator == ">=", "unexpected operator: " .. tostring(result.operator))
  local expected = 0
  for _, r in ipairs(result.rolls) do
    if r >= 5 then expected = expected + 1 end
  end
  assert(result.total == expected,
    string.format("total %d != %d", result.total, expected))
end)
check("pool: 6d6>>4 reads as a pool counting dice >= 4", function()
  local result, err = dice.roll("6d6>>4")
  assert(result, err)
  local expected = 0
  for _, r in ipairs(result.rolls) do
    if r >= 4 then expected = expected + 1 end
  end
  assert(result.total == expected,
    string.format("total %d != %d", result.total, expected))
end)
check("pool: 5d6<3 counts the dice below 3", function()
  local result, err = dice.roll("5d6<3")
  assert(result, err)
  local expected = 0
  for _, r in ipairs(result.rolls) do
    if r < 3 then expected = expected + 1 end
  end
  assert(result.total == expected,
    string.format("total %d != %d", result.total, expected))
end)
check("pool: 5d6>4 counts the dice above 4", function()
  local result, err = dice.roll("5d6>4")
  assert(result, err)
  local expected = 0
  for _, r in ipairs(result.rolls) do
    if r > 4 then expected = expected + 1 end
  end
  assert(result.total == expected,
    string.format("total %d != %d", result.total, expected))
end)
check("pool: 5d6<=3 counts the dice showing 3 or less", function()
  local result, err = dice.roll("5d6<=3")
  assert(result, err)
  assert(result.target_mode == "successes",
    "unexpected target mode: " .. tostring(result.target_mode))
  assert(result.operator == "<=", "unexpected operator: " .. tostring(result.operator))
  local expected = 0
  for _, r in ipairs(result.rolls) do
    if r <= 3 then expected = expected + 1 end
  end
  assert(result.total == expected,
    string.format("total %d != %d", result.total, expected))
end)
check("pool: 1d20<=10 counts the die instead of summing it", function()
  local result, err = dice.roll("1d20<=10")
  assert(result, err)
  assert(result.target_mode == "successes",
    "unexpected target mode: " .. tostring(result.target_mode))
  local expected = result.rolls[1] <= 10 and 1 or 0
  assert(result.total == expected,
    string.format("total %d != %d", result.total, expected))
end)
check("sum comparison: vs still sums the dice and stays neutral", function()
  local result, err = dice.roll("2d6+3 vs 8")
  assert(result, err)
  assert(result.target_mode == "sum",
    "unexpected target mode: " .. tostring(result.target_mode))
  assert(result.operator == "vs", "unexpected operator: " .. tostring(result.operator))
  assert(result.total == sum_of(result.rolls) + 3,
    string.format("total %d != %d", result.total, sum_of(result.rolls) + 3))
  assert(not result.display:find("->", 1, true),
    "vs must not carry a verdict: " .. result.display)
end)

print()
print("--- Space Rule Tests ---")
check("space rule: 2d6!=13 gives the compare point to the exploding modifier", function()
  local result, err = dice.roll("2d6!=13")
  assert(result, err)
  assert(result.explode_operator == "!=",
    "unexpected explode operator: " .. tostring(result.explode_operator))
  assert(result.explode_target == 13,
    "unexpected explode target: " .. tostring(result.explode_target))
  assert(result.target == 0, "13 must not become a pool target")
  assert(result.target_mode == nil, "13 must not create a pool")
  assert(result.recorded_total == nil, "13 must not become a recorded total")
end)
check("space rule: 2d6! =13 records 13 without making it a compare point", function()
  local result, err = dice.roll("2d6! =13")
  assert(result, err)
  assert(result.recorded_total == 13,
    "unexpected recorded total: " .. tostring(result.recorded_total))
  assert(result.explode_target == 0, "13 must not become a compare point")
  assert(result.target == 0, "13 must not become a pool target")
  assert(result.target_mode == nil, "13 must not create a pool")
end)
check("space rule: 2d6!>4 compare point belongs to the exploding modifier", function()
  local result, err = dice.roll("2d6!>4")
  assert(result, err)
  assert(result.explode_operator == ">",
    "unexpected explode operator: " .. tostring(result.explode_operator))
  assert(result.explode_target == 4,
    "unexpected explode target: " .. tostring(result.explode_target))
  assert(result.target == 0, "4 must not become a pool target")
  assert(result.target_mode == nil, "4 must not create a pool")
  assert(result.total == sum_of(result.rolls),
    "the total must be the plain sum, not a success count")
end)

print()
print("--- Recorded Total Tests ---")
check("recorded total: 2d6 = 8 keeps 8 as metadata and rolls again", function()
  local result, err = dice.roll("2d6 = 8")
  assert(result, err)
  assert(result.recorded_total == 8,
    "unexpected recorded total: " .. tostring(result.recorded_total))
  assert(#result.rolls == 2, "expected 2 rolled dice, got " .. #result.rolls)
  assert(result.total == sum_of(result.rolls),
    "the total must be the fresh roll: " .. tostring(result.total))
  assert(result.target == 0, "8 must not become a pool target")
  assert(result.target_mode == nil, "8 must not create a pool")
end)
check("recorded total: 2d6! =13 keeps 13 as metadata and rolls again", function()
  local result, err = dice.roll("2d6! =13")
  assert(result, err)
  assert(result.recorded_total == 13,
    "unexpected recorded total: " .. tostring(result.recorded_total))
  assert(#result.rolls > 0, "the expression must still be rolled")
  assert(result.total == sum_of(result.rolls),
    "the total must be the fresh roll: " .. tostring(result.total))
end)
check("recorded total: the display shows the fresh roll", function()
  local result, err = dice.roll("2d6 = 8")
  assert(result, err)
  assert(result.display:find("= " .. tostring(result.total), 1, true),
    "display has no fresh total: " .. result.display)
  assert(not result.display:find("= 8]", 1, true),
    "the display must not show the recorded total: " .. result.display)
end)

print()
print("--- Display Tests ---")
check("display: a pool display contains = <success count>", function()
  local result, err = dice.roll("6d6>=4")
  assert(result, err)
  local total_at = last_find(result.display, "= ")
  assert(total_at, "display has no total: " .. result.display)
  local after = result.display:sub(total_at + 2)
  assert(after == tostring(result.total),
    string.format("display total %s != %d", after, result.total))
  local bracket = result.display:find("[", 1, true)
  assert(bracket and bracket < total_at,
    "the breakdown must appear before the total: " .. result.display)
end)
check("display: the comparison operator is separated by a space", function()
  local result, err = dice.roll("2d6+3 vs 8")
  assert(result, err)
  assert(result.display:find("2d6+3 vs 8", 1, true),
    "display is missing the spaced comparison: " .. result.display)
  assert(result.display:find("2d6+3vs8", 1, true) == nil,
    "display has a glued comparison: " .. result.display)
end)
check("display: every supported roll shows = <total>", function()
  local notations = { "2d6", "1d20+5", "4d6!", "5d6>=5", "2d6+3 vs 8", "d%", "3d10k1" }
  for _, notation in ipairs(notations) do
    local result, err = dice.roll(notation)
    assert(result, err)
    assert(result.display:find("= " .. tostring(result.total), 1, true),
      notation .. " -> " .. tostring(result.display))
  end
end)
check("display: no display carries a Success/Fail verdict", function()
  local notations = {
    "2d6", "1d20+5", "4d6!", "5d6>=5", "5d6>4", "5d6<3", "5d6<=3",
    "6d6>>4", "1d20<=10", "2d6+3 vs 8", "1d100 vs 50", "d%", "4df", "4dF",
  }
  for _, notation in ipairs(notations) do
    local result, err = dice.roll(notation)
    assert(result, err)
    assert(not result.display:find("->", 1, true),
      notation .. " carries a verdict: " .. result.display)
    assert(not result.display:find("Success", 1, true),
      notation .. " carries a verdict: " .. result.display)
    assert(not result.display:find("Fail", 1, true),
      notation .. " carries a verdict: " .. result.display)
    local total_at = last_find(result.display, "= ")
    assert(total_at, notation .. " has no total: " .. result.display)
    assert(result.display:sub(total_at + 2) == tostring(result.total),
      notation .. " -> " .. result.display)
  end
end)

print()
print("--- Exploding Order and Display Tests ---")

-- Run a roll with a scripted sequence of die faces, restoring math.random.
local function with_faces(faces, fn)
  local saved_random = math.random
  local index = 0
  math.random = function()
    index = index + 1
    return faces[index]
  end
  local ok, result, err = pcall(fn)
  math.random = saved_random
  if not ok then
    error(result, 0)
  end
  return result, err
end

check("exploding: 2d6! keeps roll order and marks the exploded die", function()
  local result, err = with_faces({ 6, 2, 4 }, function()
    return dice.roll("2d6!")
  end)
  assert(result, err)
  assert(result.display == "2d6![6!, 2, 4] = 12",
    "unexpected display: " .. tostring(result.display))
  assert(table.concat(result.rolls, ",") == "6,2,4",
    "unexpected kept order: " .. table.concat(result.rolls, ","))
end)

check("exploding: each explosion in the chain is marked", function()
  local result, err = with_faces({ 6, 6, 1, 3 }, function()
    return dice.roll("2d6!")
  end)
  assert(result, err)
  assert(result.display == "2d6![6!, 6!, 1, 3] = 16",
    "unexpected display: " .. tostring(result.display))
end)

check("exploding: non-exploding dice in the same roll stay unmarked", function()
  local result, err = with_faces({ 2, 4 }, function()
    return dice.roll("2d6!")
  end)
  assert(result, err)
  assert(result.display == "2d6![2, 4] = 6",
    "unexpected display: " .. tostring(result.display))
  assert(not result.display:find("!", 1, true) or result.display:find("2d6!", 1, true),
    "a die that did not explode was marked: " .. tostring(result.display))
end)

check("no keep/drop keeps the breakdown in roll order", function()
  local result, err = with_faces({ 5, 2 }, function()
    return dice.roll("2d6")
  end)
  assert(result, err)
  assert(result.display == "2d6[5, 2] = 7",
    "unexpected display: " .. tostring(result.display))
end)

check("keep/drop still sorts the dice", function()
  local result, err = with_faces({ 3, 5, 1, 4 }, function()
    return dice.roll("4d6dl1")
  end)
  assert(result, err)
  assert(result.display == "4d6dl1[3, 4, 5] = 12",
    "unexpected display: " .. tostring(result.display))
end)

check("keep/drop carries the explosion mark with its die", function()
  local result, err = with_faces({ 6, 2, 5 }, function()
    return dice.roll("2d6!kh1")
  end)
  assert(result, err)
  assert(result.display == "2d6!kh1[6!] = 6",
    "unexpected display: " .. tostring(result.display))
end)

print()
print("--- Unsupported Construct Tests ---")
local unsupported_cases = {
  { notation = "4d6r", expect = "unsupported dice modifier: r" },
  { notation = "4d6u", expect = "unsupported dice modifier: u" },
  { notation = "4d6cs", expect = "unsupported dice modifier: cs" },
  { notation = "4d6cf", expect = "unsupported dice modifier: cf" },
  { notation = "4d6s", expect = "unsupported dice modifier: s" },
  { notation = "2d6{1+2}", expect = "grouped expression" },
  { notation = "2d6//a note", expect = "//descriptions" },
  { notation = "2d6min{1}", expect = "min{n}" },
  { notation = "2d6max{3}", expect = "max{n}" },
}
for _, case in ipairs(unsupported_cases) do
  check("unsupported: " .. case.notation .. " is rejected", function()
    local result, err = dice.roll(case.notation)
    assert(result == nil, "expected no result, got a roll")
    assert(err and err:find(case.expect, 1, true),
      "unexpected error: " .. tostring(err))
  end)
end
check("unsupported: a second dice term is rejected instead of mis-parsed", function()
  local result, err = dice.roll("2d6+1d4")
  assert(result == nil, "expected no result, got a roll")
  assert(err and err:find("multiple dice terms", 1, true),
    "unexpected error: " .. tostring(err))
end)

print()
print("=" .. string.rep("=", 70))
print(string.format("RESULTS: %d passed, %d failed", passed, failed))
print("=" .. string.rep("=", 70))

if failed > 0 then
  os.exit(1)
end

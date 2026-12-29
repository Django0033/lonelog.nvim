#!/usr/bin/env lua

package.path = package.path .. ";./lua/?.lua"

_G.vim = {
	split = function(s, sep)
		local r = {}
		for w in s:gmatch("[^" .. sep .. "]+") do
			r[#r + 1] = w
		end
		return r
	end,
	trim = function(s)
		return s:match("^%s*(.-)%s*$") or s
	end,
	log = { levels = { WARN = 1, ERROR = 2, INFO = 3 } },
	api = {
		nvim_get_current_buf = function() return 1 end,
		nvim_win_get_cursor = function() return { 1, 0 } end,
		nvim_buf_get_lines = function() return {} end,
		nvim_buf_set_lines = function() end,
	},
	notify = function() end,
}

local function reset_state()
	_G.vim.api.nvim_buf_get_lines = function() return {} end
	_G.vim.api.nvim_buf_set_lines = function() end
	_G.vim.notify = function() end
end

package.preload["lonelog.dice"] = function()
	return {
		roll = function(notation)
			local mocks = {
				["1d3"] = { total = 2, rolls = { 2 }, display = "1d3[2] = 2" },
				["1d6"] = { total = 4, rolls = { 4 }, display = "1d6[4] = 4" },
				["1d20"] = { total = 15, rolls = { 15 }, display = "1d20[15] = 15" },
				["2d6+3"] = { total = 10, rolls = { 4, 3 }, display = "2d6+3[4, 3] = 10" },
			}
			return mocks[notation] or { total = 3, rolls = { 3 }, display = "1d6[3] = 3" }
		end,
	}
end

local roll_line = require("lonelog.roll_line")
local T = require("lonelog.parsers.tables")

local function test(name, ok)
	if ok then
		print("  PASS " .. name)
	else
		print("  FAIL " .. name)
	end
	return ok
end

local passed = 0
local failed = 0

local test_tables = T.parse_tables({
	"tbl: Forest (d6)",
	"  1-3: Nothing",
	"  4-5: Deer",
	"  6: Ambush",
	"tbl: Weather [Sunny, Rain, Storm]",
	"tbl: Empty (d20)",
	"tbl: Items (d6)",
	"  1: Simple stuff",
	"tbl: Apariencia (d3)",
	"  1: Feo",
	"  2: Normal",
	"  3: Hermoso",
	"tbl: Botín (d6)",
	"  1-6: Espada rota",
	"tbl: NPC Role (d6) [Guard, Merchant, Scholar, Beggar, Noble, Priest]",
	"tbl: NPC Trait (d6) [Nervous, Secretive, Boisterous, Cold, Kind, Obsessive]",
	"tbl: Want (d6) [Escape, Revenge, Wealth, Knowledge, Power, Peace]",
})

print("=== process_line (tbl: lines) ===")

do
	local r = roll_line.process_line("tbl: Forest (d6)", test_tables)
	-- -> at start of pattern, - is literal
	local ok = r ~= nil and r:match("tbl: Forest d6=4") and r:match("-> Deer")
	if test("range table resolves entry", ok) then
		passed = passed + 1
	else
		failed = failed + 1
	end
end

do
	local r = roll_line.process_line("tbl: Weather [Sunny, Rain, Storm]", test_tables)
	-- 1d3 mock returns total=2 -> entry 2 is "Rain"
	local ok = r ~= nil and r:match("tbl: Weather d3=2") and r:match("-> Rain")
	if test("bracket table resolves entry", ok) then
		passed = passed + 1
	else
		failed = failed + 1
	end
end

do
	local r = roll_line.process_line("tbl: Forest", test_tables)
	local ok = r ~= nil and r:match("tbl: Forest d6=4") and r:match("-> Deer")
	if test("bare name falls back to table dice", ok) then
		passed = passed + 1
	else
		failed = failed + 1
	end
end

do
	local r = roll_line.process_line("tbl: Unknown", test_tables)
	if test("bare unknown table returns nil", r == nil) then
		passed = passed + 1
	else
		failed = failed + 1
	end
end

do
	local r = roll_line.process_line("tbl: Unknown (d6)", test_tables)
	if test("unknown table returns nil", r == nil) then
		passed = passed + 1
	else
		failed = failed + 1
	end
end

do
	local r = roll_line.process_line("tbl: Empty (d20)", test_tables)
	local ok = r ~= nil and r:match("d20=15") and not r:match("->")
	if test("empty entries skips arrow", ok) then
		passed = passed + 1
	else
		failed = failed + 1
	end
end

do
	local r = roll_line.process_line("  tbl: Items (d6)", test_tables)
	local ok = r ~= nil and r:match("^  tbl: Items d6=4")
	if test("indented line preserves indent", ok) then
		passed = passed + 1
	else
		failed = failed + 1
	end
end

do
	local r = roll_line.process_line("tbl: Botín d6=2 -> Espada rota", test_tables)
	local ok = r ~= nil and r:match("^tbl: Botín d6=4 %-> Espada rota$")
	if test("result line with roll rerolls and resolves", ok) then
		passed = passed + 1
	else
		failed = failed + 1
	end
end

do
	local r = roll_line.process_line("tbl: Weather -> Rain", test_tables)
	local ok = r ~= nil and r:match("^tbl: Weather d3=2 %-> Rain$")
	if test("arrow-only result uses the table dice", ok) then
		passed = passed + 1
	else
		failed = failed + 1
	end
end

do
	local r = roll_line.process_line("tbl: NPC Role: d6=2 -> Mercader", test_tables)
	local ok = r ~= nil and r:match("^tbl: NPC Role: d6=4 %-> Beggar$")
	if test("multi-axis main result preserves the colon", ok) then
		passed = passed + 1
	else
		failed = failed + 1
	end
end

do
	local r = roll_line.process_line("tbl: NPC Role:", test_tables)
	local ok = r ~= nil and r:match("^tbl: NPC Role: d6=4 %-> Beggar$")
	if test("trailing colon skeleton is completed with roll and result", ok) then
		passed = passed + 1
	else
		failed = failed + 1
	end
end

do
	local r = roll_line.process_line("  tbl: NPC Role:", test_tables)
	local ok = r ~= nil and r:match("^  tbl: NPC Role: d6=4 %-> Beggar$")
	if test("trailing colon skeleton preserves indentation", ok) then
		passed = passed + 1
	else
		failed = failed + 1
	end
end

do
	local r = roll_line.process_line("gen: Weather -> Rain", test_tables)
	local ok = r ~= nil and r:match("^gen: Weather d3=2 %-> Rain$")
	if test("legacy gen result line is rolled as a table", ok) then
		passed = passed + 1
	else
		failed = failed + 1
	end
end

do
	local r = roll_line.process_line("Trait: d6=5 -> Secretive", test_tables)
	local ok = r ~= nil and r:match("^Trait: d6=4 %-> Cold$")
	if test("axis result line matches a table by suffix", ok) then
		passed = passed + 1
	else
		failed = failed + 1
	end
end

do
	local r = roll_line.process_line("Want: d6=4 -> Knowledge", test_tables)
	local ok = r ~= nil and r:match("^Want: d6=4 %-> Knowledge$")
	if test("axis result line matches an exact table name", ok) then
		passed = passed + 1
	else
		failed = failed + 1
	end
end

do
	local r = roll_line.process_line("tbl: Unknown d6=2 -> Foo", test_tables)
	if test("unknown table result returns nil", r == nil) then
		passed = passed + 1
	else
		failed = failed + 1
	end
end

print()
print("=== process_line (d: lines) ===")

do
	local r = roll_line.process_line("d: 2d6+3", test_tables)
	if test("d: notation rolls and appends", r ~= nil and r:match("^d:") and r:match("2d6%+3")) then
		passed = passed + 1
	else
		failed = failed + 1
	end
end

do
	local r = roll_line.process_line("d: 1d6", test_tables)
	if test("d: single die", r ~= nil and r:match("^d: 1d6=4")) then
		passed = passed + 1
	else
		failed = failed + 1
	end
end

do
	local r = roll_line.process_line("d: 2d6, 1d8", test_tables)
	local ok = r ~= nil and r:match("^d:") and r ~= "d: "
	local has_two = r and select(2, r:gsub("=", "")) >= 2
	if test("d: multi-roll two notations", ok and has_two) then
		passed = passed + 1
	else
		failed = failed + 1
	end
end

do
	local r = roll_line.process_line("d: 2d6+3, 1d20", test_tables)
	local ok = r ~= nil and r:match("2d6%+3") and r:match("1d20")
	if test("d: multi-roll with modifier", ok) then
		passed = passed + 1
	else
		failed = failed + 1
	end
end

print()
print("=== process_line (rewrite in place) ===")

-- Each case is { name, line, expected output }.
local rewrite_cases = {
	{ "canonical line keeps label, target and verdict",
		"d: Sigilo d6=5 vs ND 4 -> Éxito",
		"d: Sigilo d6=3 vs ND 4 -> Éxito" },
	{ "label with spaces preserved",
		"d: Forzar cerradura d20+3=17 vs CD 15 -> Éxito",
		"d: Forzar cerradura d20+3=3 vs CD 15 -> Éxito" },
	{ "free text verdict untouched",
		"d: Atacar 2d6+2=9 -> Impacto",
		"d: Atacar 2d6+2=3 -> Impacto" },
	{ "line without a total gets the canonical total",
		"d: 2d6+3",
		"d: 2d6+3=10" },
	{ "legacy breakdown is refreshed",
		"d: 2d6+3[4, 2] = 10",
		"d: 2d6+3[4, 3]=10" },
	{ "verdict abbreviation preserved",
		"d: Sigilo d6=5 >= 4 -> S",
		"d: Sigilo d6=3 >= 4 -> F" },
	{ "verdict language preserved",
		"d: Sigilo d6=5 >= 4 -> Éxito",
		"d: Sigilo d6=3 >= 4 -> Fallo" },
	{ "english long verdict preserved",
		"d: Sigilo d6=5 >= 4 -> Success",
		"d: Sigilo d6=3 >= 4 -> Fail" },
	{ "vs target never rewrites the verdict",
		"d: Peligro d6+2=6 vs 4,8 -> Impacto Débil",
		"d: Peligro d6+2=3 vs 4,8 -> Impacto Débil" },
	{ "bare comparison keeps a true verdict",
		"d: 5≥4 -> S",
		"d: 5≥4 -> S" },
	{ "bare comparison corrects a wrong verdict",
		"d: 5≥4 -> F",
		"d: 5≥4 -> S" },
	{ "bare comparison keeps a false verdict",
		"d: 2<4 -> F",
		"d: 2<4 -> F" },
	{ "bare comparison corrects a wrong failure",
		"d: 2<4 -> S",
		"d: 2<4 -> F" },
	{ "multi expression writes both totals",
		"d: 2d6, 1d8",
		"d: 2d6=3, 1d8=3" },
	{ "indented line keeps its indent",
		"  d: 2d6+3",
		"  d: 2d6+3=10" },
	{ "no-total comparison rolls, wraps total and appends Fail",
		"d: Sigilo d6 >= 4",
		"d: Sigilo d6=3 >= 4 -> Fail" },
	{ "no-total comparison appends Success when the total reaches the target",
		"d: Sigilo d6 >= 3",
		"d: Sigilo d6=3 >= 3 -> Success" },
	{ "no-total greater-than comparison succeeds above the target",
		"d: Sigilo d6 > 2",
		"d: Sigilo d6=3 > 2 -> Success" },
	{ "no-total greater-than comparison fails on equality",
		"d: Sigilo d6 > 3",
		"d: Sigilo d6=3 > 3 -> Fail" },
	{ "no-total less-than comparison falls short",
		"d: Sigilo d6 < 4",
		"d: Sigilo d6=3 < 4 -> Fail" },
	{ "no-total less-than comparison succeeds when the total is not below the target",
		"d: Sigilo d6 < 3",
		"d: Sigilo d6=3 < 3 -> Success" },
	{ "no-total less-or-equal comparison fails on equality",
		"d: Sigilo d6 <= 3",
		"d: Sigilo d6=3 <= 3 -> Fail" },
	{ "no-total less-or-equal comparison succeeds above the target",
		"d: Sigilo d6 <= 2",
		"d: Sigilo d6=3 <= 2 -> Success" },
	{ "no-total comparison preserves an existing abbreviation",
		"d: Sigilo d6 >= 4 -> S",
		"d: Sigilo d6=3 >= 4 -> F" },
	{ "no-total comparison preserves an existing language",
		"d: Sigilo d6 >= 4 -> Éxito",
		"d: Sigilo d6=3 >= 4 -> Fallo" },
	{ "no-total comparison leaves free-text results untouched",
		"d: Sigilo d6 >= 4 -> Impacto",
		"d: Sigilo d6=3 >= 4 -> Impacto" },
	{ "no-total vs target stays neutral",
		"d: Sigilo d6 vs 4",
		"d: Sigilo d6=3 vs 4" },
	{ "written total keeps the pool behaviour",
		"d: 5d6>=5 = 3",
		"d: 5d6>=5 = 3" },
}

for _, case in ipairs(rewrite_cases) do
	local r = roll_line.process_line(case[2], test_tables)
	if test(case[1], r == case[3]) then
		passed = passed + 1
	else
		failed = failed + 1
		print("    expected: " .. case[3] .. "\n    actual:   " .. tostring(r))
	end
end

print()
print("=== parsers.roll spans ===")

local roll_parser = require("lonelog.parsers.roll")

-- Each case is { line, expression span text, total span text }.
local span_cases = {
	{ "d: Sigilo d6=5 vs ND 4 -> Éxito", "d6", "5" },
	{ "d: Atacar 2d6+2=9 -> Impacto", "2d6+2", "9" },
	{ "  d: 2d6+3[4, 2] = 10", "2d6+3", "10" },
	{ "d: 5≥4 -> S", nil, nil },
}

for _, case in ipairs(span_cases) do
	local components = roll_parser.parse(case[1])
	local expression = components and components.expr_span
		and case[1]:sub(components.expr_span.start, components.expr_span.finish) or nil
	local written = components and components.total_span
		and case[1]:sub(components.total_span.start, components.total_span.finish) or nil
	if test("spans of " .. case[1], expression == case[2] and written == case[3]) then
		passed = passed + 1
	else
		failed = failed + 1
		print("    expected: " .. tostring(case[2]) .. " / " .. tostring(case[3]))
		print("    actual:   " .. tostring(expression) .. " / " .. tostring(written))
	end
end

print()
print("=== process_line (label: notation patterns) ===")

do
	local r = roll_line.process_line("  Apariencia: d3", test_tables)
	local ok = r ~= nil and r:match("Apariencia: d3=2") and r:match("-> Normal")
	if test("label with matching table resolves entry", ok) then
		passed = passed + 1
	else
		failed = failed + 1
	end
end

do
	local r = roll_line.process_line("  Personalidad: d6", test_tables)
	local ok = r ~= nil and r:match("Personalidad: d6=4") and not r:match("->")
	if test("label without matching table skips arrow", ok) then
		passed = passed + 1
	else
		failed = failed + 1
	end
end

do
	local r = roll_line.process_line("    tbl: Forest (d6)", test_tables)
	local ok = r ~= nil and r:match("tbl: Forest d6=4") and r:match("-> Deer")
	if test("indented tbl: not caught by label pattern", ok) then
		passed = passed + 1
	else
		failed = failed + 1
	end
end

do
	local r = roll_line.process_line("  d: 1d6", test_tables)
	local ok = r ~= nil and r:match("^  d: 1d6=4")
	if test("indented d: not caught by label pattern", ok) then
		passed = passed + 1
	else
		failed = failed + 1
	end
end

do
	local r = roll_line.process_line("  Label without dice", test_tables)
	if test("label without dice returns nil", r == nil) then
		passed = passed + 1
	else
		failed = failed + 1
	end
end

do
	local r = roll_line.process_line("  d6", test_tables)
	local ok = r ~= nil and r:match("^  d6=4")
	if test("bare dice notation rolls", ok) then
		passed = passed + 1
	else
		failed = failed + 1
	end
end

print()
print("=== process_gen_block ===")

do
	local gen_lines = {
		"gen: Generate NPC",
		"  Apariencia: d3",
		"  Personalidad: d6",
	}
	local changes = roll_line.process_gen_block(1, gen_lines, test_tables)
	-- Escape - in mid-pattern arrow (%- is literal -, not lazy quantifier)
	local ok = #changes == 2
		and changes[1].index == 2
		and changes[1].text:match("Apariencia: d3=2 %-> Normal")
		and changes[2].index == 3
		and changes[2].text:match("Personalidad: d6=4")
	if test("batch processes all indented sub-lines", ok) then
		passed = passed + 1
	else
		failed = failed + 1
	end
end

do
	local gen_lines = {
		"gen: Generate",
		"  Apariencia: d3",
		"",
		"  Personalidad: d6",
		"Break",
		"  Should not process",
	}
	local changes = roll_line.process_gen_block(1, gen_lines, test_tables)
	local ok = #changes == 2
		and changes[1].index == 2
		and changes[2].index == 4
	if test("skips empty lines and stops at non-indented", ok) then
		passed = passed + 1
	else
		failed = failed + 1
	end
end

do
	local changes = roll_line.process_gen_block(1, { "gen: Nothing" }, test_tables)
	if test("no indented lines returns empty", #changes == 0) then
		passed = passed + 1
	else
		failed = failed + 1
	end
end

do
	local gen_lines = {
		"gen: End",
		"  d6",
		"  Apariencia: d3",
	}
	local changes = roll_line.process_gen_block(1, gen_lines, test_tables)
	local ok = #changes == 2
		and changes[1].index == 2
		and changes[1].text:match("^  d6=4")
		and changes[2].index == 3
		and changes[2].text:match("Apariencia: d3=2 %-> Normal")
	if test("works at end of buffer with bare dice", ok) then
		passed = passed + 1
	else
		failed = failed + 1
	end
end

do
	local gen_lines = {
		"gen: Only indented",
		"  Apariencia: d3",
	}
	local changes = roll_line.process_gen_block(1, gen_lines, test_tables)
	local ok = #changes == 1 and changes[1].index == 2
	if test("processes single sub-line", ok) then
		passed = passed + 1
	else
		failed = failed + 1
	end
end

do
	local gen_lines = {
		"gen: Mixed content",
		"  d6",
		"  Label: d3",
		"  plain text without dice",
		"  tbl: Forest (d6)",
	}
	local changes = roll_line.process_gen_block(1, gen_lines, test_tables)
	local ok = #changes == 3
		and changes[1].text:match("^  d6=4")
		and changes[2].text:match("Label: d3=2")
		and changes[3].text:match("tbl: Forest d6=4 %-> Deer")
	if test("processes mixed sub-line types", ok) then
		passed = passed + 1
	else
		failed = failed + 1
	end
end

do
	-- Simulate full buffer with table def + gen block + duplicate tbl: inside gen
	local buffer_lines = {
		"tbl: Apariencia (d3)",
		"  1: Feo",
		"  2: Normal",
		"  3: Hermoso",
		"gen: Generate NPC",
		"  Apariencia: d3",
		"  Personalidad: d6",
		"  tbl: Apariencia (d3)",
	}
	local tables = T.parse_tables(buffer_lines)
	local changes = roll_line.process_gen_block(5, buffer_lines, tables)
	local ok = #changes == 3
		and changes[1].text:match("Apariencia: d3=2 %-> Normal")
		and changes[2].text:match("Personalidad: d6=4")
		and changes[3].text:match("tbl: Apariencia d3=2 %-> Normal")
	if test("gen: block with duplicate tbl: definition resolves correctly", ok) then
		passed = passed + 1
	else
		failed = failed + 1
	end
end

print()
print("=== process_line (no match cases) ===")

do
	local r = roll_line.process_line("not a table or dice line", test_tables)
	if test("plain text returns nil", r == nil) then
		passed = passed + 1
	else
		failed = failed + 1
	end
end

do
	local r = roll_line.process_line("", test_tables)
	if test("empty line returns nil", r == nil) then
		passed = passed + 1
	else
		failed = failed + 1
	end
end

do
	local r = roll_line.process_line("  ", test_tables)
	if test("whitespace line returns nil", r == nil) then
		passed = passed + 1
	else
		failed = failed + 1
	end
end

do
	local r = roll_line.process_line(nil, test_tables)
	if test("nil line returns nil", r == nil) then
		passed = passed + 1
	else
		failed = failed + 1
	end
end

print()
print("=== roll_current_line (Neovim integration) ===")

do
	reset_state()
	local set_lines_args = nil
	_G.vim.api.nvim_buf_get_lines = function() return { "", "tbl: Forest (d6)" } end
	_G.vim.api.nvim_buf_set_lines = function(bufnr, start, e, strict, lines)
		set_lines_args = { bufnr = bufnr, start = start, e = e, lines = lines }
	end
	_G.vim.api.nvim_win_get_cursor = function() return { 2, 0 } end

	roll_line.roll_current_line()

	local ok = set_lines_args ~= nil
		and set_lines_args.start == 1
		and set_lines_args.e == 2
		and set_lines_args.lines[1]:match("tbl: Forest d6=4")
	if test("roll_current_line replaces line", ok) then
		passed = passed + 1
	else
		failed = failed + 1
	end
end

do
	reset_state()
	local notified = nil
	_G.vim.api.nvim_buf_get_lines = function() return { "", "plain text" } end
	_G.vim.notify = function(msg, level)
		notified = { msg = msg, level = level }
	end
	_G.vim.api.nvim_win_get_cursor = function() return { 2, 0 } end

	roll_line.roll_current_line()

	if test("no notation notifies info", notified ~= nil and notified.msg:match("No dice notation")) then
		passed = passed + 1
	else
		failed = failed + 1
	end
end

do
	reset_state()
	local notified = nil
	_G.vim.api.nvim_buf_get_lines = function() return {} end
	_G.vim.notify = function(msg, level)
		notified = { msg = msg, level = level }
	end
	_G.vim.api.nvim_win_get_cursor = function() return { 1, 0 } end

	roll_line.roll_current_line()

	if test("no line notifies warn", notified ~= nil and notified.msg:match("No line to roll")) then
		passed = passed + 1
	else
		failed = failed + 1
	end
end

do
	reset_state()
	local changes = {}
	_G.vim.api.nvim_buf_get_lines = function()
		return {
			"tbl: Apariencia (d3)",
			"  1: Feo",
			"  2: Normal",
			"  3: Hermoso",
			"gen: Generate NPC",
			"  Apariencia: d3",
			"  Personalidad: d6",
		}
	end
	_G.vim.api.nvim_buf_set_lines = function(bufnr, start, e, strict, lines)
		table.insert(changes, { start = start, e = e, lines = lines })
	end
	_G.vim.api.nvim_win_get_cursor = function() return { 5, 0 } end

	roll_line.roll_current_line()

	local ok = #changes == 2
		and changes[1].start == 5
		and changes[1].lines[1]:match("Apariencia: d3=2 %-> Normal")
		and changes[2].start == 6
		and changes[2].lines[1]:match("Personalidad: d6=4")
	if test("roll_current_line handles gen: header batch", ok) then
		passed = passed + 1
	else
		failed = failed + 1
	end
end

do
	reset_state()
	local notified = nil
	_G.vim.api.nvim_buf_get_lines = function()
		return { "", "gen: Nothing" }
	end
	_G.vim.notify = function(msg, level)
		notified = { msg = msg, level = level }
	end
	_G.vim.api.nvim_win_get_cursor = function() return { 2, 0 } end

	roll_line.roll_current_line()

	if test("gen: with no sub-lines notifies info", notified ~= nil and notified.msg:match("No indented dice lines")) then
		passed = passed + 1
	else
		failed = failed + 1
	end
end

print()
print("=" .. string.rep("=", 60))
print(string.format("RESULTS: %d passed, %d failed", passed, failed))
print("=" .. string.rep("=", 60))

if failed > 0 then
	os.exit(1)
end

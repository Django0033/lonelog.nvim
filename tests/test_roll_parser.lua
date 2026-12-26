#!/usr/bin/env lua

-- ============================================================================
-- ROLL LINE PARSER TEST SCRIPT
-- ============================================================================
--
-- Unit tests for `lonelog.parsers.roll`, the pure parser of a Lonelog dice
-- line. The parser receives a line and returns its components; it never
-- touches the editor.
--
-- The mock of `vim` below is only there to follow the conventions of the
-- other test scripts: the parser itself needs no editor API at all.

package.path = package.path .. ";./lua/?.lua"

_G.vim = {
	deepcopy = function(t)
		local function deepcopy(obj)
			if type(obj) == "table" then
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
		for k, v in pairs(t1) do
			result[k] = v
		end
		for k, v in pairs(t2) do
			result[k] = v
		end
		return result
	end,
	o = { columns = 80, lines = 24 },
	fn = {
		getline = function() return "" end,
		col = function() return 1 end,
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
	split = function(s, p, o)
		local r = {}
		for w in s:gmatch("[^" .. p .. "]+") do
			table.insert(r, w)
		end
		return r
	end,
	tbl_keys = function(t)
		local r = {}
		for k in pairs(t) do
			table.insert(r, k)
		end
		return r
	end,
	list_slice = function(list, first, last)
		local r = {}
		for i = first, last do
			if list[i] == nil then
				break
			end
			table.insert(r, list[i])
		end
		return r
	end,
}

local roll = require("lonelog.parsers.roll")

local passed, failed = 0, 0

--- Print the outcome of one test.
local function check(name, ok, issues)
	if ok then
		passed = passed + 1
		print(string.format("PASS %s", name))
	else
		failed = failed + 1
		print(string.format("FAIL %s", name))
		for _, issue in ipairs(issues or {}) do
			print("     " .. issue)
		end
	end
end

--- Compare two values, reporting the difference.
local function same(got, want)
	if got == want then
		return true
	end
	return false, string.format("expected %s, got %s", tostring(want), tostring(got))
end

--- Compare two lists of numbers.
local function same_list(got, want)
	if type(got) ~= "table" then
		return false, string.format("expected a list of %d items, got %s", #want, tostring(got))
	end
	if #got ~= #want then
		return false, string.format("expected %d items, got %d", #want, #got)
	end
	for index = 1, #want do
		if got[index] ~= want[index] then
			return false, string.format("item %d: expected %s, got %s", index, tostring(want[index]), tostring(got[index]))
		end
	end
	return true
end

--- Assert the components of a parsed line.
-- @param name string Test name
-- @param line string Line to parse
-- @param expected table Expected components
local function expect(name, line, expected)
	local parsed, err = roll.parse(line)
	if not parsed then
		check(name, false, { "the line was not parsed: " .. tostring(err) })
		return
	end

	local issues = {}

	if expected.label ~= nil then
		local ok, issue = same(parsed.label, expected.label)
		if not ok then
			table.insert(issues, "label: " .. issue)
		end
	end
	if expected.notation ~= nil then
		local ok, issue = same(parsed.notation, expected.notation)
		if not ok then
			table.insert(issues, "notation: " .. issue)
		end
	end
	if expected.total ~= nil then
		local ok, issue = same(parsed.total, expected.total)
		if not ok then
			table.insert(issues, "total: " .. issue)
		end
	end
	if expected.result ~= nil then
		local ok, issue = same(parsed.result, expected.result)
		if not ok then
			table.insert(issues, "result: " .. issue)
		end
	end
	if expected.legacy ~= nil then
		local ok, issue = same(parsed.legacy, expected.legacy)
		if not ok then
			table.insert(issues, "legacy: " .. issue)
		end
	end
	if expected.raw ~= nil then
		local ok, issue = same(parsed.raw, expected.raw)
		if not ok then
			table.insert(issues, "raw: " .. issue)
		end
	end
	if expected.notations ~= nil then
		local ok, issue = same_list(parsed.notations, expected.notations)
		if not ok then
			table.insert(issues, "notations: " .. issue)
		end
	end
	if expected.rolls ~= nil then
		local ok, issue = same_list(parsed.rolls, expected.rolls)
		if not ok then
			table.insert(issues, "rolls: " .. issue)
		end
	end
	if expected.context_help ~= nil then
		local ok, issue = same_list(parsed.context.help, expected.context_help)
		if not ok then
			table.insert(issues, "context.help: " .. issue)
		end
	end
	if expected.context_hinder ~= nil then
		local ok, issue = same_list(parsed.context.hinder, expected.context_hinder)
		if not ok then
			table.insert(issues, "context.hinder: " .. issue)
		end
	end
	if expected.comparison_op ~= nil then
		local op = parsed.comparison and parsed.comparison.op
		local ok, issue = same(op, expected.comparison_op)
		if not ok then
			table.insert(issues, "comparison.op: " .. issue)
		end
	end
	if expected.comparison_value ~= nil then
		local value = parsed.comparison and parsed.comparison.value
		local ok, issue = same(value, expected.comparison_value)
		if not ok then
			table.insert(issues, "comparison.value: " .. issue)
		end
	end
	if expected.target_op ~= nil then
		local op = parsed.target and parsed.target.op
		local ok, issue = same(op, expected.target_op)
		if not ok then
			table.insert(issues, "target.op: " .. issue)
		end
	end
	if expected.target_label ~= nil then
		local label = parsed.target and parsed.target.label
		local ok, issue = same(label, expected.target_label)
		if not ok then
			table.insert(issues, "target.label: " .. issue)
		end
	end
	if expected.target_value ~= nil then
		local value = parsed.target and parsed.target.value
		local ok, issue = same(value, expected.target_value)
		if not ok then
			table.insert(issues, "target.value: " .. issue)
		end
	end
	if expected.target_values ~= nil then
		local values = parsed.target and parsed.target.values
		local ok, issue = same_list(values, expected.target_values)
		if not ok then
			table.insert(issues, "target.values: " .. issue)
		end
	end

	check(name, #issues == 0, issues)
end

--- Assert that a component is absent.
local function expect_absent(name, line, key)
	local parsed, err = roll.parse(line)
	if not parsed then
		check(name, false, { "the line was not parsed: " .. tostring(err) })
		return
	end
	local value = parsed[key]
	if value == nil then
		check(name, true)
	else
		check(name, false, { string.format("%s: expected nil, got %s", key, tostring(value)) })
	end
end

print("=" .. string.rep("=", 70))
print("ROLL LINE PARSER TEST SUITE")
print("=" .. string.rep("=", 70))
print()

-- ---------------------------------------------------------------------------
-- Canonical shapes
-- ---------------------------------------------------------------------------

expect(
	"canonical: label, notation, total, target and verdict",
	"d: Sigilo d6=5 vs ND 4 -> Éxito",
	{
		label = "Sigilo",
		notation = "d6",
		total = 5,
		target_op = "vs",
		target_label = "ND",
		target_value = 4,
		result = "Éxito",
	}
)

expect(
	"canonical: a label with spaces is kept whole",
	"d: Forzar cerradura d20+3=17 vs CD 15 -> Éxito",
	{
		label = "Forzar cerradura",
		notation = "d20+3",
		total = 17,
		target_label = "CD",
		target_value = 15,
		result = "Éxito",
	}
)

expect(
	"canonical: a line without a label",
	"d: 2d6=9 -> Impacto Fuerte",
	{
		notation = "2d6",
		total = 9,
		result = "Impacto Fuerte",
	}
)

expect(
	"canonical: a bare line has no verdict",
	"d: 2d6+2=9",
	{
		notation = "2d6+2",
		total = 9,
	}
)

expect_absent("canonical: a bare line has no verdict text", "d: 2d6+2=9", "result")

expect(
	"canonical: a label without a dice expression",
	"d: Hackear terminal (gastar 1 Equipo) -> Éxito",
	{
		label = "Hackear terminal",
		result = "Éxito",
	}
)

expect(
	"canonical: several expressions on one line",
	"d: 2d6, 1d8",
	{
		notations = { "2d6", "1d8" },
	}
)

expect(
	"canonical: individual results written after the expression",
	"d: Golpear 2d6+2[4, 3]=9 -> Impacto",
	{
		label = "Golpear",
		notation = "2d6+2",
		rolls = { 4, 3 },
		total = 9,
		result = "Impacto",
	}
)

expect(
	"canonical: results written after the equal sign",
	"d: Acechar 3d6=6,5,2 -> Éxito (6)",
	{
		label = "Acechar",
		notation = "3d6",
		rolls = { 6, 5, 2 },
	}
)

expect(
	"canonical: a modifier hint after the results",
	"d: 2d6=2,4 keep highest -> Sí",
	{
		notation = "2d6",
		rolls = { 2, 4 },
		result = "Sí",
	}
)

expect(
	"canonical: a fate expression",
	"d: Superar 4dF=+1 (++0-) +3=4 vs 2 -> Éxito",
	{
		label = "Superar",
		notation = "4dF",
		total = 4,
		target_value = 2,
		result = "Éxito",
	}
)

expect(
	"canonical: a lowercase fate expression",
	"d: 4df[-1, 0, 1, 0] = 0",
	{
		notation = "4df",
		total = 0,
	}
)

expect(
	"canonical: a question before the marker",
	"? ¿Me nota el guardia? (Poco probable) d: d100=83 vs 25 (CF 5) -> No",
	{
		notation = "d100",
		total = 83,
		target_value = 25,
		result = "No",
	}
)

-- ---------------------------------------------------------------------------
-- Roll context
-- ---------------------------------------------------------------------------

expect(
	"context: a helping context before the expression",
	"d: Investigar +[Bondadoso, Ingenuo] 2d6=8 -> Mixto",
	{
		label = "Investigar",
		context_help = { "Bondadoso", "Ingenuo" },
		notation = "2d6",
		total = 8,
		result = "Mixto",
	}
)

expect(
	"context: a hindering context before the expression",
	"d: Sigilo +[cobertura] -[herido] d6=3 vs ND 4 -> Fallo",
	{
		label = "Sigilo",
		context_help = { "cobertura" },
		context_hinder = { "herido" },
		notation = "d6",
		total = 3,
		target_label = "ND",
		result = "Fallo",
	}
)

expect(
	"context: the context does not alter the total",
	"d: Investigar +[Bondadoso, Ingenuo] 2d6=8 -> Mixto",
	{
		total = 8,
	}
)

-- ---------------------------------------------------------------------------
-- Context and individual results are not confused
-- ---------------------------------------------------------------------------

expect(
	"disambiguation: context before the expression, results after it",
	"d: Golpear +[flanqueo] -[herido] 2d6+2[4, 3]=9 -> Impacto",
	{
		label = "Golpear",
		context_help = { "flanqueo" },
		context_hinder = { "herido" },
		notation = "2d6+2",
		rolls = { 4, 3 },
		total = 9,
		result = "Impacto",
	}
)

expect(
	"disambiguation: brackets after the expression without numbers are context",
	"d: Etiqueta 2d6 [tags] = 8",
	{
		label = "Etiqueta",
		context_help = { "tags" },
		notation = "2d6",
		total = 8,
	}
)

-- ---------------------------------------------------------------------------
-- Core comparison semantics
-- ---------------------------------------------------------------------------

expect(
	"comparison: a greater-or-equal comparison after the total",
	"d: Sigilo d6=5 >= 4 -> S",
	{
		notation = "d6",
		total = 5,
		comparison_op = ">=",
		comparison_value = 4,
		result = "S",
	}
)

expect(
	"comparison: a less-than comparison after the total",
	"d: Sigilo d6=5 < 6 -> F",
	{
		notation = "d6",
		total = 5,
		comparison_op = "<",
		comparison_value = 6,
		result = "F",
	}
)

expect(
	"comparison: a bare comparison without any dice expression",
	"d: 5≥4 -> S",
	{
		total = 5,
		comparison_op = ">=",
		comparison_value = 4,
		result = "S",
	}
)

expect(
	"comparison: a bare less-than comparison",
	"d: 2<4 -> F",
	{
		total = 2,
		comparison_op = "<",
		comparison_value = 4,
		result = "F",
	}
)

expect_absent("comparison: a bare comparison has no dice expression", "d: 5≥4 -> S", "notation")

expect(
	"comparison: a comparison without a written total stays a core comparison",
	"d: Sigilo d6 >= 4",
	{
		label = "Sigilo",
		notation = "d6",
		comparison_op = ">=",
		comparison_value = 4,
	}
)

expect_absent(
	"comparison: a no-total comparison has no written total",
	"d: Sigilo d6 >= 4",
	"total"
)

expect(
	"comparison: a no-total pool-shaped line is read as a core comparison",
	"d: 5d6>=5",
	{
		notation = "5d6",
		comparison_op = ">=",
		comparison_value = 5,
	}
)

do
	local no_total_line = "d: Sigilo d6 >= 4"
	local parsed_no_total = roll.parse(no_total_line)
	local span_text = parsed_no_total and parsed_no_total.expr_span
		and no_total_line:sub(parsed_no_total.expr_span.start, parsed_no_total.expr_span.finish)
	check("comparison: the no-total expression span covers only the dice", span_text == "d6", {
		"expected d6, got " .. tostring(span_text),
	})
end

for _, case in ipairs({
	{ "d: Sigilo d6 > 4", ">" },
	{ "d: Sigilo d6 < 4", "<" },
	{ "d: Sigilo d6 <= 4", "<=" },
	{ "d: Sigilo d6 ≥ 4", ">=" },
	{ "d: Sigilo d6 ≤ 4", "<" },
}) do
	local parsed_operator = roll.parse(case[1])
	check(
		"comparison: no-total operator " .. case[2] .. " on " .. case[1],
		parsed_operator
			and parsed_operator.notation == "d6"
			and parsed_operator.comparison
			and parsed_operator.comparison.op == case[2],
		{
			"notation=" .. tostring(parsed_operator and parsed_operator.notation)
				.. " op=" .. tostring(parsed_operator and parsed_operator.comparison and parsed_operator.comparison.op),
		}
	)
end

expect(
	"comparison: a vs target is neutral and carries no comparison",
	"d: Peligro d6+2=6 vs 4,8 -> Impacto Débil",
	{
		label = "Peligro",
		notation = "d6+2",
		total = 6,
		target_op = "vs",
		target_values = { 4, 8 },
		result = "Impacto Débil",
	}
)

expect(
	"comparison: a vs target with a single value",
	"d: d100=60 vs 35 -> No",
	{
		notation = "d100",
		total = 60,
		target_op = "vs",
		target_value = 35,
		result = "No",
	}
)

-- ---------------------------------------------------------------------------
-- The pool compare point belongs to the dice expression
-- ---------------------------------------------------------------------------

expect(
	"pool: a compare point inside the expression stays in the notation",
	"d: 5d6>=5 = 3",
	{
		notation = "5d6>=5",
		total = 3,
	}
)

expect(
	"pool: a constant modifier stays in the notation",
	"d: 2d6+3",
	{
		notation = "2d6+3",
	}
)

expect_absent(
	"pool: a compare point inside the expression is not a core comparison",
	"d: 5d6>=5 = 3",
	"comparison"
)

expect_absent(
	"core: a compare point after the total is not part of the notation",
	"d: Sigilo d6=5 >= 4 -> S",
	"target"
)

-- ---------------------------------------------------------------------------
-- Deprecated shapes
-- ---------------------------------------------------------------------------

expect(
	"deprecated: a less-or-equal comparison keeps its current meaning",
	"d: 2≤4 -> Fallo",
	{
		total = 2,
		comparison_op = "<",
		comparison_value = 4,
		result = "Fallo",
		legacy = true,
	}
)

expect(
	"deprecated: a verdict without an arrow",
	"d: 5≥4 S",
	{
		total = 5,
		comparison_op = ">=",
		comparison_value = 4,
		result = "S",
		legacy = true,
	}
)

expect(
	"deprecated: a bracketed context after the expression",
	"d: Etiqueta 2d6 [tags] = 8",
	{
		label = "Etiqueta",
		context_help = { "tags" },
		notation = "2d6",
		total = 8,
		legacy = true,
	}
)

expect(
	"deprecated: individual results with a spaced equal sign",
	"d: 2d6+3[4, 2] = 10",
	{
		notation = "2d6+3",
		rolls = { 4, 2 },
		total = 10,
	}
)

-- ---------------------------------------------------------------------------
-- Compact oracle forms
-- ---------------------------------------------------------------------------

expect(
	"oracle: a compact response with the dice expression",
	"-> No, pero... (d6=4)",
	{
		notation = "d6",
		total = 4,
		result = "No, pero...",
	}
)

expect(
	"oracle: a bare response",
	"-> No, pero...",
	{
		result = "No, pero...",
	}
)

expect(
	"oracle: a complete response",
	"d: d100=60 vs 35 -> No",
	{
		notation = "d100",
		total = 60,
		target_value = 35,
		result = "No",
	}
)

expect(
	"oracle: a trailing note is not part of the verdict",
	"d: Sigilo d6=3 vs ND 4 -> Fallo (retcon: olvidé el +1 por cobertura — en realidad 4 vs ND 4, Éxito)",
	{
		label = "Sigilo",
		notation = "d6",
		total = 3,
		target_label = "ND",
		target_value = 4,
		result = "Fallo",
	}
)

-- ---------------------------------------------------------------------------
-- Contract of the parser itself
-- ---------------------------------------------------------------------------

expect(
	"contract: the raw line is kept verbatim",
	"d: Sigilo d6=5 vs ND 4 -> Éxito",
	{
		raw = "d: Sigilo d6=5 vs ND 4 -> Éxito",
	}
)

check(
	"contract: an empty line is rejected with a message",
	(function()
		local parsed, err = roll.parse("   ")
		return parsed == nil and err ~= nil
	end)(),
	{ "expected nil and an error message" }
)

check(
	"contract: a line without any dice structure is rejected with a message",
	(function()
		local parsed, err = roll.parse("Y N Ya Na Yb Nb Yx Nx")
		return parsed == nil and err ~= nil
	end)(),
	{ "expected nil and an error message" }
)

check(
	"contract: the parser is pure and never calls the editor API",
	(function()
		local original = _G.vim.api.nvim_buf_get_lines
		_G.vim.api.nvim_buf_get_lines = function()
			error("the parser must not touch the editor")
		end
		local ok = pcall(function()
			roll.parse("d: Sigilo d6=5 vs ND 4 -> Éxito")
			roll.parse("d: 5≥4 S")
			roll.parse("d: Golpear +[flanqueo] 2d6+2[4, 3]=9 -> Impacto")
		end)
		_G.vim.api.nvim_buf_get_lines = original
		return ok
	end)(),
	{ "the parser called a mocked editor function" }
)

print()
print("=" .. string.rep("=", 70))
print(string.format("RESULTS: %d passed, %d failed", passed, failed))
print("=" .. string.rep("=", 70))

if failed > 0 then
	os.exit(1)
end

#!/usr/bin/env lua
-- Test script for the oracle notation parser (lua/lonelog/parsers/oracle.lua)
-- and its integration with the roll and prose parsers.

package.path = package.path .. ";./lua/?.lua"

local oracle_notation = require("lonelog.parsers.oracle")
local roll = require("lonelog.parsers.roll")
local prose = require("lonelog.parsers.prose")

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

check("question text and trailing plausibility parse", function()
	local question = oracle_notation.parse_question("? ¿El nudo aguanta? (Probable)")
	assert_true(question ~= nil, "question should parse")
	assert_eq(question.text, "¿El nudo aguanta?", "question text")
	assert_eq(question.plausibility, "Probable", "plausibility")
end)

check("question without plausibility parses with nil plausibility", function()
	local question = oracle_notation.parse_question("? Is anyone home?")
	assert_true(question ~= nil, "question should parse")
	assert_eq(question.text, "Is anyone home?", "question text")
	assert_eq(question.plausibility, nil, "no plausibility")
end)

check("non-question lines are rejected", function()
	assert_eq(oracle_notation.parse_question("d: 2d6"), nil)
	assert_eq(oracle_notation.parse_question("plain text"), nil)
end)

check("every response code has its meaning", function()
	local expected = {
		Y = "Yes",
		N = "No",
		Ya = "Yes, and...",
		Na = "No, and...",
		Yb = "Yes, but...",
		Nb = "No, but...",
		Yx = "Exceptional yes",
		Nx = "Exceptional no",
	}
	for code, meaning in pairs(expected) do
		assert_eq(oracle_notation.code_meaning(code), meaning, code)
	end
	assert_eq(oracle_notation.code_meaning("nb"), "No, but...", "case-insensitive lookup")
	assert_eq(oracle_notation.code_meaning("Z"), nil, "unknown code")
end)

check("a response code list parses in order", function()
	local codes = oracle_notation.parse_codes("Y N Ya Na Yb Nb Yx Nx")
	assert_true(codes ~= nil, "code list should parse")
	assert_eq(#codes, 8, "all eight codes")
	local expected = { "Y", "N", "Ya", "Na", "Yb", "Nb", "Yx", "Nx" }
	for index, code in ipairs(expected) do
		assert_eq(codes[index], code, "code " .. index)
	end
end)

check("unknown tokens reject the whole code list", function()
	assert_eq(oracle_notation.parse_codes("Y Z"), nil)
	assert_eq(oracle_notation.parse_codes(""), nil)
end)

check("prose collects question lines with line numbers", function()
	local parsed = prose.parse_prose({
		"? ¿El nudo aguanta? (Probable)",
		'Alex: "Hello"',
		"? Is anyone home?",
	})
	assert_eq(#parsed.questions, 2, "two questions")
	assert_eq(parsed.questions[1].text, "¿El nudo aguanta?", "first question text")
	assert_eq(parsed.questions[1].plausibility, "Probable", "first plausibility")
	assert_eq(parsed.questions[1].line, 1, "first line")
	assert_eq(parsed.questions[2].text, "Is anyone home?", "second question text")
	assert_eq(parsed.questions[2].plausibility, nil, "second no plausibility")
	assert_eq(parsed.questions[2].line, 3, "second line")
	assert_eq(#parsed.dialogues, 1, "dialogue still parsed")
end)

check("a coded oracle answer exposes its code and meaning", function()
	local parsed = roll.parse("-> Nb (d6=3)")
	assert_true(parsed ~= nil, "line should parse")
	assert_eq(parsed.result, "Nb", "written result kept")
	assert_eq(parsed.result_code, "Nb", "result code")
	assert_eq(parsed.result_meaning, "No, but...", "result meaning")
	assert_eq(parsed.notation, "d6", "compact roll notation")
	assert_eq(parsed.total, 3, "compact roll total")
end)

check("a bare coded answer exposes its code and meaning", function()
	local parsed = roll.parse("-> Y")
	assert_true(parsed ~= nil, "line should parse")
	assert_eq(parsed.result, "Y", "written result kept")
	assert_eq(parsed.result_code, "Y", "result code")
	assert_eq(parsed.result_meaning, "Yes", "result meaning")
end)

check("a full word answer is not treated as a code", function()
	local parsed = roll.parse("d: d100=60 vs 35 -> No")
	assert_true(parsed ~= nil, "line should parse")
	assert_eq(parsed.result, "No", "result kept")
	assert_eq(parsed.result_code, nil, "no result code")
end)

print()
print(string.format("RESULTS: %d passed, %d failed", passed, failed))

if failed > 0 then
	os.exit(1)
end

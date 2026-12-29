-- ============================================================================
-- Roll line parser
-- ============================================================================
--
-- Parses a Lonelog dice line into its components. The parser is a pure
-- function over strings: it never touches the editor, it only reads a line
-- and returns what the line says.
--
-- The canonical v1.7 shape is
--
--     d: [label] <context> <dice>[+mod]=<total> [vs <target>] -> <result>
--
-- and the deprecated shapes of Appendix E are parsed with the meaning they
-- have today.
--
-- The distinction that matters most: a compare point inside the dice
-- expression belongs to the dice grammar (it is a pool) and stays part of
-- `notation`, while a compare point after the written total is a core
-- comparison that drives the verdict. With no written total, a compare point
-- is a core comparison so the roll completes with a total and a verdict.

local M = {}

-- Unicode comparison operators and their canonical form. The deprecated
-- "less or equal" reads as "<", keeping the meaning it has today.
local UNICODE_OPERATORS = {
	["≥"] = ">=",
	["≤"] = "<",
}

-- The dice token: an optional count, the letter d and the kind of die.
local DICE_PATTERN = "%d*%s*[dD][%dFf%%][%w%.]*"

-- Modifiers that may follow the dice token inside the same notation. A
-- compare point is a pool only when the line writes a total; without one it
-- is a core comparison that drives the verdict.
local SUFFIX_PATTERNS = {
	{ pattern = "^%s*[<>]=%s*%d+", compare = true },
	{ pattern = "^%s*!=%s*%d+" },
	{ pattern = "^%s*[<>]%s*%d+", compare = true },
	{ pattern = "^%s*!" },
	{ pattern = "^%s*[+-]%s*%d+" },
	{ pattern = "^%s*[kK][hHlL]?%d+" },
	{ pattern = "^%s*[dD][hHlL]%d+" },
}

-- ---------------------------------------------------------------------------
-- Small helpers
-- ---------------------------------------------------------------------------

--- Remove the leading and the trailing whitespace of a string.
--- @param text string
--- @return string
local function trim(text)
	return (text:gsub("^%s+", ""):gsub("%s+$", ""))
end

--- Split a text on a separator, ignoring separators inside brackets.
--- @param text string
--- @param separator string
--- @return string[]
local function split_top_level(text, separator)
	local parts = {}
	local current = {}
	local depth = 0

	for index = 1, #text do
		local char = text:sub(index, index)
		if char == "[" or char == "(" then
			depth = depth + 1
		elseif char == "]" or char == ")" then
			depth = depth - 1
		end
		if char == separator and depth == 0 then
			table.insert(parts, table.concat(current))
			current = {}
		else
			table.insert(current, char)
		end
	end
	table.insert(parts, table.concat(current))

	return parts
end

--- Collect the bracketed groups of a text with their positions.
--- @param text string
--- @return table[] groups Each with first, last and content
local function find_groups(text)
	local groups = {}
	for first, content, last in text:gmatch("()%[(.-)%]()") do
		table.insert(groups, { first = first, last = last, content = content })
	end
	return groups
end

--- Read a comma separated list of numbers.
--- @param text string
--- @return number[]|nil values Nil when the text is not a list of numbers
local function read_numbers(text)
	local values = {}
	for value in text:gmatch("[^,%s]+") do
		local number = tonumber(value)
		if not number then
			return nil
		end
		table.insert(values, number)
	end
	if #values == 0 then
		return nil
	end
	return values
end

--- Read a comma separated list of words.
--- @param text string
--- @return string[]
local function read_words(text)
	local words = {}
	for word in text:gmatch("[^,]+") do
		local trimmed = trim(word)
		if trimmed ~= "" then
			table.insert(words, trimmed)
		end
	end
	return words
end

--- Find the last equal sign that is not part of a comparison operator.
--- @param text string
--- @return number|nil position
local function last_plain_equals(text)
	local found = nil
	local init = 1

	while true do
		local first, last = text:find("=", init, true)
		if not first then
			break
		end
		local previous = first > 1 and text:sub(first - 1, first - 1) or ""
		if previous ~= ">" and previous ~= "<" and previous ~= "!" and previous ~= "=" then
			found = first
		end
		init = last + 1
	end

	return found
end

--- Find the first dice token of a text.
--- @param text string
--- @return number|nil first, number|nil last Positions of the token
local function find_dice_token(text)
	local first, last = text:find(DICE_PATTERN)
	if not first then
		return nil, nil
	end
	return first, last
end

--- Read the modifiers that follow the dice token.
--- @param text string
--- @param last number Position of the end of the dice token
--- @param exclude_compare boolean Whether to leave a compare point out
--- @return number end_pos Position of the end of the notation
local function read_suffix(text, last, exclude_compare)
	for _, entry in ipairs(SUFFIX_PATTERNS) do
		if not (exclude_compare and entry.compare) then
			local matched = text:match(entry.pattern, last + 1)
			if matched then
				return last + #matched
			end
		end
	end
	return last
end

--- Find the last occurrence of a text in another text.
local function find_last(haystack, needle, init)
	local position = init
	local found = nil
	while true do
		local first, last = haystack:find(needle, position, true)
		if not first then
			break
		end
		found = first
		position = last + 1
	end
	return found
end

--- Build the span of a piece of text inside the original line.
--- @param text string Text that holds the piece
--- @param first number Position of the piece in the text
--- @param finish number Position of the end of the piece
--- @param base number Offset of the text in the original line
--- @return table span
local function build_span(text, first, finish, base)
	local piece = text:sub(first, finish)
	local leading = #(piece:match("^%s*") or "")
	local trailing = #(piece:match("%s*$") or "")
	return {
		start = base + first + leading,
		finish = base + finish - trailing,
	}
end

--- Normalise a comparison operator.
--- @param operator string
--- @return string canonical, boolean deprecated
local function normalize_operator(operator)
	local canonical = UNICODE_OPERATORS[operator]
	if canonical then
		return canonical, true
	end
	return operator, false
end

--- Remove a trailing parenthetical group.
--- @param text string
--- @return string head, string|nil group The content of the group
local function split_trailing_group(text)
	local head, first, last = text:match("^(.-)%s*()%b()()$")
	if not head then
		return text, nil
	end
	return trim(head), text:sub(first + 1, last - 1)
end

--- Tell whether a text carries a dice expression.
--- @param text string
--- @return boolean
local function is_dice_expression(text)
	text = trim(text)
	if find_dice_token(text) then
		return true
	end
	return text:match("^%s*%d+%s*[<>≤≥]") ~= nil
end

--- Clean a label: no trailing parenthetical, no empty string.
--- @param text string
--- @return string|nil
local function clean_label(text)
	text = trim(text)
	local head = text:match("^(.-)%s*%b()$")
	if head then
		text = trim(head)
	end
	if text == "" then
		return nil
	end
	return text
end

--- Add the values of a bracket group to the roll context.
--- @param content string
--- @param context table Context table with help and hinder lists
--- @param sign string Sign written before the group, if any
local function add_context(content, context, sign)
	local key = (sign == "-") and "hinder" or "help"
	for _, word in ipairs(read_words(content)) do
		table.insert(context[key], word)
	end
end

--- Remove the bracketed groups of a text and collect them as roll context.
--- @param text string
--- @param context table Context table with help and hinder lists
--- @return string text The text without the groups
local function strip_context(text, context)
	local groups = find_groups(text)

	for index = #groups, 1, -1 do
		local group = groups[index]
		local sign = ""
		if group.first > 1 then
			local char = text:sub(group.first - 1, group.first - 1)
			if char == "+" or char == "-" then
				sign = char
			end
		end
		add_context(group.content, context, sign)
		local cut = group.first
		if sign ~= "" then
			cut = group.first - 1
		end
		text = text:sub(1, cut - 1) .. text:sub(group.last + 1)
	end

	return text
end

--- Read a "vs" target.
--- @param text string Text that follows the operator
--- @return table|nil target
local function read_target(text)
	text = trim(text)

	-- A parenthetical after the target is extra information, not the target.
	local head, group = split_trailing_group(text)
	if group then
		text = head
	end

	local target = { op = "vs" }

	if text:find(",", 1, true) then
		local values = read_numbers(text)
		if not values then
			return nil
		end
		target.values = values
		return target
	end

	local label, value = text:match("^(%a+)%s+(%d+)$")
	if label then
		target.label = label
		target.value = tonumber(value)
		return target
	end

	local single = text:match("^(%d+)$")
	if single then
		target.value = tonumber(single)
		return target
	end

	return nil
end

--- Comparison operators, longest first. The Unicode forms are the same
--- operators written with a different character.
local COMPARISON_OPERATORS = { ">=", "<=", "!=", "≥", "≤", ">", "<" }

--- Read a comparison operator at the start of a text.
--- @param text string
--- @return string|nil operator, string|nil rest
local function read_operator(text)
	text = trim(text)
	for _, operator in ipairs(COMPARISON_OPERATORS) do
		if text:sub(1, #operator) == operator then
			return operator, text:sub(#operator + 1)
		end
	end
	return nil, nil
end

--- Read the comparison or the target that follows the written total.
--- @param text string
--- @param out table Component table being filled
local function read_after_total(text, out)
	text = trim(text)
	if text == "" then
		return
	end

	local versus = text:match("^[vV][sS]%s+(.*)$")
	if versus then
		local target = read_target(versus)
		if target then
			out.target = target
		end
		return
	end

	local operator, rest = read_operator(text)
	if operator then
		local value = rest:match("^%s*(%d+)$")
		if value then
			local canonical, deprecated = normalize_operator(operator)
			out.comparison = { op = canonical, value = tonumber(value) }
			if deprecated then
				out.legacy = true
			end
		end
	end
end

--- Read the total written after the equal sign.
--- @param text string
--- @param out table Component table being filled
--- @param base number Offset of the text in the original line
local function read_total(text, out, base)
	local _, digits, number, rest = text:match("^()%s*()(%d+)%s*(.*)$")
	if not number then
		return
	end

	rest = trim(rest)

	if rest:sub(1, 1) == "," then
		-- The written value is a list of individual die results.
		local list, note = rest:match("^([%d,%s]*)(.*)$")
		local values = read_numbers(list)
		if values then
			table.insert(values, 1, tonumber(number))
			out.rolls = values
			out.total_span = { start = base + digits, finish = base + digits + #number - 1 }
			local hint = trim(note):lower()
			if hint:find("keep highest", 1, true) then
				local best = values[1]
				for _, value in ipairs(values) do
					if value > best then
						best = value
					end
				end
				out.total = best
			elseif hint:find("keep lowest", 1, true) then
				local worst = values[1]
				for _, value in ipairs(values) do
					if value < worst then
						worst = value
					end
				end
				out.total = worst
			else
				local sum = 0
				for _, value in ipairs(values) do
					sum = sum + value
				end
				out.total = sum
			end
		end
		return
	end

	out.total = tonumber(number)
	out.total_span = { start = base + digits, finish = base + digits + #number - 1 }
	read_after_total(rest, out)
end

--- Read a single dice expression: label, context, notation and rolls.
--- @param text string
--- @param out table Component table being filled
--- @param base number Offset of the text in the original line
--- @param has_total boolean Whether the line writes a total
--- @return string|nil rest Text that follows the expression
local function read_expression(text, out, base, has_total)
	local first, last = find_dice_token(text)
	if not first then
		return nil
	end

	local notation_end = read_suffix(text, last, not has_total)
	out.notation = trim(text:sub(first, notation_end))
	out.expr_span = build_span(text, first, notation_end, base)

	local before = text:sub(1, first - 1)
	local after = text:sub(notation_end + 1)

	local label = clean_label(strip_context(before, out.context))
	if label then
		out.label = label
	end

	for _, group in ipairs(find_groups(after)) do
		local values = read_numbers(group.content)
		if values then
			out.rolls = values
		else
			-- Brackets that are not die results are context of the
			-- deprecated shape.
			add_context(group.content, out.context, "")
			out.legacy = true
			-- The context sits between the expression and the total: the
			-- rewrite must leave it where it is.
			out.context_span = { start = base + notation_end + group.last, finish = base + notation_end + group.last }
		end
	end

	return trim(after)
end

--- Read a line that carries several dice expressions.
--- @param text string
--- @param out table Component table being filled
--- @param base number Offset of the text in the original line
--- @return boolean parsed
local function read_multi_expression(text, out, base)
	local parts = split_top_level(text, ",")
	if #parts < 2 then
		return false
	end

	local notations = {}
	local spans = {}
	local label
	local offset = 0
	for index, part in ipairs(parts) do
		local first, last = find_dice_token(part)
		if not first then
			return false
		end
		local notation_end = read_suffix(part, last)
		local notation = trim(part:sub(first, notation_end))
		table.insert(notations, notation)
		local span = build_span(part, first, notation_end, base + offset)
		span.notation = notation
		table.insert(spans, span)
		if index == 1 then
			label = clean_label(strip_context(part:sub(1, first - 1), out.context))
		else
			strip_context(part:sub(1, first - 1), out.context)
		end
		offset = offset + #part + 1
	end

	out.notations = notations
	out.expr_spans = spans
	if label then
		out.label = label
	end

	return true
end

--- Parse the body of a dice line, that is the text after the "d:" marker.
--- @param body string
--- @param out table Component table being filled
--- @param base number Offset of the body in the original line
--- @return string|nil rest Text that may hold a verdict without an arrow
local function read_body(body, out, base)
	local equals = last_plain_equals(body)
	local left, after_equals

	if equals then
		left = body:sub(1, equals - 1)
		after_equals = body:sub(equals + 1)
	else
		left = body
	end

	if after_equals then
		read_total(after_equals, out, base + equals)
	end

	if read_multi_expression(left, out, base) then
		return nil
	end

	local rest = read_expression(left, out, base, after_equals ~= nil)
	if rest then
		read_after_total(rest, out)
		return nil
	end

	-- No dice expression: the line may carry a bare comparison.
	local number, rest = left:match("^%s*(%d+)%s*(.*)$")
	if number then
		local operator, after_operator = read_operator(rest)
		local value, remainder
		if after_operator then
			value, remainder = after_operator:match("^%s*(%d+)%s*(.*)$")
		end
		if operator and value then
			local canonical, deprecated = normalize_operator(operator)
			out.total = tonumber(number)
			out.comparison = { op = canonical, value = tonumber(value) }
			if deprecated then
				out.legacy = true
			end
			return trim(remainder)
		end
	end

	out.label = clean_label(left)
	return nil
end

--- Find the "d:" marker of a line.
--- @param text string
--- @return number|nil first, number|nil last
local function find_marker(text)
	local init = 1
	while true do
		local first, last = text:find("d:", init, true)
		if not first then
			return nil, nil
		end
		local previous = first > 1 and text:sub(first - 1, first - 1) or ""
		if not previous:match("%w") then
			return first, last
		end
		init = last + 1
	end
end

--- Parse a dice line into its components.
--- @param line string The line to parse
--- @return table|nil components, string|nil error_message
function M.parse(line)
	if type(line) ~= "string" then
		return nil, "a dice line must be a string"
	end

	local raw = line
	local text = trim(line)
	local base = #(raw:match("^%s*") or "")

	if text == "" then
		return nil, "empty dice line"
	end

	local has_marker = find_marker(text) ~= nil
	local starts_with_arrow = text:match("^%->") ~= nil

	if not has_marker and not starts_with_arrow then
		return nil, "not a dice line"
	end

	local out = {
		label = nil,
		context = { help = {}, hinder = {} },
		notation = nil,
		notations = {},
		rolls = nil,
		total = nil,
		comparison = nil,
		target = nil,
		result = nil,
		result_code = nil,
		result_meaning = nil,
		legacy = false,
		raw = raw,
	}

	-- Split the line at the arrow that carries the verdict.
	local head, tail = text:match("^(.-)%s*%->%s*(.*)$")
	if not head then
		head = text
	end

	local result_text
	local paren_dice

	if tail then
		local rest, group = split_trailing_group(tail)
		result_text = rest
		if group and is_dice_expression(group) then
			paren_dice = group
		end
	end

	-- Split the head at the marker.
	local prefix, body
	local marker_first = find_marker(head)
	local body_base

	if marker_first then
		prefix = trim(head:sub(1, marker_first - 1))
		body = head:sub(marker_first + 2)
		body_base = base + marker_first + 1
	else
		prefix = ""
		body = head
		body_base = base
	end

	local remainder = read_body(body, out, body_base)

	if result_text == nil and remainder and remainder ~= "" then
		-- The deprecated shape that writes the verdict without an arrow.
		result_text = remainder
		out.legacy = true
	end

	if result_text and result_text ~= "" then
		out.result = result_text
		local position = find_last(raw, result_text, 1)
		if position then
			out.result_span = { start = position, finish = position + #result_text - 1 }
		end
		local oracle_notation = require("lonelog.parsers.oracle")
		local code = oracle_notation.normalize_code(result_text)
		local meaning = code and oracle_notation.code_meaning(code) or nil
		if meaning then
			out.result_code = code
			out.result_meaning = meaning
		end
	end

	-- A label written before the marker belongs to the line.
	if not out.label and prefix ~= "" then
		out.label = clean_label(prefix)
	end

	if paren_dice then
		local extra = {
			context = { help = {}, hinder = {} },
			notations = {},
			legacy = false,
		}
		read_body(paren_dice, extra, base)
		out.notation = extra.notation or out.notation
		out.total = extra.total or out.total
		out.rolls = extra.rolls or out.rolls
		out.comparison = out.comparison or extra.comparison
		out.target = out.target or extra.target
	end

	if not out.notation and #out.notations == 0 and not out.total and not out.result and not out.label then
		return nil, "not a dice line"
	end

	return out
end

return M

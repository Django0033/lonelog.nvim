local M = {}
local tables_parser = nil

local function tp()
	if not tables_parser then
		tables_parser = require("lonelog.parsers.tables")
	end
	return tables_parser
end

local function normalize(notation)
	if notation:match("^[dD]") then
		return "1" .. notation
	end
	return notation
end

local function parse_tbl_line(line)
	local T = tp()
	local header = T.parse_header(line)
	if header then
		return header
	end
	local rolled = T.parse_roll_line(line)
	if rolled and rolled.dice then
		return { name = rolled.name, dice = rolled.dice }
	end
	return nil
end

local function extract_label_notation(line)
	local trimmed = line:match("^%s*(.-)%s*$")
	if not trimmed then return nil end
	if trimmed:lower():match("^[tdg]%l+:") then return nil end
	local _, _, label, notation = trimmed:find("^([^:([]+):%s*(%d*[dD][%d]+)")
	if not label or not notation then return nil end
	return {
		label = label:match("^%s*(.-)%s*$"):lower(),
		notation = notation,
	}
end

--- Replace a span of a line with a text.
--- @param line string
--- @param start number First byte of the span
--- @param finish number Last byte of the span
--- @param text string
--- @return string
local function splice(line, start, finish, text)
	return line:sub(1, start - 1) .. text .. line:sub(finish + 1)
end

--- Tell whether a notation carries a compare point or a special suffix. Those
--- notations are written with a space before the equal sign.
--- @param notation string
--- @return boolean
local function needs_space(notation)
	if notation:match("[<>]") then
		return true
	end
	if notation:sub(-1) == "!" then
		return true
	end
	local suffix = notation:match("(%a+)$") or ""
	return suffix == "r" or suffix == "u" or suffix == "cs" or suffix == "cf"
end

--- Rewrite a dice line: only the rolled region changes, every other byte of
--- the line stays where it was.
--- @param line string
--- @return string|nil output, string|nil error_message
local function rewrite_d_line(line)
	local components, err = require("lonelog.parsers.roll").parse(line)
	if not components then
		return nil, err
	end

	local dice = require("lonelog.dice")
	local total = components.total
	local region_start, region_end, replacement

	if #components.notations > 1 then
		-- Several expressions: roll every one of them and write the totals back.
		local spans = components.expr_spans
		local pieces = {}
		for index, span in ipairs(spans) do
			local result, roll_error = dice.roll(span.notation)
			if not result then
				return nil, roll_error
			end
			table.insert(pieces, span.notation .. "=" .. tostring(result.total))
			if index < #spans then
				local gap = line:sub(span.finish + 1, spans[index + 1].start - 1)
				table.insert(pieces, gap:find("=") and ", " or gap)
			end
		end
		replacement = table.concat(pieces)
		region_start = spans[1].start
		region_end = spans[#spans].finish
	elseif components.expr_span then
		local result, roll_error = dice.roll(components.notation)
		if not result then
			return nil, roll_error
		end
		total = result.total
		region_start = components.expr_span.start
		region_end = components.expr_span.finish
		replacement = components.notation
		if components.context_span then
			-- The context follows the expression: it stays outside the
			-- rewritten region.
			region_start = components.context_span.finish + 1
			replacement = ""
		end
		if components.rolls and #components.rolls > 0 and result.rolls and #result.rolls > 0 then
			-- The line carried a breakdown: the fresh one replaces it.
			replacement = replacement .. "[" .. table.concat(result.rolls, ", ") .. "]"
		end
		replacement = replacement
			.. (needs_space(components.notation) and " = " or "=")
			.. tostring(total)
		if components.total_span then
			region_end = components.total_span.finish
			local gap = line:sub(components.expr_span.finish + 1, components.total_span.start - 1)
			if gap:find("%)") then
				return nil, "unsupported roll line shape"
			end
		elseif components.rolls and #components.rolls > 0 then
			-- A breakdown without a total: the breakdown is refreshed as well.
			local close = line:find("]", region_end + 1, true)
			if close then
				region_end = close
			end
		end
	end

	local output = line

	-- The verdict is rewritten only when the line derives it.
	local verdict = require("lonelog.parsers.verdict")
	local token = verdict.rewrite_result(components, total)
	if token and token ~= components.result and components.result_span then
		output = splice(output, components.result_span.start, components.result_span.finish, token)
	end

	if replacement then
		output = splice(output, region_start, region_end, replacement)
	end

	if components.total_span == nil
		and components.result == nil
		and verdict.derives(components.comparison)
		and total ~= nil
	then
		-- A line without a written total gains its canonical verdict.
		local success = verdict.evaluate(components.comparison, total)
		local finished = success and "Success" or "Fail"
		local head = output:match("^(.-)%->%s*$")
		if head then
			output = head .. "-> " .. finished
		else
			output = output .. " -> " .. finished
		end
	end

	return output
end

local function roll_table_result(line, info, tables)
	local table_def = tables and tables[info.name:lower()]
	if not table_def then
		return nil
	end
	local dice_notation = info.dice or table_def.dice
	if not dice_notation then
		return nil
	end

	local dice = require("lonelog.dice")
	local result, err = dice.roll(normalize(dice_notation))
	if not result then
		return nil, err
	end

	local entry_text = tp().resolve_entry(table_def, result.total)
	local indent = line:match("^(%s*)")
	local prefix = info.prefix or "tbl"
	local head = indent .. prefix .. ": " .. info.name
	if info.colon then
		head = head .. ":"
	end
	local output = head .. " " .. dice_notation .. "=" .. result.total
	if entry_text then
		output = output .. " -> " .. entry_text
	end
	return output
end

local function find_axis_table(tables, axis)
	if not tables then
		return nil
	end
	local lower = axis:lower()
	if tables[lower] then
		return tables[lower]
	end
	local suffix = " " .. lower
	local found = nil
	for key, def in pairs(tables) do
		local name = tostring(def.name or key):lower()
		if name:sub(-#suffix) == suffix then
			if found then
				return nil
			end
			found = def
		end
	end
	return found
end

local function roll_axis_result(line, info, tables)
	local table_def = find_axis_table(tables, info.axis)
	if not table_def then
		return nil
	end
	local dice = require("lonelog.dice")
	local result, err = dice.roll(normalize(info.dice))
	if not result then
		return nil, err
	end
	local entry_text = tp().resolve_entry(table_def, result.total)
	local indent = line:match("^(%s*)")
	local output = indent .. info.axis .. ": " .. info.dice .. "=" .. result.total
	if entry_text then
		output = output .. " -> " .. entry_text
	end
	return output
end

function M.process_line(line, tables)
	if not line then
		return nil
	end
	local trimmed = line:match("^%s*(.-)%s*$")
	if not trimmed or trimmed == "" then
		return nil
	end

	local lower = trimmed:lower()

	local result_info = tp().parse_result_line(trimmed)
	if result_info then
		return roll_table_result(line, result_info, tables)
	end

	if lower:match("^tbl:") then
		local info = parse_tbl_line(line)
		if not info then
			return nil
		end

		if not info.dice then
			local table_def = tables and tables[info.name:lower()]
			if table_def and table_def.dice then
				info.dice = table_def.dice
			else
				return nil
			end
		end

		local table_def = tables and tables[info.name:lower()]
		if not table_def then
			return nil
		end

		local dice_notation = normalize(info.dice)
		local dice = require("lonelog.dice")
		local result, err = dice.roll(dice_notation)
		if not result then
			return nil, err
		end

		local entry_text = tp().resolve_entry(table_def, result.total)
		local indent = line:match("^(%s*)")
		local output = indent .. "tbl: " .. info.name .. " " .. info.dice .. "=" .. result.total
		if entry_text then
			output = output .. " -> " .. entry_text
		end
		return output
	end

	if lower:match("^d:") then
		return rewrite_d_line(line)
	end

	local axis_info = tp().parse_axis_line(trimmed)
	if axis_info then
		return roll_axis_result(line, axis_info, tables)
	end

	local label_info = extract_label_notation(line)
	if label_info then
		local table_def = tables and tables[label_info.label]
		local dice_notation = normalize(label_info.notation)
		local dice = require("lonelog.dice")
		local result, err = dice.roll(dice_notation)
		if not result then
			return nil, err
		end

		local entry_text = table_def and tp().resolve_entry(table_def, result.total)
		local indent = line:match("^(%s*)")
		local _, _, orig_label, orig_notation = line:find("^%s*([^:([]+):%s*(%d*[dD][%d]+)")
		local output = indent .. orig_label .. ": " .. orig_notation .. "=" .. result.total
		if entry_text then
			output = output .. " -> " .. entry_text
		end
		return output
	end

	if not lower:match("^[tdg]%l+:") then
		local bare_notation = trimmed:match("^(%d*[dD][%d]+)$")
		if bare_notation then
			local dice_notation = normalize(bare_notation)
			local dice = require("lonelog.dice")
			local result, err = dice.roll(dice_notation)
			if not result then return nil, err end
			local indent = line:match("^(%s*)")
			return indent .. bare_notation .. "=" .. result.total
		end
	end

	return nil
end

function M.process_gen_block(header_line_num, lines, tables)
	if not lines or #lines == 0 then return {} end
	local changes = {}
	local i = header_line_num + 1
	while i <= #lines do
		local next_line = lines[i]
		if not next_line then break end
		if next_line:match("^%s+") then
			local result, err = M.process_line(next_line, tables)
			if result then
				table.insert(changes, { index = i, text = result })
			end
			i = i + 1
		elseif next_line:match("^%s*$") then
			i = i + 1
		else
			break
		end
	end
	return changes
end

function M.roll_current_line()
	local bufnr = vim.api.nvim_get_current_buf()
	local cursor = vim.api.nvim_win_get_cursor(0)
	local line_num = cursor[1]
	local lines = vim.api.nvim_buf_get_lines(bufnr, 0, -1, false)
	local current_line = lines[line_num]

	if not current_line then
		vim.notify("lonelog: No line to roll", vim.log.levels.WARN)
		return
	end

	local trimmed = current_line:match("^%s*(.-)%s*$")
	local tables = tp().parse_tables(lines)

	if trimmed and trimmed:lower():match("^gen:") and not tp().parse_result_line(trimmed) then
		local changes = M.process_gen_block(line_num, lines, tables)
		if #changes == 0 then
			vim.notify("lonelog: No indented dice lines to roll under gen:", vim.log.levels.INFO)
			return
		end
		for _, change in ipairs(changes) do
			vim.api.nvim_buf_set_lines(bufnr, change.index - 1, change.index, false, { change.text })
		end
		return
	end

	local result, err = M.process_line(current_line, tables)
	if not result then
		if err then
			vim.notify("lonelog: " .. tostring(err), vim.log.levels.ERROR)
		else
			vim.notify("lonelog: No dice notation found on this line", vim.log.levels.INFO)
		end
		return
	end

	vim.api.nvim_buf_set_lines(bufnr, line_num - 1, line_num, false, { result })
end

return M

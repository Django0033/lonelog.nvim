local M = {}

local function trim(text)
	return (text:gsub("^%s+", ""):gsub("%s+$", ""))
end

local LEGACY_META_LABELS = {
	reminder = "todo",
	["house rule"] = "house",
}

---Parse the content of a meta note into label, normalized label and text.
---@param content string Text inside the parentheses
---@param line number|nil Line number of the note
---@return table note { content, label?, normalized_label?, text, line }
function M.parse_meta_note(content, line)
	content = content or ""
	local inner = trim(content)
	local label, body = inner:match("^([a-z][a-z%s%-_]*):%s*(.*)$")
	local note = {
		content = content,
		line = line,
	}
	if label then
		label = trim(label):gsub("%s+", " ")
		if label ~= "" then
			local normalized = label:lower()
			note.label = label
			note.normalized_label = LEGACY_META_LABELS[normalized] or normalized
			note.text = trim(body or "")
			return note
		end
	end
	note.text = inner
	return note
end

local function classify(trimmed)
	-- Note: `-` is a magic character in Lua patterns (lazy repetition operator).
	-- Must escape literal dashes with `%-`.
	if trimmed:match("^\\%-%-%-") then
		return "narrative" -- \---
	elseif trimmed:match("^%-%-%-\\") then
		return "narrative" -- ---\
	elseif trimmed:match("^%-%-%-$") then
		return "narrative" -- exactly ---
	elseif trimmed:match("^%(") then
		return "meta"
	end
	return "text"
end

--- Parse session lines into structured prose elements.
---@param lines string[] Array of lines (1-indexed, as from nvim_buf_get_lines)
---@return table { meta_notes = table[], dialogues = table[], narrative_blocks = table[], questions = table[] }
function M.parse_prose(lines)
	local result = {
		meta_notes = {},
		dialogues = {},
		narrative_blocks = {},
		questions = {},
	}

	local in_narrative = false
	local narrative_start = nil

	for line_num, line in ipairs(lines) do
		local trimmed = line:match("^%s*(.-)%s*$")
		if not trimmed or trimmed == "" then
			goto continue
		end

		local lt = classify(trimmed)

		-- Narrative block boundaries
		if lt == "narrative" then
			if trimmed == "\\---" then
				if not in_narrative then
					in_narrative = true
					narrative_start = line_num
				end
			elseif trimmed == "---\\" then
				if in_narrative and narrative_start then
					table.insert(result.narrative_blocks, {
						start_line = narrative_start,
						end_line = line_num,
					})
					in_narrative = false
					narrative_start = nil
				end
			elseif trimmed == "---" then
				if in_narrative then
					table.insert(result.narrative_blocks, {
						start_line = narrative_start,
						end_line = line_num,
					})
					in_narrative = false
					narrative_start = nil
				else
					in_narrative = true
					narrative_start = line_num
				end
			end
			goto continue
		end

		-- Oracle questions: ? text (optional likelihood)
		if trimmed:match("^%?") then
			local question = require("lonelog.parsers.oracle").parse_question(trimmed)
			if question then
				question.line = line_num
				table.insert(result.questions, question)
			end
			goto continue
		end

		-- Meta notes: (label: text) or a bare (text)
		if lt == "meta" then
			local content = trimmed:match("^%((.-)%)$")
			if content then
				table.insert(result.meta_notes, M.parse_meta_note(content, line_num))
			end
			goto continue
		end

		-- Dialogue: Name: "text" or Context (Name): "text"
		local speaker, text = trimmed:match("^([%w%s%(%)]+):%s*\"(.+)\"$")
		if speaker then
			speaker = speaker:match("^%s*(.-)%s*$")
			table.insert(result.dialogues, {
				speaker = speaker,
				text = text,
				line = line_num,
			})
			goto continue
		end

		::continue::
	end

	-- Close any unclosed narrative block at end of input
	if in_narrative and narrative_start then
		table.insert(result.narrative_blocks, {
			start_line = narrative_start,
			end_line = #lines,
		})
	end

	return result
end

return M

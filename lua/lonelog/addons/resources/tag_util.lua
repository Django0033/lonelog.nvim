local M = {}

local function trim(text)
	return (text:gsub("^%s+", ""):gsub("%s+$", ""))
end
M.trim = trim

--- Split tag fields on `|`, preserving empty fields and their order.
---@param inner string
---@return string[]
function M.split_fields(inner)
	local fields = {}
	local start = 1
	while true do
		local pos = inner:find("|", start, true)
		if not pos then
			table.insert(fields, inner:sub(start))
			break
		end
		table.insert(fields, inner:sub(start, pos - 1))
		start = pos + 1
	end
	return fields
end

--- Find all tags of a type on a line, with their positions.
---@param line string
---@param tag_type string
---@return table[]
function M.find_tags(line, tag_type)
	local tags = {}
	local init = 1
	while true do
		local first, last, found_type, content = line:find("%[([%a]+):([^%]]+)%]", init)
		if not first then
			break
		end
		if found_type == tag_type then
			table.insert(tags, {
				type = found_type,
				inner = content,
				start = first,
				finish = last,
				raw = line:sub(first, last),
			})
		end
		init = last + 1
	end
	return tags
end

--- Find the tag of a type at the cursor column (0-based), falling back to
--- the first matching tag on the line.
---@param line string
---@param col number|nil
---@param tag_type string
---@return table|nil
function M.find_tag_at_cursor(line, col, tag_type)
	local tags = M.find_tags(line, tag_type)
	if #tags == 0 then
		return nil
	end
	if type(col) == "number" then
		for _, tag in ipairs(tags) do
			if col >= tag.start - 1 and col <= tag.finish - 1 then
				return tag
			end
		end
	end
	return tags[1]
end

--- Replace the span of a tag in its line.
---@param line string
---@param tag table
---@param replacement string
---@return string
function M.replace_tag(line, tag, replacement)
	return line:sub(1, tag.start - 1) .. replacement .. line:sub(tag.finish + 1)
end

return M

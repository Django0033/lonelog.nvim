local M = {}

local function trim(text)
	return (text:gsub("^%s+", ""):gsub("%s+$", ""))
end

local function strip_prefix(text)
	local prefix, rest = text:match("^([%a]+):%s*(.+)$")
	if prefix and (prefix:lower() == "tbl" or prefix:lower() == "gen") then
		return prefix:lower(), rest
	end
	return nil
end

local function split_options(text)
	local options = {}
	for item in text:gmatch("[^,]+") do
		local value = trim(item)
		if value ~= "" then
			table.insert(options, value)
		end
	end
	return options
end

local function is_dice_notation(token)
	return token ~= nil and token:match("^%d*[dD][%w%%%.%+%-!]*$") ~= nil
end

function M.parse_tables(lines)
	local result = {}
	local current = nil

	for _, line in ipairs(lines) do
		local trimmed = line:match("^%s*(.-)%s*$")
		if trimmed == "" then
			goto continue
		end

		local header = M.parse_header(trimmed)
		if header and header.dice then
			if not result[header.name:lower()] then
				current = { name = header.name, dice = header.dice, entries = {} }
				result[header.name:lower()] = current
				if header.options then
					for idx, opt in ipairs(header.options) do
						table.insert(current.entries, { min = idx, max = idx, text = opt })
					end
					current = nil
				end
			else
				current = nil
			end
			goto continue
		end
		if header and not header.dice then
			if not result[header.name:lower()] then
				current = { name = header.name, dice = nil, entries = {} }
				result[header.name:lower()] = current
			end
			goto continue
		end

		if current and line:match("^%s+") then
			local min, max, text = trimmed:match("^(%d+)%s*%-%s*(%d+)%s*:%s*(.+)$")
			if not min then
				min, text = trimmed:match("^(%d+)%s*:%s*(.+)$")
				if min then
					max = min
				end
			end
			if min and text then
				table.insert(current.entries, {
					min = tonumber(min),
					max = tonumber(max or min),
					text = text:match("^%s*(.-)%s*$"),
				})
			end
			goto continue
		end

		if current then
			current = nil
		end

		::continue::
	end

	return result
end

function M.resolve_entry(table_def, value)
	for _, entry in ipairs(table_def.entries) do
		if value >= entry.min and value <= entry.max then
			return entry.text
		end
	end
	return nil
end

function M.parse_roll_line(line)
	local _, _, rest, value = line:find("^%s*tbl:%s*(.-)%s*=%s*([+-]?%d+)")
	if not rest then
		return nil
	end
	local dice = rest:match("(%d*[dD][%d]+)%s*$")
	local name = dice and rest:match("(.-)%s*%d*[dD][%d]+%s*$") or rest
	name = name:match("^%s*(.-)%s*$"):lower()
	return { name = name, value = tonumber(value), dice = dice }
end

---Parse a table result line, with or without a written roll, or the legacy
---`gen:` form. Returns nil for definitions and non-table lines.
---@param line string
---@return table|nil
function M.parse_result_line(line)
	local trimmed = trim(line or "")
	if trimmed == "" then
		return nil
	end
	local prefix, rest = strip_prefix(trimmed)
	if not prefix then
		return nil
	end

	-- Multi-axis result skeleton waiting for its roll: "tbl: NPC Role:".
	local colon_name = rest:match("^(.-):%s*$")
	if colon_name and trim(colon_name) ~= "" then
		return {
			prefix = prefix,
			name = trim(colon_name),
			dice = nil,
			value = nil,
			result = nil,
			colon = true,
			raw = trimmed,
		}
	end

	local left, result = rest:match("^(.-)%s*%-%>%s*(.+)$")
	if not left then
		return nil
	end
	left, result = trim(left), trim(result)
	if left == "" or result == "" then
		return nil
	end

	-- Multi-axis main result: "tbl: NPC Role: d6=2 -> Mercader".
	local name, dice, value = left:match("^(.-):%s*([^%s:]+)%s*=%s*([+-]?%d+)$")
	if name and trim(name) ~= "" and is_dice_notation(dice) then
		return {
			prefix = prefix,
			name = trim(name),
			dice = dice,
			value = tonumber(value),
			result = result,
			colon = true,
			raw = trimmed,
		}
	end

	-- Result with a written roll: "tbl: Loot d100=42 -> A broken sword".
	name, dice, value = left:match("^(.-)%s+([^%s]+)%s*=%s*([+-]?%d+)$")
	if name and trim(name) ~= "" and is_dice_notation(dice) then
		return {
			prefix = prefix,
			name = trim(name),
			dice = dice,
			value = tonumber(value),
			result = result,
			colon = false,
			raw = trimmed,
		}
	end

	-- Result with the roll omitted: "tbl: Loot -> A broken sword".
	return {
		prefix = prefix,
		name = left,
		dice = nil,
		value = nil,
		result = result,
		colon = false,
		raw = trimmed,
	}
end

---Parse a generator axis result line: "Trait: d6=6 -> Obsessive".
---@param line string
---@return table|nil
function M.parse_axis_line(line)
	local trimmed = trim(line or "")
	if trimmed == "" then
		return nil
	end
	local lower = trimmed:lower()
	if lower:match("^tbl:") or lower:match("^gen:") or lower:match("^d:") then
		return nil
	end

	local axis, dice, value, result =
		trimmed:match("^([^:]+):%s*([^%s:]+)%s*=%s*([+-]?%d+)%s*%-%>%s*(.+)$")
	if not axis or not is_dice_notation(dice) then
		return nil
	end
	axis, result = trim(axis), trim(result)
	if axis == "" or result == "" then
		return nil
	end
	return {
		axis = axis,
		dice = dice,
		value = tonumber(value),
		result = result,
		raw = trimmed,
	}
end

function M.parse_header(line)
	local trimmed = trim(line or "")
	if trimmed == "" then
		return nil
	end
	local prefix, rest = strip_prefix(trimmed)
	if not prefix then
		return nil
	end
	rest = trim(rest)
	if rest == "" then
		return nil
	end
	-- Result lines (arrow, written total or trailing colon skeleton) are not
	-- definitions.
	if rest:find("->", 1, true) or rest:find("=", 1, true) or rest:match(":%s*$") then
		return nil
	end

	local name, dice, bracket = rest:match("^(.-)%s*%(([^%)]+)%)%s*%[([^%]]+)%]%s*$")
	if name and trim(name) ~= "" and trim(dice) ~= "" then
		return {
			name = trim(name),
			dice = trim(dice),
			options = split_options(bracket),
			prefix = prefix,
		}
	end

	name, bracket = rest:match("^(.-)%s*%[([^%]]+)%]%s*$")
	if name and trim(name) ~= "" and trim(bracket) ~= "" then
		local options = split_options(bracket)
		return {
			name = trim(name),
			dice = "d" .. #options,
			options = options,
			prefix = prefix,
		}
	end

	name, dice = rest:match("^(.-)%s*%(([^%)]+)%)%s*$")
	if name and trim(name) ~= "" and trim(dice) ~= "" then
		return { name = trim(name), dice = trim(dice), options = nil, prefix = prefix }
	end

	return { name = rest, dice = nil, options = nil, prefix = prefix }
end

return M

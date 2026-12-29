-- The action actor notation.
--
-- Pure functions over strings: `@ text` is the primary PC, `@(Name) text` a
-- named actor, `@(A > B) text` lead/assist (A helps, B rolls) and `@(A+B)`
-- a joint action. The parser never touches the editor.

local M = {}

local function trim(text)
	return (text:gsub("^%s+", ""):gsub("%s+$", ""))
end

---Parse an action line and its actor form.
---@param line string
---@return table|nil action
function M.parse_action(line)
	if type(line) ~= "string" then
		return nil
	end
	local trimmed = trim(line)
	if trimmed:sub(1, 1) ~= "@" then
		return nil
	end

	local rest = trimmed:sub(2)
	local group, text = rest:match("^%s*%(([^%)]*)%)%s*(.*)$")
	if group ~= nil then
		group = trim(group)
		text = trim(text)
		if group == "" then
			return nil
		end

		local helper, roller = group:match("^(.-)%s*>%s*(.-)$")
		if helper then
			helper, roller = trim(helper), trim(roller)
			if helper == "" or roller == "" then
				return nil
			end
			return {
				kind = "assist",
				helper = helper,
				roller = roller,
				text = text,
			}
		end

		if group:find("+", 1, true) then
			local actors = {}
			for part in group:gmatch("[^+]+") do
				local name = trim(part)
				if name == "" then
					return nil
				end
				table.insert(actors, name)
			end
			if #actors < 2 then
				return nil
			end
			return {
				kind = "joint",
				actors = actors,
				text = text,
			}
		end

		return {
			kind = "actor",
			actor = group,
			text = text,
		}
	end

	return {
		kind = "primary",
		actor = nil,
		text = trim(rest),
	}
end

return M

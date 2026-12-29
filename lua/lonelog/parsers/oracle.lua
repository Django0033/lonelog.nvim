-- The oracle notation: question likelihood and the compact answer codes.
--
-- Pure functions over strings and tables so the notation is testable without
-- a single Neovim mock. The three answer forms (full, compact and bare) are
-- parsed by the roll line parser; this module owns the question metadata and
-- the code-to-meaning table.

local M = {}

local RESPONSE_CODES = {
	Y = "Yes",
	N = "No",
	Ya = "Yes, and...",
	Na = "No, and...",
	Yb = "Yes, but...",
	Nb = "No, but...",
	Yx = "Exceptional yes",
	Nx = "Exceptional no",
}

M.RESPONSE_CODES = RESPONSE_CODES
M.RESPONSE_CODE_ORDER = { "Y", "N", "Ya", "Na", "Yb", "Nb", "Yx", "Nx" }

local function trim(text)
	return (text:gsub("^%s+", ""):gsub("%s+$", ""))
end

---Normalize a response code to its written form (`Y`, `Ya`, `Nb`, ...).
---@param code any
---@return string|nil
function M.normalize_code(code)
	if type(code) ~= "string" then
		return nil
	end
	local token = trim(code)
	if token == "" then
		return nil
	end
	return token:sub(1, 1):upper() .. token:sub(2):lower()
end

---Return the meaning of a response code, or nil when it is not a code.
---@param code string
---@return string|nil
function M.code_meaning(code)
	local normalized = M.normalize_code(code)
	if not normalized then
		return nil
	end
	return RESPONSE_CODES[normalized]
end

---Parse a whitespace/comma separated list of response codes.
---@param text string
---@return string[]|nil codes Nil when any token is not a valid code
function M.parse_codes(text)
	if type(text) ~= "string" then
		return nil
	end
	local codes = {}
	for token in text:gmatch("[^,%s]+") do
		local normalized = M.normalize_code(token)
		if not normalized or not RESPONSE_CODES[normalized] then
			return nil
		end
		table.insert(codes, normalized)
	end
	if #codes == 0 then
		return nil
	end
	return codes
end

---Parse an oracle question line and its optional trailing likelihood.
---@param line string
---@return table|nil question { text, plausibility? }
function M.parse_question(line)
	if type(line) ~= "string" then
		return nil
	end
	local trimmed = trim(line)
	local rest = trimmed:match("^%?%s*(.*)$")
	if rest == nil then
		return nil
	end
	rest = trim(rest)

	local text, plausibility
	local head, group = rest:match("^(.-)%s*%(([^()]*)%)%s*$")
	if head then
		head = trim(head)
		group = trim(group)
		if head ~= "" then
			text = head
			plausibility = group ~= "" and group or nil
		else
			text = rest
		end
	else
		text = rest
	end

	if text == "" and not plausibility then
		return nil
	end
	return {
		text = text,
		plausibility = plausibility,
	}
end

return M

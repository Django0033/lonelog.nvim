-- ============================================================================
-- Verdict synonyms
-- ============================================================================
--
-- Only the tokens below are rewritten, and the rewritten token keeps the
-- language and the abbreviation of the token found in the line (design D5).

local M = {}

-- Every token maps to its language, its abbreviation and the two outcomes.
local SYNONYMS = {
	S = { language = "en", abbreviation = "short", positive = "S", negative = "F" },
	F = { language = "en", abbreviation = "short", positive = "S", negative = "F" },
	Success = { language = "en", abbreviation = "long", positive = "Success", negative = "Fail" },
	Fail = { language = "en", abbreviation = "long", positive = "Success", negative = "Fail" },
	["Éxito"] = { language = "es", abbreviation = "long", positive = "Éxito", negative = "Fallo" },
	["Fallo"] = { language = "es", abbreviation = "long", positive = "Éxito", negative = "Fallo" },
}

--- Read the synonym entry of a token.
--- @param token string
--- @return table|nil entry
function M.recognize(token)
	if type(token) ~= "string" then
		return nil
	end
	return SYNONYMS[token]
end

--- Tell whether a comparison derives a verdict. A "vs" target never does.
--- @param comparison table|nil
--- @return boolean
function M.derives(comparison)
	if comparison == nil then
		return false
	end
	local op = comparison.op
	return op == ">=" or op == ">" or op == "<" or op == "<="
end

--- Evaluate a comparison against a total.
--- @param comparison table
--- @param total number
--- @return boolean success
function M.evaluate(comparison, total)
	if comparison.op == ">=" then
		-- The total reaches the target.
		return total >= comparison.value
	end
	if comparison.op == ">" then
		-- The total strictly exceeds the target.
		return total > comparison.value
	end
	if comparison.op == "<" then
		-- The comparison states that the total fell short of the target.
		return not (total < comparison.value)
	end
	if comparison.op == "<=" then
		-- The comparison states that a total at or below the target falls short.
		return not (total <= comparison.value)
	end
	return false
end

--- Rewrite a verdict token, keeping its language and its abbreviation.
--- @param token string
--- @param success boolean Outcome of the roll
--- @return string|nil token
function M.rewrite(token, success)
	local entry = M.recognize(token)
	if not entry then
		return nil
	end
	return success and entry.positive or entry.negative
end

--- Rewrite the verdict of a line when the line allows it. Free text and a
--- "vs" target are left untouched.
--- @param components table Component table of the parsed line
--- @param total number Total the verdict is derived from
--- @return string|nil token
function M.rewrite_result(components, total)
	if not M.derives(components.comparison) or total == nil then
		return nil
	end
	return M.rewrite(components.result, M.evaluate(components.comparison, total))
end

return M

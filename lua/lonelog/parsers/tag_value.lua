-- The value model of a Lonelog tag.
--
-- A pure function over strings: it reads ONE tag value and returns the value
-- object that describes it. It never touches the buffer, the Neovim API or any
-- global state, so it can be tested without a single mock. The kinds follow
-- Appendix D section D.5.4, the deprecated shapes follow Appendix E section E.3.

local M = {}

-- U+00D7 MULTIPLICATION SIGN: the character that writes a count.
local MULT_SIGN = "\195\151"
-- U+2192 RIGHTWARDS ARROW: the unicode arrow of a replacement.
local RIGHT_ARROW = "\226\134\146"

local function trim(text)
  return (text:gsub("^%s+", ""):gsub("%s+$", ""))
end

-- A value object with every field of the shape.
local function new_value(kind, raw)
  return {
    kind = kind,
    raw = raw,
    value = nil,
    old = nil,
    new = nil,
    category = nil,
    members = {},
    field = nil,
    amount = nil,
    max = nil,
    deprecated = false,
    deprecated_shape = nil,
  }
end

-- Split a comma separated list into its trimmed members.
local function split_members(text)
  local members = {}
  for member in text:gmatch("[^,]+") do
    table.insert(members, trim(member))
  end
  return members
end

-- Read the syntax of a value, without the context of the tag it belongs to.
local function classify(text)
  -- A count: ×6, ×+2 or ×-1.
  local count_sign, count_number = text:match("^" .. MULT_SIGN .. "([%+%-]?)(%d+)$")
  if count_number then
    local value = new_value(count_sign == "" and "count_set" or "count_adjust", text)
    value.amount = tonumber(count_number)
    if count_sign == "-" then
      value.amount = -value.amount
    end
    return value
  end

  -- A numeric field: Stat+N or Stat-N adjusts it.
  local field, field_sign, field_number = text:match("^([^%s]+)([+-])(%d+)$")
  if field then
    local value = new_value("numeric_adjust", text)
    value.field = field
    value.amount = tonumber(field_number)
    if field_sign == "-" then
      value.amount = -value.amount
    end
    return value
  end

  -- A numeric field: Stat N fixes it, Stat N/M fixes it with a maximum.
  local set_field, set_number, rest = text:match("^([^%s]+)%s+(%d+)(.*)$")
  if set_field then
    local value = new_value("numeric_set", text)
    value.field = set_field
    value.amount = tonumber(set_number)
    local maximum = rest:match("^/(%d+)$")
    value.max = maximum and tonumber(maximum) or nil
    return value
  end

  -- A category: category:value, category:+value or category:-value.
  local category, body = text:match("^([%a][%w_%-]*):(.*)$")
  if category then
    body = trim(body)
    local kind = "category"
    local member_sign = body:sub(1, 1)
    if member_sign == "+" or member_sign == "-" then
      kind = member_sign == "+" and "category_add" or "category_remove"
      body = trim(body:sub(2))
    end
    if body ~= "" then
      local value = new_value(kind, text)
      value.category = category
      value.members = split_members(body)
      value.value = value.members[1]
      return value
    end
  end

  -- A replacement: old>new, old->new, or the same written with a unicode arrow.
  local old, new = text:match("^(.-)%->%s*(.-)$")
  if not old then
    old, new = text:match("^(.-)" .. RIGHT_ARROW .. "%s*(.-)$")
  end
  if not old then
    old, new = text:match("^(.-)%>%s*(.-)$")
  end
  if old then
    old, new = trim(old), trim(new)
    if old ~= "" and new ~= "" then
      local value = new_value("replacement", text)
      value.old = old
      value.new = new
      value.value = new
      return value
    end
  end

  -- A removal: -value.
  local body = text:match("^%-(.+)$")
  if body then
    local value = new_value("removal", text)
    value.value = trim(body)
    return value
  end

  -- An explicit addition: +value. The plugin's own convention, carried over
  -- so that the tags already written keep their meaning.
  body = text:match("^%+(.+)$")
  if body then
    local value = new_value("plain_add", text)
    value.value = trim(body)
    return value
  end

  -- A plain value: anything else. A value is never rejected.
  local value = new_value("plain", text)
  value.value = text
  return value
end

-- The deprecated shape of Appendix E section E.3 row 2: a plain value where a
-- category is now expected.
local NPC_PLAIN_SHAPE = "plain value where a category is now expected"

-- Apply the context of the tag a value belongs to. The deprecated shapes of
-- Appendix E section E.3 that are carried by a value depend on the type of
-- the tag: a thread carries a single state, a room carries its status in the
-- first position, and an NPC used to carry its state as a plain value.
local function apply_context(value, ctx)
  local tag_type = ctx.type and tostring(ctx.type):upper() or nil
  local position = ctx.position or 1
  if tag_type == "THREAD" then
    if value.kind == "plain" then
      value.kind = "thread_state"
      value.new = value.value
      value.deprecated = true
      value.deprecated_shape = "thread state written as a plain value"
    elseif value.kind == "replacement" then
      value.kind = "thread_state"
    end
  elseif tag_type == "R" then
    if position == 1 and value.kind == "plain" then
      value.kind = "category"
      value.category = "status"
      value.members = { value.value }
      value.deprecated = true
      value.deprecated_shape = "room status written as a plain value"
    end
  elseif tag_type == "N" then
    -- A plain value where a category is now expected. Whether the tag really
    -- carries that deprecated single-value shape is known only once every
    -- value of the tag is read, so parse_values settles it.
    if position == 1 and value.kind == "plain" then
      value.deprecated = true
      value.deprecated_shape = NPC_PLAIN_SHAPE
    end
  end
  return value
end

---Parse one tag value.
---@param raw string
---@param ctx table|nil context: { type = "N" }
---@return table|nil
function M.parse_value(raw, ctx)
  if type(raw) ~= "string" then
    return nil
  end
  local text = trim(raw)
  if text == "" then
    return nil
  end
  return apply_context(classify(text), ctx or {})
end

-- Settle the deprecated shape that depends on the whole tag. A plain value
-- where a category is now expected is the deprecated shape only when the tag
-- carries exactly one plain value and no category; a tag with more values is
-- the core's current form and is not deprecated.
local function settle_deprecated_shape(values, ctx)
  local tag_type = ctx.type and tostring(ctx.type):upper() or nil
  if tag_type ~= "N" then
    return
  end
  local plain_count = 0
  local has_category = false
  for _, value in ipairs(values) do
    if value.kind == "plain" then
      plain_count = plain_count + 1
    elseif value.kind == "category" or value.kind == "category_add" or value.kind == "category_remove" then
      has_category = true
    end
  end
  if plain_count == 1 and not has_category then
    return
  end
  for _, value in ipairs(values) do
    if value.deprecated_shape == NPC_PLAIN_SHAPE then
      value.deprecated = false
      value.deprecated_shape = nil
    end
  end
end

---Parse every value of a tag, in the order written.
---
---The deprecated shape of Appendix E section E.3 that carries a plain value
---where a category is now expected is a SINGLE-VALUE NPC tag: a tag that
---carries exactly one plain value and no category. The core's current form of
---an NPC, with several plain values or a category beside them, is not
---deprecated, so the flag is settled here, where the whole tag is known.
---@param raw string the text between the pipes
---@param ctx table|nil context: { type = "N" }
---@return table[]
function M.parse_values(raw, ctx)
  local values = {}
  if type(raw) ~= "string" then
    return values
  end
  ctx = ctx or {}
  for piece in (raw .. "|"):gmatch("([^|]*)|") do
    local text = trim(piece)
    if text ~= "" then
      local value_ctx = { type = ctx.type, position = #values + 1 }
      table.insert(values, M.parse_value(text, value_ctx))
    end
  end
  settle_deprecated_shape(values, ctx)
  return values
end

---Split a name that carries a deprecated shape.
---
---The type of the tag tells a count from a numeric field: an inventory name
---carries the count of the item it names, a wealth or party name carries the
---amount of the field it names.
---@param name string
---@param tag_type string|nil the type of the tag the name belongs to
---@return string name, table|nil embedded, boolean deprecated
function M.split_deprecated_name(name, tag_type)
  if type(name) ~= "string" then
    return name, nil, false
  end
  local text = trim(name)
  local kind = tag_type and tostring(tag_type):upper() or nil

  -- A count in the name: Bandits×6.
  local label, count_sign, count_number = text:match("^(.-)" .. MULT_SIGN .. "([%+%-]?)(%d+)$")
  if label and trim(label) ~= "" then
    local value = new_value(count_sign == "" and "count_set" or "count_adjust", text)
    value.value = trim(label)
    value.amount = tonumber(count_number)
    if count_sign == "-" then
      value.amount = -value.amount
    end
    value.deprecated = true
    value.deprecated_shape = "count in the name"
    return trim(label), value, true
  end

  -- Arithmetic in the name: Torch-1, Gold+15.
  local arithmetic_label, sign, number = text:match("^([^%s]+)([+-])(%d+)$")
  if arithmetic_label then
    local value
    if kind == "INV" then
      -- An inventory name carries the count of the item it names.
      value = new_value("count_adjust", text)
      value.value = arithmetic_label
      value.deprecated_shape = "count arithmetic in the name"
    else
      value = new_value("numeric_adjust", text)
      value.field = arithmetic_label
      value.deprecated_shape = kind == "PARTY" and "party arithmetic in the name"
        or (kind == "WEALTH" and "wealth arithmetic in the name" or "arithmetic in the name")
    end
    value.amount = tonumber(number)
    if sign == "-" then
      value.amount = -value.amount
    end
    value.deprecated = true
    return arithmetic_label, value, true
  end

  -- A total without an owner: Gold 45, Gold 150.
  local total_label, total = text:match("^([^%s]+)%s+(%d+)$")
  if total_label and (kind == "WEALTH" or kind == "PARTY" or kind == nil) then
    local value = new_value("numeric_set", text)
    value.field = total_label
    value.amount = tonumber(total)
    value.deprecated = true
    value.deprecated_shape = kind == "PARTY" and "party total without an owner"
      or (kind == "WEALTH" and "wealth total without an owner" or "total without an owner")
    return total_label, value, true
  end

  return name, nil, false
end

return M

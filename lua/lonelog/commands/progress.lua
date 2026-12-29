local M = {}

local TYPE_ALIASES = {
  E = { "E", "CLOCK" },
  CLOCK = { "E", "CLOCK" },
  TRACK = { "TRACK" },
  TIMER = { "TIMER" },
}

local function parse_value(val_str)
  if not val_str or val_str == "" then
    return nil, nil
  end
  local current, max_val = val_str:match("^(%d+)/(%d+)$")
  if current then
    return tonumber(current), tonumber(max_val)
  end
  local single = tonumber(val_str)
  if single then
    return single, nil
  end
  return nil, nil
end

function M.find_in_lines(lines, type_key, name)
  local patterns = TYPE_ALIASES[type_key:upper()]
  if not patterns then
    return nil
  end

  local lower_name = name:lower()

  for line_num, line in ipairs(lines) do
    for tag_type, content in line:gmatch("%[(%w+):([^%]]+)%]") do
      local type_upper = tag_type:upper()
      local type_match = false
      for _, p in ipairs(patterns) do
        if type_upper == p then
          type_match = true
          break
        end
      end
      if not type_match then
        goto continue
      end

      local segment = content:match("^([^%|]+)")
      if not segment then
        goto continue
      end

      local seg_name, val_str = segment:match("^(.-)%s+(%d+/?%d*)$")
      if not seg_name then
        goto continue
      end

      seg_name = seg_name:gsub("^%s+", ""):gsub("%s+$", "")

      if seg_name:lower() == lower_name then
        local current, max_val = parse_value(val_str)
        if current ~= nil then
          return {
            line_num = line_num,
            line_text = line,
            current = current,
            max = max_val,
            type_used = type_upper,
          }
        end
      end
      ::continue::
    end
  end

  return nil
end

function M.is_complete(type_key, current, max_val)
  local upper = type_key:upper()
  if upper == "TIMER" then
    return current <= 0
  end
  return max_val ~= nil and current >= max_val
end

-- The type key the resolver reports for the type a command asks for. A clock
-- and the deprecated event that carries a counter are the same element.
local function resolver_type_key(type_key)
  local upper = tostring(type_key or ""):upper()
  if upper == "E" or upper == "CLOCK" then
    return "CLOCK"
  end
  return upper
end

-- Find the element a command names: its resolved state and the tags that
-- mention it, in document order.
local function find_element(states, tags, type_key, name)
  local wanted = resolver_type_key(type_key)
  local lower = tostring(name or ""):lower()

  local state
  for _, candidate in ipairs(states or {}) do
    if tostring(candidate.type):upper() == wanted and tostring(candidate.name):lower() == lower then
      state = candidate
      break
    end
  end

  local mentions = {}
  for _, tag in ipairs(tags or {}) do
    if not tag.is_reference
      and tostring(tag.type):upper() == wanted
      and tostring(tag.name):lower() == lower then
      table.insert(mentions, tag)
    end
  end

  return state, mentions
end

-- The counter a mention carries, written the way it was written.
local function mention_counter_text(tag)
  local counter = tag.counter
  if type(counter) ~= "table" then
    return ""
  end
  if counter.kind == "relative" then
    local delta = counter.delta or 0
    return (delta < 0 and "-" or "+") .. tostring(math.abs(delta))
  end
  local text = tostring(counter.current or 0)
  if counter.max then
    text = text .. "/" .. tostring(counter.max)
  end
  return " " .. text
end

-- The counter an element writes when it is incremented, in the element's own
-- form: a clock and a track write "X/Y", a timer writes "X".
local function counter_text(type_key, current, max_val)
  if type_key == "TIMER" then
    return " " .. tostring(current)
  end
  if max_val then
    return " " .. tostring(current) .. "/" .. tostring(max_val)
  end
  return " " .. tostring(current)
end

-- Write the counter of a mention back into the line it was written on.
local function write_counter(line, tag, text)
  local body = tag.body or ""
  local rebuilt = "[" .. (tag.type_text or tag.type) .. ":" .. tag.name .. text
  if body ~= "" then
    rebuilt = rebuilt .. "|" .. body
  end
  rebuilt = rebuilt .. "]"

  local raw = tag.raw
  if type(raw) == "string" and not raw:find("\n", 1, true) then
    local from, to = line:find(raw, 1, true)
    if from then
      return line:sub(1, from - 1) .. rebuilt .. line:sub(to + 1)
    end
  end

  -- The tag spans several lines: replace the name and its counter only.
  local old_part = tag.name .. mention_counter_text(tag)
  local from, to = line:find(old_part, 1, true)
  if from then
    return line:sub(1, from - 1) .. tag.name .. text .. line:sub(to + 1)
  end

  return line
end

-- The result of the increment of one element.
local function increment_element(states, tags, type_key, name, max_default, lines)
  local state, mentions = find_element(states, tags, type_key, name)

  if state and state.counter then
    local type_used = tostring(state.type):upper()
    local current = state.counter.current or 0
    local max_val = state.counter.max

    -- Does the element carry an absolute counter anywhere?
    local has_absolute = false
    for _, tag in ipairs(mentions) do
      if tag.counter and tag.counter.kind == "absolute" then
        has_absolute = true
        break
      end
    end

    local last = mentions[#mentions]
    local last_is_relative = last and last.counter and last.counter.kind == "relative"

    -- A relative record has already been applied to build the resolved
    -- state. Materialise that state instead of adding the increment again.
    if has_absolute and last_is_relative then
      local line = write_counter(lines[last.line], last, counter_text(type_used, current, max_val))
      return {
        action = "incremented",
        line_num = last.line,
        new_value = current,
        current = current,
        max = max_val,
        line = line,
      }
    end

    if not M.is_complete(type_used, current, max_val) then
      local new_value = (type_used == "TIMER") and (current - 1) or (current + 1)

      if has_absolute and last then
        -- The last mention is the current record of the element: it carries
        -- the new counter, absolute, in the element's own form.
        local line = write_counter(lines[last.line], last, counter_text(type_used, new_value, max_val))
        return {
          action = "incremented",
          line_num = last.line,
          new_value = new_value,
          current = current,
          max = max_val,
          line = line,
        }
      end

      if last then
        -- The element was only ever recorded relatively: the increment is
        -- appended as a relative record.
        local delta = (type_used == "TIMER") and "-1" or "+1"
        local text = "[" .. (last.type_text or last.type) .. ":" .. state.name .. delta .. "]"
        return {
          action = "appended",
          line_num = #lines + 1,
          new_value = new_value,
          current = current,
          max = max_val,
          line = text,
        }
      end
    end
  end

  return {
    action = "insert_fresh",
    type_key = type_key,
    name = name,
    max_default = max_default or 5,
  }
end

function M.increment_in_lines(lines, type_key, name, max_default)
  local tags_mod = require("lonelog.parsers.tags")
  local state_mod = require("lonelog.parsers.tag_state")
  local tags = tags_mod.parse_lines(lines)
  local states = state_mod.resolve(tags)

  local result = increment_element(states, tags, type_key, name, max_default, lines)

  if result.action == "incremented" then
    lines[result.line_num] = result.line
  elseif result.action == "appended" then
    table.insert(lines, result.line)
  end

  return result
end

-- A progress tag the cursor row/column points at. The column is zero-based,
-- like vim.api.nvim_win_get_cursor. When the cursor is outside any tag, a
-- single progress tag on the line still counts.
function M.find_progress_tag_at_cursor(type_key, lines, row, col)
  local line = lines[row]
  if not line then
    return nil
  end
  local wanted = resolver_type_key(type_key)
  local tags_mod = require("lonelog.parsers.tags")
  local candidates = {}
  local inside_any_tag = false

  local init = 1
  while true do
    local from, to = line:find("%[[%#]?%w+:%s*[^%]]+%]", init)
    if not from then
      break
    end
    init = to + 1
    local raw = line:sub(from, to)
    local parsed = tags_mod.parse_tag(raw, row)
    if parsed then
      local cursor_inside = col >= from - 1 and col <= to - 1
      if cursor_inside then
        inside_any_tag = true
      end
      if resolver_type_key(parsed.type) == wanted then
        if cursor_inside then
          return parsed
        end
        table.insert(candidates, parsed)
      end
    end
  end

  if not inside_any_tag and #candidates == 1 then
    return candidates[1]
  end
  return nil
end

function M.tag_at_cursor(type_key)
  local bufnr = vim.api.nvim_get_current_buf()
  local lines = vim.api.nvim_buf_get_lines(bufnr, 0, -1, false)
  local cursor = vim.api.nvim_win_get_cursor(0)
  return M.find_progress_tag_at_cursor(type_key, lines, cursor[1], cursor[2])
end

function M.insert_fresh_tag(type_key, name, max_default, initial_value)
  local upper = type_key:upper()
  if upper == "TIMER" then
    return "[Timer:" .. name .. " " .. tostring(initial_value or 0) .. "]"
  end
  if upper == "E" or upper == "CLOCK" then
    return "[Clock:" .. name .. " 0/" .. (max_default or 5) .. "]"
  end
  return "[Track:" .. name .. " 0/" .. (max_default or 5) .. "]"
end

function M.check_needs_insert(type_key, name)
  local bufnr = vim.api.nvim_get_current_buf()
  local data = require("lonelog.cache").get(bufnr)
  local state = find_element(data.states, data.tags, type_key, name)
  if not state or not state.counter then
    return true
  end
  return M.is_complete(tostring(state.type):upper(), state.counter.current, state.counter.max)
end

function M.insert_timer(name, initial_value)
  local bufnr = vim.api.nvim_get_current_buf()
  local cursor = vim.api.nvim_win_get_cursor(0)
  local cursor_line = cursor[1]
  local tag = M.insert_fresh_tag("TIMER", name, nil, initial_value)
  vim.api.nvim_buf_set_lines(bufnr, cursor_line, cursor_line, false, { tag, "" })
  vim.api.nvim_win_set_cursor(0, { cursor_line + 1, #tag - 2 })
  vim.notify("lonelog: Inserted fresh TIMER", vim.log.levels.INFO)
  return {
    action = "insert_fresh",
    type_key = "TIMER",
    name = name,
    initial = initial_value,
    line = tag,
  }
end

function M.increment_progress(type_key, name, max_default)
  local bufnr = vim.api.nvim_get_current_buf()
  local lines = vim.api.nvim_buf_get_lines(bufnr, 0, -1, false)
  local cursor = vim.api.nvim_win_get_cursor(0)
  local cursor_line = cursor[1]

  -- The current value comes from the resolved state, not from a match over
  -- the lines.
  local data = require("lonelog.cache").get(bufnr)
  local result = increment_element(data.states, data.tags, type_key, name, max_default, lines)

  if result.action == "incremented" or result.action == "appended" then
    vim.api.nvim_buf_set_lines(
      bufnr,
      result.line_num - 1,
      result.line_num,
      false,
      { result.line }
    )
    vim.notify(
      "lonelog: " .. name .. " " .. (type_key:upper() == "TIMER" and "decremented" or "incremented")
        .. " to " .. result.new_value,
      vim.log.levels.INFO
    )
  elseif result.action == "insert_fresh" then
    local tag = M.insert_fresh_tag(result.type_key, result.name, result.max_default)
    vim.api.nvim_buf_set_lines(bufnr, cursor_line, cursor_line, false, { tag, "" })
    vim.api.nvim_win_set_cursor(0, { cursor_line + 1, #tag - 2 })
    vim.notify(
      "lonelog: Inserted fresh " .. type_key,
      vim.log.levels.INFO
    )
  end

  return result
end

return M

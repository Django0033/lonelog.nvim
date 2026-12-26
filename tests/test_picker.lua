#!/usr/bin/env lua
-- Test script for picker backend selection (lua/lonelog/config.lua,
-- lua/lonelog/ui/picker.lua and lua/lonelog/ui/snacks.lua).

package.path = package.path .. ";./lua/?.lua"

local passed, failed = 0, 0

local function check(name, fn)
	local ok, err = pcall(fn)
	if ok then
		print("  PASS " .. name)
		passed = passed + 1
	else
		print("  FAIL " .. name)
		print("    " .. tostring(err))
		failed = failed + 1
	end
end

local function assert_eq(actual, expected, message)
	if actual ~= expected then
		error((message or "values differ") .. ": expected " .. tostring(expected)
			.. ", got " .. tostring(actual), 2)
	end
end

local function assert_true(value, message)
	if not value then
		error(message or "expected a truthy value", 2)
	end
end

local function deepcopy(value)
	if type(value) ~= "table" then
		return value
	end
	local copy = {}
	for k, v in pairs(value) do
		copy[k] = deepcopy(v)
	end
	return copy
end

local function deep_extend(base, extra)
	local out = deepcopy(base)
	local function merge(a, b)
		for k, v in pairs(b) do
			if type(v) == "table" and type(a[k]) == "table" then
				merge(a[k], v)
			else
				a[k] = deepcopy(v)
			end
		end
	end
	merge(out, extra)
	return out
end

local function setup_vim()
	_G.vim = {
		deepcopy = deepcopy,
		tbl_deep_extend = function(_, base, extra)
			return deep_extend(base, extra)
		end,
		schedule = function(fn) fn() end,
		log = { levels = { INFO = 3, WARN = 2, ERROR = 1 } },
		notify = function() end,
	}
end

local function clear_modules()
	for _, name in ipairs({
		"lonelog.config",
		"lonelog.ui.picker",
		"lonelog.ui.snacks",
		"lonelog.ui.sidebar",
		"telescope",
		"snacks",
	}) do
		package.loaded[name] = nil
		package.preload[name] = nil
	end
end

local function set_telescope_available(available)
	if available then
		package.preload["telescope"] = function() return {} end
	else
		package.preload["telescope"] = function() error("no telescope") end
	end
end

local function set_snacks_available(available)
	if available then
		package.preload["snacks"] = function()
			return { picker = { pick = function() end } }
		end
	else
		package.preload["snacks"] = function() error("no snacks") end
	end
end

local function load_config()
	package.loaded["lonelog.config"] = nil
	return require("lonelog.config")
end

print("================================================================================")
print("PICKER — BACKEND SELECTION")
print("================================================================================")

check("picker defaults to auto", function()
	setup_vim()
	clear_modules()
	local cfg = load_config()
	assert_eq(cfg.get().picker, "auto", "default picker")
end)

check("auto chooses telescope, then snacks, then native", function()
	setup_vim()
	clear_modules()
	set_telescope_available(true)
	set_snacks_available(true)
	local cfg = load_config()
	assert_eq(cfg.resolve_picker(), "telescope", "telescope first")

	setup_vim()
	clear_modules()
	set_telescope_available(false)
	set_snacks_available(true)
	cfg = load_config()
	assert_eq(cfg.resolve_picker(), "snacks", "snacks second")

	setup_vim()
	clear_modules()
	set_telescope_available(false)
	set_snacks_available(false)
	cfg = load_config()
	assert_eq(cfg.resolve_picker(), "native", "native last")
end)

check("explicit picker wins over availability", function()
	setup_vim()
	clear_modules()
	set_telescope_available(true)
	set_snacks_available(true)
	local cfg = load_config()
	cfg.setup({ picker = "native" })
	assert_eq(cfg.resolve_picker(), "native", "native explicit")
	assert_eq(cfg.should_use_telescope(), false, "should_use_telescope false")

	setup_vim()
	clear_modules()
	set_telescope_available(false)
	set_snacks_available(false)
	cfg = load_config()
	cfg.setup({ picker = "telescope" })
	assert_eq(cfg.resolve_picker(), "telescope", "telescope explicit")
	assert_eq(cfg.should_use_telescope(), true, "should_use_telescope true")

	setup_vim()
	clear_modules()
	set_telescope_available(false)
	set_snacks_available(false)
	cfg = load_config()
	cfg.setup({ picker = "snacks" })
	assert_eq(cfg.resolve_picker(), "snacks", "snacks explicit")
end)

check("use_telescope remains a backwards-compatible alias", function()
	setup_vim()
	clear_modules()
	set_telescope_available(true)
	set_snacks_available(true)
	local cfg = load_config()
	cfg.setup({ use_telescope = false })
	assert_eq(cfg.resolve_picker(), "native", "false maps to native")
	assert_eq(cfg.should_use_telescope(), false, "should_use_telescope false")

	setup_vim()
	clear_modules()
	set_telescope_available(true)
	set_snacks_available(true)
	cfg = load_config()
	cfg.setup({ use_telescope = true })
	assert_eq(cfg.resolve_picker(), "telescope", "true maps to telescope")

	setup_vim()
	clear_modules()
	set_telescope_available(false)
	set_snacks_available(true)
	cfg = load_config()
	cfg.setup({ use_telescope = "auto" })
	assert_eq(cfg.resolve_picker(), "snacks", "auto uses availability order")
end)

check("an explicit picker wins over the legacy alias", function()
	setup_vim()
	clear_modules()
	set_telescope_available(true)
	set_snacks_available(true)
	local cfg = load_config()
	cfg.setup({ use_telescope = false, picker = "snacks" })
	assert_eq(cfg.resolve_picker(), "snacks", "picker wins")
end)

local function load_picker(backend)
	local calls = {
		sidebar = 0,
		telescope = 0,
		snacks = 0,
		last_opts = nil,
	}
	package.loaded["lonelog.ui.picker"] = nil
	package.loaded["lonelog.ui.snacks"] = nil
	package.preload["lonelog.config"] = function()
		return {
			resolve_picker = function() return backend end,
		}
	end
	package.preload["lonelog.ui.sidebar"] = function()
		return {
			open = function(title, items, opts)
				calls.sidebar = calls.sidebar + 1
				calls.last_opts = { title = title, items = items, opts = opts }
			end,
		}
	end
	return require("lonelog.ui.picker"), calls
end

check("ui.pick dispatches to the resolved backend", function()
	setup_vim()
	clear_modules()
	local picker, calls = load_picker("native")
	picker.telescope_pick = function()
		calls.telescope = calls.telescope + 1
	end
	picker.pick({
		title = "Test",
		items = { "a" },
		format_item = tostring,
		on_select = function() end,
	})
	assert_eq(calls.sidebar, 1, "native uses sidebar")
	assert_eq(calls.telescope, 0, "native does not use telescope")
	assert_eq(calls.snacks, 0, "native does not use snacks")

	setup_vim()
	clear_modules()
	picker, calls = load_picker("telescope")
	picker.telescope_pick = function(items, opts)
		calls.telescope = calls.telescope + 1
		calls.last_opts = opts
	end
	picker.pick({
		title = "Test",
		items = { "a" },
		format_item = tostring,
		on_select = function() end,
	})
	assert_eq(calls.telescope, 1, "telescope uses telescope")
	assert_eq(calls.sidebar, 0, "telescope does not use sidebar")

	setup_vim()
	clear_modules()
	picker, calls = load_picker("snacks")
	package.preload["snacks"] = function()
		return {
			picker = {
				pick = function(opts)
					calls.snacks = calls.snacks + 1
					calls.last_opts = opts
				end,
			},
		}
	end
	package.loaded["lonelog.ui.snacks"] = nil
	picker.pick({
		title = "Test",
		items = { "a" },
		format_item = tostring,
		on_select = function() end,
	})
	assert_eq(calls.snacks, 1, "snacks uses snacks")
	assert_eq(calls.sidebar, 0, "snacks does not use sidebar")
end)

check("telescope and snacks failures fall back to the native sidebar", function()
	setup_vim()
	clear_modules()
	local picker, calls = load_picker("telescope")
	picker.telescope_pick = function() error("boom") end
	picker.pick({
		title = "Test",
		items = { "a" },
		format_item = tostring,
		on_select = function() end,
	})
	assert_eq(calls.sidebar, 1, "telescope failure falls back")

	setup_vim()
	clear_modules()
	picker, calls = load_picker("snacks")
	package.preload["snacks"] = function()
		return {
			picker = {
				pick = function()
					calls.snacks = calls.snacks + 1
					error("snacks boom")
				end,
			},
		}
	end
	package.loaded["lonelog.ui.snacks"] = nil
	picker.pick({
		title = "Test",
		items = { "a" },
		format_item = tostring,
		on_select = function() end,
	})
	assert_eq(calls.snacks, 1, "snacks attempted")
	assert_eq(calls.sidebar, 1, "snacks failure falls back")
end)

check("the snacks adapter passes text/data items and confirms the data", function()
	setup_vim()
	clear_modules()
	local observed = { closed = false, selected = nil }
	package.preload["snacks"] = function()
		return {
			picker = {
				pick = function(opts) observed.opts = opts end,
			},
		}
	end
	local adapter = require("lonelog.ui.snacks")
	local ok = adapter.open({
		title = "Lonelog Tags",
		items = { { name = "Jonah" }, { name = "Alice" } },
		format_item = function(item) return "tag:" .. item.name end,
		on_select = function(item) observed.selected = item end,
	})
	assert_eq(ok, true, "open succeeded")
	assert_eq(observed.opts.title, "Lonelog Tags", "title")
	assert_eq(observed.opts.format, "text", "format")
	assert_eq(observed.opts.items[1].text, "tag:Jonah", "item text")
	assert_eq(observed.opts.items[1].data.name, "Jonah", "item data")
	local picker = { close = function() observed.closed = true end }
	observed.opts.confirm(picker, observed.opts.items[2])
	assert_eq(observed.closed, true, "picker closed")
	assert_eq(observed.selected, observed.opts.items[2].data, "selected data")
end)

print()
print(string.format("RESULTS: %d passed, %d failed", passed, failed))
if failed > 0 then
	os.exit(1)
end

#!/usr/bin/env lua
-- Test script for the Resource Tracking add-on v1.2 behavior.

package.path = package.path .. ";./lua/?.lua;./lua/?/init.lua"

local state = {
	lines = {},
	cursor = { 1, 0 },
	written = nil,
	inputs = {},
	input_prompts = {},
	notified = {},
	dice_total = 5,
	put = nil,
}

local function reset(lines, cursor)
	state.lines = lines or {}
	state.cursor = cursor or { 1, 0 }
	state.written = nil
	state.inputs = {}
	state.input_prompts = {}
	state.notified = {}
	state.dice_total = 5
	state.put = nil
end

_G.vim = {
	api = {
		nvim_get_current_buf = function() return 1 end,
		nvim_win_get_cursor = function() return state.cursor end,
		nvim_win_set_cursor = function(_, pos) state.cursor = pos end,
		nvim_buf_get_lines = function(_, first, last)
			if last == -1 then
				return state.lines
			end
			local out = {}
			for i = first + 1, last do
				table.insert(out, state.lines[i] or "")
			end
			return out
		end,
		nvim_buf_set_lines = function(_, first, last, _, replacement)
			local out = {}
			for i = 1, first do
				table.insert(out, state.lines[i] or "")
			end
			for _, line in ipairs(replacement or {}) do
				table.insert(out, line)
			end
			for i = last + 1, #state.lines do
				table.insert(out, state.lines[i])
			end
			state.lines = out
			state.written = replacement and replacement[1] or nil
		end,
		nvim_put = function(lines, _, _, _)
			state.put = lines[1]
		end,
	},
	fn = {
		line = function() return state.cursor[1] end,
		col = function() return state.cursor[2] + 1 end,
	},
	ui = {
		input = function(opts, cb)
			table.insert(state.input_prompts, opts.prompt)
			local value = table.remove(state.inputs, 1)
			if value ~= nil then
				cb(value)
			end
		end,
	},
	notify = function(msg, level)
		table.insert(state.notified, { msg = msg, level = level })
	end,
	log = { levels = { INFO = 1, WARN = 2, ERROR = 3 } },
}

package.loaded["lonelog.dice"] = {
	roll = function()
		return { total = state.dice_total, rolls = { state.dice_total } }
	end,
}

local inventory = require("lonelog.addons.resources.inventory")
local resources = require("lonelog.addons.resources.resources")
local supply = require("lonelog.addons.resources.supply")
local wealth = require("lonelog.addons.resources.wealth")
local slots = require("lonelog.addons.resources.slots")

local passed, failed = 0, 0

local function check(name, fn)
	local ok, err = pcall(fn)
	if ok then
		print("PASS [" .. name .. "]")
		passed = passed + 1
	else
		print("FAIL [" .. name .. "] " .. tostring(err))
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

check("an inventory count decrements with ×N", function()
	reset({ "[Inv:Antorcha|×3]" })
	state.inputs = { "-1" }
	inventory.inv_delta()
	assert_eq(state.written, "[Inv:Antorcha|×2]", "updated count")
end)

check("an inventory count increments with ×+N", function()
	reset({ "[Inv:Antorcha|×2]" })
	state.inputs = { "+2" }
	inventory.inv_delta()
	assert_eq(state.written, "[Inv:Antorcha|×4]", "updated count")
end)

check("inventory delta preserves properties", function()
	reset({ "[Inv:Espada|×1|oxidada]" })
	state.inputs = { "-1" }
	inventory.inv_delta()
	assert_eq(state.written, "[Inv:Espada|×0|oxidada]", "property kept")
end)

check("inventory delta targets the tag at cursor on a multi-tag line", function()
	local line = "[Inv:Antorcha|×3] [Inv:Flecha|×9]"
	reset({ line }, { 1, line:find("Flecha") - 1 })
	state.inputs = { "-1" }
	inventory.inv_delta()
	assert_eq(state.written, "[Inv:Antorcha|×3] [Inv:Flecha|×8]", "second tag updated")
end)

check("item state changes properties without touching the count", function()
	reset({ "[Inv:Espada|×1|oxidada]" })
	state.inputs = { "+encantada -oxidada" }
	inventory.item_state()
	assert_eq(state.written, "[Inv:Espada|×1|encantada]", "property updated")
end)

check("resources collect every tag on a line and include PC", function()
	reset({
		"[PC:Kael|HP 12/15|Supply d6] [Wealth:Kael|Gold 45|Silver 12] [Inv:Antorcha|×3] [Inv:Flecha|×9]",
		"[Inv:Cuerda|×1|50ft]",
	})
	local inv, wealth_items, pc = resources.collect_items(1)
	assert_eq(#inv, 3, "inventory tags")
	assert_eq(#wealth_items, 1, "wealth tags")
	assert_eq(#pc, 1, "pc tags")
end)

check("the resources block uses the v1.2 bracket format", function()
	local inv = { "[Inv:Antorcha|×3]", "[Inv:Flecha|×9]" }
	local wealth_items = { "[Wealth:Kael|Gold 45]" }
	local pc = { "[PC:Kael|HP 12/15|Supply d6]" }
	local lines = resources.build_block(inv, wealth_items, pc)
	assert_eq(#lines, 1, "one inline block line")
	assert_eq(lines[1],
		"[RESOURCES] [PC:Kael|HP 12/15|Supply d6] [Wealth:Kael|Gold 45] [Inv:Antorcha|×3] [Inv:Flecha|×9] [/RESOURCES]",
		"block content")
end)

check("empty resources produce no block", function()
	local lines = resources.build_block({}, {}, {})
	assert_eq(#lines, 0, "no lines")
end)

local function supply_chain_case(from, to)
	reset({ "[PC:Kael|HP 10|Supply " .. from .. "]" })
	state.dice_total = 1
	supply.roll_supply()
	assert_eq(state.written, "[PC:Kael|HP 10|Supply " .. to .. "]", from .. " -> " .. to)
end

check("supply chain degrades d12 to d10", function() supply_chain_case("d12", "d10") end)
check("supply chain degrades d10 to d8", function() supply_chain_case("d10", "d8") end)
check("supply chain degrades d8 to d6", function() supply_chain_case("d8", "d6") end)
check("supply chain degrades d6 to d4", function() supply_chain_case("d6", "d4") end)
check("supply chain degrades d4 to depleted", function() supply_chain_case("d4", "depleted") end)

check("a supply roll above 2 leaves the tag unchanged", function()
	reset({ "[PC:Kael|HP 10|Supply d8]" })
	state.dice_total = 5
	supply.roll_supply()
	assert_eq(state.lines[1], "[PC:Kael|HP 10|Supply d8]", "unchanged")
end)

check("wealth delta preserves owner and other currencies", function()
	reset({ "[Wealth:Kael|Gold 45|Silver 12]" })
	state.inputs = { "+15" }
	local old_ui = package.loaded["lonelog.ui"]
	package.loaded["lonelog.ui"] = {
		pick = function(args)
			for _, item in ipairs(args.items) do
				if item == "Gold 45" then
					args.on_select(item)
				end
			end
		end,
	}
	wealth.wealth_delta()
	package.loaded["lonelog.ui"] = old_ui
	assert_eq(state.written, "[Wealth:Kael|Gold 60|Silver 12]", "owner kept")
end)

check("wealth keymap inserts an owner slot", function()
	reset({ "" }, { 1, 0 })
	local addon = require("lonelog.addons.resources")
	local rhs
	for _, km in ipairs(addon.keymaps) do
		if km.key == "tag_wealth" then
			rhs = km.rhs
		end
	end
	assert_true(type(rhs) == "function", "wealth keymap exists")
	rhs()
	assert_eq(state.put, "[Wealth:|Gold 0]", "owner slot inserted")
end)

check("slot summary sees multiple tags and empty ranges per line", function()
	reset({ "[Inv:Slot 1|Espada] [Inv:Slot 2|Escudo] [Inv:Slot 3-5|vacío]" })
	slots.slot_summary()
	local found = false
	for _, note in ipairs(state.notified) do
		if note.msg:find("2/5 used, 3 free", 1, true) then
			found = true
		end
	end
	assert_true(found, "summary message")
end)

print()
print(string.format("RESULTS: %d passed, %d failed", passed, failed))

if failed > 0 then
	os.exit(1)
end

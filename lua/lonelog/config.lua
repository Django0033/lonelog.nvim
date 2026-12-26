local M = {}

-- Default configuration values
local defaults = {
	keymaps = {
		-- Core actions (uppercase)
		oracle = "<leader>lO",
		dice = "<leader>lD",
		tags = "<leader>lT",
		scenes = "<leader>lS",
		chaos = "<leader>lC",
		insert_result = "<leader>lI",
		roll_line = "<leader>lR",
		roll_history = "<leader>lH",

		-- Session structure (ls-)
		session_header = "<leader>lsh",
		campaign_header = "<leader>lsc",
		scene_marker = "<leader>lsm",
		narrative_block = "<leader>lsn",
		session_summary = "<leader>lss",
		scene_prev = "<leader>l[",
		scene_next = "<leader>l]",

		-- Addons (lx-)
	combat_block = "<leader>lxc",
	combat_status = "<leader>lxv",
	dungeon_status = "<leader>lxd",
		room_go = "<leader>lxg",
		room_state = "<leader>lxs",
		insert_round = "<leader>lxr",
		resources_block = "<leader>lrr",
		wealth_delta = "<leader>lwd",
		inv_delta = "<leader>lwi",
		item_state = "<leader>lws",
		slot_insert = "<leader>lts",

		-- Insert notation symbols
		insert_action = "<leader>lia",
		insert_question = "<leader>liq",
		insert_dice = "<leader>lid",
		insert_note = "<leader>lin",
		insert_arrow = "<leader>li-",
		insert_conseq = "<leader>li=",
		actor_action = "<leader>liN",
		action_seq = "<leader>liA",
		oracle_seq = "<leader>liQ",

		-- Entity tags
		tag_npc = "<leader>ltn",
		tag_location = "<leader>ltl",
		tag_pc = "<leader>ltp",
		tag_thread = "<leader>ltt",
		tag_ref = "<leader>ltr",
		tag_foe = "<leader>ltf",
		tag_room = "<leader>ltm",
		tag_inv = "<leader>lti",
		tag_wealth = "<leader>ltw",
		pc_update = "<leader>ltx",
		npc_update = "<leader>ltz",

		-- Multi-line tags
		mltag_npc = "<leader>lmn",
		mltag_location = "<leader>lml",
		mltag_pc = "<leader>lmp",
		mltag_thread = "<leader>lmt",
		mltag_ref = "<leader>lmr",
		mltag_foe = "<leader>lmf",

		-- Progress elements
		progress_clock = "<leader>lpc",
		progress_track = "<leader>lpt",
		progress_timer = "<leader>lpi",

		-- Quick dice
		d4 = "<leader>ld4",
		d6 = "<leader>ld6",
		d8 = "<leader>ld8",
		d10 = "<leader>ldx",
		d12 = "<leader>ldz",
		d20 = "<leader>ldt",
		d100 = "<leader>ldc",

		-- Tag completion (insert mode)
		complete_tag = "<C-l>c",
	},
	picker = "auto",
	sidebar = { width = 50 },
	float = { border = "rounded", height = 0.4, width = 0.6 },
	oracle = {
		default_table = "fate",
		persist_chaos = true,
		chaos_file = "chaos_factor.json",
		custom_tables = {},
	},
	dice = { max_dice = 100, max_sides = 1000 },
	prompt_for_scene_context = true,
	campaign = {
		default_ruleset = "",
		default_genre = "",
		default_player = "",
	},
	addons = {
		combat = false,
		dungeon = false,
		resources = false,
	},
	highlight = {},
}

M.options = vim.deepcopy(defaults)

-- Merge user options with defaults
function M.setup(opts)
	opts = opts or {}
	local normalized = vim.deepcopy(opts)
	-- Backwards compatibility: use_telescope was the old switch. An explicit
	-- picker key wins over it.
	if normalized.picker == nil and normalized.use_telescope ~= nil then
		local legacy = normalized.use_telescope
		if legacy == true then
			normalized.picker = "telescope"
		elseif legacy == false then
			normalized.picker = "native"
		elseif legacy == "auto" then
			normalized.picker = "auto"
		end
	end
	M.options = vim.tbl_deep_extend("force", M.options, normalized)
end

-- Get current configuration
function M.get()
	return M.options
end

local function module_available(name)
	local ok = pcall(require, name)
	return ok
end

local function snacks_available()
	local ok, snacks = pcall(require, "snacks")
	if not ok or type(snacks) ~= "table" then
		return false
	end
	local ok_picker, picker = pcall(function() return snacks.picker end)
	return ok_picker and picker ~= nil
end

-- Resolve the picker backend: "telescope", "snacks" or "native".
-- "auto" checks Telescope first, then Snacks, then the native picker.
function M.resolve_picker()
	local picker = M.options.picker or "auto"
	if picker == "telescope" or picker == "snacks" or picker == "native" then
		return picker
	end
	if module_available("telescope") then
		return "telescope"
	end
	if snacks_available() then
		return "snacks"
	end
	return "native"
end

-- Check if we should use Telescope picker
-- Kept for backwards compatibility; prefer resolve_picker().
function M.should_use_telescope()
	return M.resolve_picker() == "telescope"
end

return M

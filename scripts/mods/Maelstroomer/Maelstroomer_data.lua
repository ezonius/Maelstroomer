local mod = get_mod("Maelstroomer")

local COMBOS = {
	{ number = 1, id = "I-II", default_rank = 5 },
	{ number = 2, id = "I-E", default_rank = 17 },
	{ number = 3, id = "I-III", default_rank = 16 },
	{ number = 4, id = "I-E-F", default_rank = 14 },
	{ number = 5, id = "A-I-II", default_rank = 2 },
	{ number = 6, id = "B-I-IV", default_rank = 15 },
	{ number = 7, id = "C-I-VI", default_rank = 6 },
	{ number = 8, id = "I-III-VII-F", default_rank = 11 },
	{ number = 9, id = "B-VIII-V-F", default_rank = 7 },
	{ number = 10, id = "I-II-V-E-G", default_rank = 1 },
	{ number = 11, id = "D-I-IV-IX-G", default_rank = 13 },
	{ number = 12, id = "D-III-VII-IX-G", default_rank = 12 },
	{ number = 13, id = "I-IX-E-F", default_rank = 10 },
	{ number = 14, id = "X-XI-XII-G-H", default_rank = 19 },
	{ number = 15, id = "E-I", default_rank = 18 },
	{ number = 16, id = "E-I-III-VII", default_rank = 8 },
	{ number = 17, id = "E-H-I-XIV-XV", default_rank = 9 },
	{ number = 18, id = "J-I-II-IV", default_rank = 3 },
	{ number = 19, id = "J-I-II-VI", default_rank = 4 },
}

local PROBE_REGIONS = {
	{ id = "afr-south", setting_id = "probe_region_afr_south", loc_key = "region_afr_south" },
	{ id = "ap-central", setting_id = "probe_region_ap_central", loc_key = "region_ap_central" },
	{ id = "ap-north", setting_id = "probe_region_ap_north", loc_key = "region_ap_north" },
	{ id = "ap-south", setting_id = "probe_region_ap_south", loc_key = "region_ap_south" },
	{ id = "eu", setting_id = "probe_region_eu", loc_key = "region_eu" },
	{ id = "hk", setting_id = "probe_region_hk", loc_key = "region_hk" },
	{ id = "mei", setting_id = "probe_region_mei", loc_key = "region_mei" },
	{ id = "sa", setting_id = "probe_region_sa", loc_key = "region_sa" },
	{ id = "us-east", setting_id = "probe_region_us_east", loc_key = "region_us_east" },
	{ id = "us-west", setting_id = "probe_region_us_west", loc_key = "region_us_west" },
}

local DEFAULT_PROBE_ENABLED = {
	[1] = true,
	[5] = true,
	[7] = true,
	[10] = true,
	[18] = true,
	[19] = true,
}

local function setting_id(prefix, number)
	return string.format("%s_%02d", prefix, number)
end

local function combo_title_key(combo)
	return string.format("combo_%02d", combo.number)
end

local function combo_tooltip_key(combo)
	return string.format("combo_%02d_desc", combo.number)
end

local function combo_rank(combo)
	local stored = mod:get(setting_id("difficulty_combo", combo.number))
	stored = tonumber(stored)

	if stored == nil then
		return combo.default_rank
	end

	return stored + 1
end

local function sorted_combos()
	local ordered = {}

	for i, combo in ipairs(COMBOS) do
		ordered[i] = combo
	end

	table.sort(ordered, function (a, b)
		local rank_a = combo_rank(a)
		local rank_b = combo_rank(b)

		if rank_a ~= rank_b then
			return rank_a < rank_b
		end

		return a.number < b.number
	end)

	return ordered
end

local function rank_options()
	local options = {}

	for rank = 1, #COMBOS do
		options[rank] = {
			text = "rank_" .. tostring(rank),
			value = rank - 1,
		}
	end

	return options
end

local function layout_group()
	return {
		setting_id = "maelstrom_group",
		type = "group",
		title = "tab_maelstrom",
		tab = mod:localize("tab_maelstrom"),
		tooltip = "tab_maelstrom_desc",
		sub_widgets = {
			{
				setting_id = "sort_direction",
				type = "dropdown",
				default_value = "asc",
				options = {
					{ text = "sort_ascending", value = "asc" },
					{ text = "sort_descending", value = "desc" },
				},
				title = "sort_direction",
				tooltip = "sort_direction_desc",
			},
			{
				setting_id = "mission_spacing",
				type = "numeric",
				default_value = 115,
				range = { 0, 300 },
				decimals_number = 0,
				title = "mission_spacing",
				tooltip = "mission_spacing_desc",
			},
			{
				setting_id = "mission_scale",
				type = "numeric",
				default_value = 1,
				range = { 0.5, 2 },
				decimals_number = 2,
				title = "mission_scale",
				tooltip = "mission_scale_desc",
			},
			{
				setting_id = "mission_grow_left",
				type = "checkbox",
				default_value = true,
				title = "mission_grow_left",
				tooltip = "mission_grow_left_desc",
			},
			{
				setting_id = "mission_x",
				type = "numeric",
				default_value = 1000,
				range = { -200, 1500 },
				title = "mission_x",
				tooltip = "mission_x_desc",
			},
			{
				setting_id = "mission_y",
				type = "numeric",
				default_value = 350,
				range = { -200, 1200 },
				title = "mission_y",
				tooltip = "mission_y_desc",
			},
			{
				setting_id = "label_offset_x",
				type = "numeric",
				default_value = 15,
				range = { -500, 500 },
				decimals_number = 0,
				title = "label_offset_x",
				tooltip = "label_offset_x_desc",
			},
			{
				setting_id = "label_offset_y",
				type = "numeric",
				default_value = -80,
				range = { -500, 500 },
				decimals_number = 0,
				title = "label_offset_y",
				tooltip = "label_offset_y_desc",
			},
			{
				setting_id = "label_scale",
				type = "numeric",
				default_value = 2,
				range = { 0.25, 4 },
				decimals_number = 2,
				title = "label_scale",
				tooltip = "label_scale_desc",
			},
		},
	}
end

local FALLBACK_STAGE_COUNT = 5
local FALLBACK_MAX_RETRIES = 20

local function fallback_mode_options()
	return {
		{ text = "fallback_none", value = "none" },
		{ text = "fallback_probe_best_match", value = "probe_best_match" },
		{ text = "fallback_solo_hardest", value = "solo_hardest" },
		{ text = "fallback_vanilla_maelstrom", value = "vanilla_maelstrom" },
		{ text = "fallback_restart_probe", value = "restart_probe" },
	}
end

local function quickplay_group()
	local sub_widgets = {
		{
			setting_id = "probe_timeout",
			type = "numeric",
			default_value = 5,
			range = { 1, 15 },
			decimals_number = 1,
			title = "probe_timeout",
			tooltip = "probe_timeout_desc",
		},
		{
			setting_id = "fallback_notifications",
			type = "checkbox",
			default_value = true,
			title = "fallback_notifications",
			tooltip = "fallback_notifications_desc",
		},
	}

	for stage = 1, FALLBACK_STAGE_COUNT do
		sub_widgets[#sub_widgets + 1] = {
			setting_id = string.format("fallback_%d_mode", stage),
			type = "dropdown",
			default_value = stage == 1 and "probe_best_match" or "none",
			options = fallback_mode_options(),
			title = string.format("fallback_%d_mode", stage),
			tooltip = "fallback_stage_mode_desc",
		}
		sub_widgets[#sub_widgets + 1] = {
			setting_id = string.format("fallback_%d_retries", stage),
			type = "numeric",
			default_value = stage == 1 and -1 or 0,
			range = { -1, FALLBACK_MAX_RETRIES },
			decimals_number = 0,
			title = string.format("fallback_%d_retries", stage),
			tooltip = "fallback_stage_retries_desc",
		}
	end

	return {
		setting_id = "maelstrom_quickplay_group",
		type = "group",
		title = "tab_quickplay",
		tab = mod:localize("tab_quickplay"),
		tooltip = "tab_quickplay_desc",
		sub_widgets = sub_widgets,
	}
end

local function difficulty_group()
	local sub_widgets = {}

	for _, combo in ipairs(sorted_combos()) do
		sub_widgets[#sub_widgets + 1] = {
			setting_id = setting_id("difficulty_combo", combo.number),
			type = "dropdown",
			default_value = combo.default_rank - 1,
			options = rank_options(),
			title = combo_title_key(combo),
			tooltip = combo_tooltip_key(combo),
		}
	end

	return {
		setting_id = "maelstrom_difficulty_group",
		type = "group",
		title = "tab_difficulty",
		tab = mod:localize("tab_difficulty"),
		tooltip = "tab_difficulty_desc",
		sub_widgets = sub_widgets,
	}
end

local function probe_group()
	local sub_widgets = {}

	for _, combo in ipairs(sorted_combos()) do
		sub_widgets[#sub_widgets + 1] = {
			setting_id = setting_id("probe_combo", combo.number),
			type = "checkbox",
			default_value = DEFAULT_PROBE_ENABLED[combo.number] == true,
			title = combo_title_key(combo),
			tooltip = combo_tooltip_key(combo),
		}
	end

	return {
		setting_id = "maelstrom_probe_group",
		type = "group",
		title = "tab_probe",
		tab = mod:localize("tab_probe"),
		tooltip = "tab_probe_desc",
		sub_widgets = sub_widgets,
	}
end

local function regions_group()
	local sub_widgets = {}

	for _, region in ipairs(PROBE_REGIONS) do
		sub_widgets[#sub_widgets + 1] = {
			setting_id = region.setting_id,
			type = "checkbox",
			default_value = false,
			title = region.loc_key,
			tooltip = "probe_region_desc",
		}
	end

	return {
		setting_id = "maelstrom_regions_group",
		type = "group",
		title = "tab_regions",
		tab = mod:localize("tab_regions"),
		tooltip = "tab_regions_desc",
		sub_widgets = sub_widgets,
	}
end

local function visibility_group()
	local sub_widgets = {}

	for _, combo in ipairs(sorted_combos()) do
		sub_widgets[#sub_widgets + 1] = {
			setting_id = setting_id("show_combo", combo.number),
			type = "checkbox",
			default_value = true,
			title = combo_title_key(combo),
			tooltip = combo_tooltip_key(combo),
		}
	end

	return {
		setting_id = "maelstrom_visibility_group",
		type = "group",
		title = "tab_visibility",
		tab = mod:localize("tab_visibility"),
		tooltip = "tab_visibility_desc",
		sub_widgets = sub_widgets,
	}
end

local function other_group()
	return {
		setting_id = "maelstrom_other_group",
		type = "group",
		title = "tab_other",
		tab = mod:localize("tab_other"),
		tooltip = "tab_other_desc",
		sub_widgets = {
			{
				setting_id = "open_settings_keybind",
				type = "keybind",
				default_value = {},
				keybind_global = true,
				keybind_trigger = "pressed",
				keybind_type = "function_call",
				function_name = "open_settings_from_keybind",
				title = "open_settings_keybind",
				tooltip = "open_settings_keybind_desc",
			},
			{
				setting_id = "hide_settings_button",
				type = "checkbox",
				default_value = false,
				title = "hide_settings_button",
				tooltip = "hide_settings_button_desc",
			},
			{
				setting_id = "debug_mode",
				type = "checkbox",
				default_value = false,
				title = "debug_mode",
				tooltip = "debug_mode_desc",
			},
			{
				setting_id = "background_board_polling",
				type = "checkbox",
				default_value = true,
				title = "background_board_polling",
				tooltip = "background_board_polling_desc",
			},
		},
	}
end

return {
	name = "Maelstroomer",
	description = mod:localize("mod_description"),
	is_togglable = true,
	options = {
		widgets = {
			quickplay_group(),
			layout_group(),
			difficulty_group(),
			probe_group(),
			regions_group(),
			visibility_group(),
			other_group(),
		},
	},
}

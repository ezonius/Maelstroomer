local mod = get_mod("Maelstroomer")

local COMBOS = {
	{ number = 1, id = "I-II" },
	{ number = 2, id = "I-E" },
	{ number = 3, id = "I-III" },
	{ number = 4, id = "I-E-F" },
	{ number = 5, id = "A-I-II" },
	{ number = 6, id = "B-I-IV" },
	{ number = 7, id = "C-I-VI" },
	{ number = 8, id = "I-III-VII-F" },
	{ number = 9, id = "B-VIII-V-F" },
	{ number = 10, id = "I-II-V-E-G" },
	{ number = 11, id = "D-I-IV-IX-G" },
	{ number = 12, id = "D-III-VII-IX-G" },
	{ number = 13, id = "I-IX-E-F" },
	{ number = 14, id = "X-XI-XII-G-H" },
	{ number = 15, id = "E-I" },
	{ number = 16, id = "E-I-III-VII" },
	{ number = 17, id = "E-H-I-XIV-XV" },
	{ number = 18, id = "J-I-II-IV" },
	{ number = 19, id = "J-I-II-VI" },
}

mod:add_global_localize_strings({
	loc_maelstroomer_maelstrom_difficulty = {
		en = "Maelstrom",
	},
	loc_maelstroomer_maelstrom_hardest_label = {
		en = "Best match",
	},
	loc_maelstroomer_maelstrom_quickplay_header = {
		en = "Quickplay",
	},
	loc_maelstroomer_maelstrom_quickplay_subheader = {
		en = "Maelstroomer bespoke",
	},
	loc_maelstroomer_maelstrom_quickplay_zone = {
		en = "Auric Maelstrom",
	},
	loc_maelstroomer_maelstrom_quickplay_panel_title = {
		en = "Mission Matchmaking",
	},
	loc_maelstroomer_maelstrom_quickplay_description = {
		en = "Searches for an active Auric Maelstrom game and joins it. Missions are probed in your configured difficulty order; combinations disabled under Mission Matchmaking are skipped.",
	},
	loc_maelstroomer_open_settings = {
		en = "Maelstroomer Settings",
	},
	loc_maelstroomer_probe_empty = {
		en = "No available Auric Maelstrom missions.",
	},
	loc_maelstroomer_probe_empty_enabled = {
		en = "No enabled Auric Maelstrom combinations to probe.",
	},
	loc_maelstroomer_probe_none_found = {
		en = "No active Auric Maelstrom game found.",
	},
	loc_maelstroomer_debug_fetch = {
		en = "Fetching Maelstrom missions from OtwakO: %s.",
	},
	loc_maelstroomer_debug_fetch_no_cache = {
		en = "no cached missions",
	},
	loc_maelstroomer_debug_fetch_missed_rotation = {
		en = "a Maelstrom rotation was missed since the cache was updated",
	},
	loc_maelstroomer_debug_fetch_rotation_ended = {
		en = "the cached Auric Maelstrom mission has ended",
	},
	loc_maelstroomer_debug_fetch_invalid_time = {
		en = "cached mission board timestamp is invalid",
	},
	loc_maelstroomer_debug_fetch_retry = {
		en = "retrying after a failed fetch",
	},
	loc_maelstroomer_debug_fetch_due = {
		en = "scheduled fetch is due",
	},
})

local localization = {
	mod_description = {
		en = "Adds a Maelstrom mission-board difficulty showing fetched Auric Maelstrom missions and replaces its Quickplay tile with an active-game probe.",
	},
	tab_maelstrom = {
		en = "Mission Board",
	},
	tab_maelstrom_desc = {
		en = "Maelstrom mission board layout settings.",
	},
	tab_quickplay = {
		en = "Quickplay",
	},
	tab_quickplay_desc = {
		en = "Settings for the Maelstrom page's Quickplay button.",
	},
	tab_difficulty = {
		en = "Mission Sorting",
	},
	tab_difficulty_desc = {
		en = "Assign a difficulty rank to each Maelstrom combination. 1 is the highest difficulty and is shown/probed first.",
	},
	tab_probe = {
		en = "Quickplay Toggle",
	},
	tab_probe_desc = {
		en = "Choose which Maelstrom combinations the mission matchmaking probe may try to join. Defaults to the Monstrous and Melee Only combinations.",
	},
	tab_regions = {
		en = "Regions",
	},
	tab_regions_desc = {
		en = "Choose additional matchmaking regions to probe. The currently selected matchmaking region is always probed first regardless of these settings.",
	},
	probe_region_desc = {
		en = "Also probe missions in this region. The currently selected matchmaking region is always probed first.",
	},
	region_afr_south = {
		en = "South Africa",
	},
	region_ap_central = {
		en = "Asia & Pacific Central",
	},
	region_ap_north = {
		en = "Asia & Pacific North",
	},
	region_ap_south = {
		en = "Asia & Pacific South",
	},
	region_eu = {
		en = "Europe",
	},
	region_hk = {
		en = "Hong Kong",
	},
	region_mei = {
		en = "Central & Southern Asia",
	},
	region_sa = {
		en = "South America",
	},
	region_us_east = {
		en = "North America East",
	},
	region_us_west = {
		en = "North America West",
	},
	tab_visibility = {
		en = "Mission Visibility",
	},
	tab_visibility_desc = {
		en = "Choose which Maelstrom combinations are shown on the Maelstrom mission board.",
	},
	tab_other = {
		en = "Other",
	},
	tab_other_desc = {
		en = "Debug and miscellaneous settings.",
	},
	open_settings_keybind = {
		en = "Maelstroomer Settings Keybind",
	},
	open_settings_keybind_desc = {
		en = "Key or button that opens the Maelstroomer settings menu, matching the Mission Board button.",
	},
	hide_settings_button = {
		en = "Hide Mission Board Settings Button",
	},
	hide_settings_button_desc = {
		en = "Hide the Maelstroomer Settings button in the Mission Board input legend. The mod settings keybind and DMF options menu still work.",
	},
	background_board_polling = {
		en = "Background Mission Board Updates",
	},
	background_board_polling_desc = {
		en = "Query the mission board in the background while the game is running, including during missions, so new Maelstrom rotations are detected and fetched without opening the mission board.",
	},
	debug_mode = {
		en = "Debug Mode",
	},
	debug_mode_desc = {
		en = "Show a notification whenever the mod requests the mission list from OtwakO.",
	},
	probe_timeout = {
		en = "Probe Timeout (seconds)",
	},
	probe_timeout_desc = {
		en = "How long to wait for a live match or another player before cancelling and trying the next mission. New solo sessions only start after about 30 seconds.",
	},
	fallback_stage_mode_desc = {
		en = "Fallback run when probing fails on every enabled mission. Stages run top to bottom.",
	},
	fallback_notifications = {
		en = "Fallback Notifications",
	},
	fallback_notifications_desc = {
		en = "Show a notification when a fallback stage is used, including the fallback stage, action, and attempt count.",
	},
	fallback_used = {
		en = "Using fallback %d: %s (attempt %d)",
	},
	fallback_used_limited = {
		en = "Using fallback %d: %s (attempt %d of %d)",
	},
	fallback_stage_retries_desc = {
		en = "How many times to try this fallback before moving to the next stage. 0 skips the stage, -1 retries forever, max 20. Queue actions run once when not skipped.",
	},
	fallback_1_mode = {
		en = "Fallback 1",
	},
	fallback_1_retries = {
		en = "Fallback 1 Retry Count",
	},
	fallback_2_mode = {
		en = "Fallback 2",
	},
	fallback_2_retries = {
		en = "Fallback 2 Retry Count",
	},
	fallback_3_mode = {
		en = "Fallback 3",
	},
	fallback_3_retries = {
		en = "Fallback 3 Retry Count",
	},
	fallback_4_mode = {
		en = "Fallback 4",
	},
	fallback_4_retries = {
		en = "Fallback 4 Retry Count",
	},
	fallback_5_mode = {
		en = "Fallback 5",
	},
	fallback_5_retries = {
		en = "Fallback 5 Retry Count",
	},
	fallback_probe_best_match = {
		en = "Keep Probing Best Match",
	},
	fallback_none = {
		en = "Do Nothing",
	},
	fallback_solo_hardest = {
		en = "Regular Queue Best Match",
	},
	fallback_vanilla_maelstrom = {
		en = "Queue Vanilla Maelstrom",
	},
	fallback_restart_probe = {
		en = "Restart Probing",
	},
	sort_direction = {
		en = "Grid Sort Direction",
	},
	sort_direction_desc = {
		en = "Sorts the Maelstrom mission grid from highest difficulty first to lowest difficulty first.",
	},
	sort_ascending = {
		en = "Ascending (Hardest First)",
	},
	sort_descending = {
		en = "Descending (Easiest First)",
	},
	mission_spacing = {
		en = "Spacing Between Missions",
	},
	mission_spacing_desc = {
		en = "Horizontal gap in pixels between mission tiles when MissionGrid is not used.",
	},
	mission_scale = {
		en = "Mission Tile Scale",
	},
	mission_scale_desc = {
		en = "Scale multiplier for the displayed mission tiles.",
	},
	mission_grow_left = {
		en = "Grow Row Towards Left",
	},
	mission_grow_left_desc = {
		en = "When MissionGrid is not used, the first mission stays at X and additional missions are placed to the left. Disable to grow towards the right.",
	},
	label_offset_x = {
		en = "Label X Offset",
	},
	label_offset_x_desc = {
		en = "Horizontal offset of the Maelstrom label from the hardest mission.",
	},
	label_offset_y = {
		en = "Label Y Offset",
	},
	label_offset_y_desc = {
		en = "Vertical offset of the Maelstrom label from the hardest mission. Negative values place it above.",
	},
	label_scale = {
		en = "Label Scale",
	},
	label_scale_desc = {
		en = "Scale multiplier for the Maelstrom label text.",
	},
	mission_x = {
		en = "Horizontal Position (X)",
	},
	mission_x_desc = {
		en = "Horizontal position of the first mission tile when MissionGrid is not used.",
	},
	mission_y = {
		en = "Vertical Position (Y)",
	},
	mission_y_desc = {
		en = "Vertical position of the mission tiles when MissionGrid is not used.",
	},
}

for rank = 1, #COMBOS do
	localization["rank_" .. tostring(rank)] = {
		en = tostring(rank),
	}
end

local COMBO_MODIFIERS = {
	[1] = "Monstrous, Shock Troop",
	[2] = "Nurgle-Blessed, Shock Troop",
	[3] = "Shock Troop, Hunting Grounds",
	[4] = "Nurgle-Blessed, Hunting Grounds, Reduced Cooldowns",
	[5] = "Monstrous, Shock Troop, Power Supply Interruption",
	[6] = "Shock Troop, Ventilation Purge, Snipers",
	[7] = "Shock Troop, Melee Only, Scab Enemies Only, More Ogryns",
	[8] = "Shock Troop, Hunting Grounds, Mutants, Reduced Cooldowns",
	[9] = "Ventilation Purge, Ranged Only, Scab Enemies Only, Reduced Cooldowns, More Ogryns",
	[10] = "Nurgle-Blessed, Monstrous, Shock Troop, Scab Enemies Only, Extra Grenades",
	[11] = "Shock Troop, Poxbursters, Snipers, Extra Grenades",
	[12] = "Mutants, Poxbursters, Hunting Grounds, Extra Grenades",
	[13] = "Nurgle-Blessed, Shock Troop, Mutants, Reduced Cooldowns",
	[14] = "Shock Troop, More Boss Patrols, More Ogryns",
	[15] = "Shock Troop, Toxic Gas",
	[16] = "Shock Troop, Hunting Grounds, Mutants, Toxic Gas",
	[17] = "Nurgle-Blessed, Shock Troop, Toxic Gas, Cultist Only, More Boss Patrols",
	[18] = "Monstrous, Shock Troop, Snipers, Toxic Gas",
	[19] = "Monstrous, Shock Troop, Toxic Gas, Melee Only, More Ogryns",
}

for _, combo in ipairs(COMBOS) do
	localization[string.format("combo_%02d", combo.number)] = {
		en = combo.id,
	}
	localization[string.format("combo_%02d_desc", combo.number)] = {
		en = COMBO_MODIFIERS[combo.number],
	}
end

return localization

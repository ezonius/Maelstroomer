local mod = get_mod("MonstrousHunt")

mod:add_global_localize_strings({
	loc_monstrous_hunt_maelstrom_difficulty = {
		en = "Maelstrom",
	},
	loc_monstrous_hunt_maelstrom_quickplay_header = {
		en = "Join Any Active Maelstrom",
	},
	loc_monstrous_hunt_maelstrom_quickplay_subheader = {
		en = "Probes active Auric Maelstrom games",
	},
	loc_monstrous_hunt_probe_empty = {
		en = "No available Auric Maelstrom missions.",
	},
	loc_monstrous_hunt_probe_none_found = {
		en = "No active Auric Maelstrom game found.",
	},
})

return {
	mod_description = {
		en = "Adds a Maelstrom mission-board difficulty showing fetched Auric Maelstrom missions and replaces its Quickplay tile with an active-game probe.",
	},
	tab_maelstrom = {
		en = "Maelstrom",
	},
	tab_maelstrom_desc = {
		en = "Maelstrom mission board, modifier priority and active-game probe settings.",
	},
	priority_monstrous = {
		en = "Monstrous Priority",
	},
	priority_monstrous_desc = {
		en = "Priority of missions carrying the Monstrous Specialists modifier. Higher priority missions are shown and probed first.",
	},
	priority_scab_only = {
		en = "Scab Enemies Only Priority",
	},
	priority_scab_only_desc = {
		en = "Priority of missions carrying the Scab Enemies Only modifier.",
	},
	priority_other_modifiers = {
		en = "Other Modifiers Priority",
	},
	priority_other_modifiers_desc = {
		en = "Priority of missions carrying any other modifier. A mission uses its highest matching priority.",
	},
	probe_timeout = {
		en = "Probe Timeout (seconds)",
	},
	probe_timeout_desc = {
		en = "How long to wait for a live match before cancelling and trying the next mission.",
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

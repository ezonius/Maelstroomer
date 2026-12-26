local mod = get_mod("MonstrousHunt")

local function profile_group(setting_prefix, title, tooltip, defaults)
	return {
		setting_id = setting_prefix .. "profile",
		type = "group",
		title = title,
		tab = mod:localize(title),
		tooltip = tooltip,
		sub_widgets = {
			{
				setting_id = setting_prefix .. "mission_count",
				type = "numeric",
				default_value = defaults.mission_count,
				range = { 1, 2 },
				decimals_number = 0,
				title = "mission_count",
				tooltip = "mission_count_desc",
			},
			{
				setting_id = setting_prefix .. "mission_spacing",
				type = "numeric",
				default_value = defaults.mission_spacing,
				range = { 0, 300 },
				decimals_number = 0,
				title = "mission_spacing",
				tooltip = "mission_spacing_desc",
			},
			{
				setting_id = setting_prefix .. "mission_scale",
				type = "numeric",
				default_value = defaults.mission_scale,
				range = { 0.5, 2 },
				decimals_number = 2,
				title = "mission_scale",
				tooltip = "mission_scale_desc",
			},
			{
				setting_id = setting_prefix .. "mission_grow_left",
				type = "checkbox",
				default_value = defaults.mission_grow_left,
				title = "mission_grow_left",
				tooltip = "mission_grow_left_desc",
			},
			{
				setting_id = setting_prefix .. "mission_x",
				type = "numeric",
				default_value = defaults.mission_x,
				range = { -200, 1500 },
				title = "mission_x",
				tooltip = "mission_x_desc",
			},
			{
				setting_id = setting_prefix .. "mission_y",
				type = "numeric",
				default_value = defaults.mission_y,
				range = { -200, 1200 },
				title = "mission_y",
				tooltip = "mission_y_desc",
			},
			{
				setting_id = setting_prefix .. "label_offset_x",
				type = "numeric",
				default_value = defaults.label_offset_x,
				range = { -500, 500 },
				decimals_number = 0,
				title = "label_offset_x",
				tooltip = "label_offset_x_desc",
			},
			{
				setting_id = setting_prefix .. "label_offset_y",
				type = "numeric",
				default_value = defaults.label_offset_y,
				range = { -500, 500 },
				decimals_number = 0,
				title = "label_offset_y",
				tooltip = "label_offset_y_desc",
			},
			{
				setting_id = setting_prefix .. "label_scale",
				type = "numeric",
				default_value = defaults.label_scale,
				range = { 0.25, 4 },
				decimals_number = 2,
				title = "label_scale",
				tooltip = "label_scale_desc",
			},
		},
	}
end

local monstrous_defaults = {
	mission_count = 2,
	mission_spacing = 115,
	mission_scale = 1,
	mission_grow_left = true,
	mission_x = 1000,
	mission_y = 350,
	label_offset_x = 15,
	label_offset_y = -80,
	label_scale = 2,
}

local scab_defaults = {
	mission_count = 2,
	mission_spacing = 115,
	mission_scale = 1,
	mission_grow_left = true,
	mission_x = 1000,
	mission_y = 570,
	label_offset_x = 15,
	label_offset_y = -80,
	label_scale = 2,
}

return {
	name = "Monstrous Hunt",
	description = mod:localize("mod_description"),
	is_togglable = true,
	options = {
		widgets = {
			profile_group("", "tab_monstrous", "tab_monstrous_desc", monstrous_defaults),
			profile_group("scab_", "tab_scab", "tab_scab_desc", scab_defaults),
		},
	},
}

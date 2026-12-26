local mod = get_mod("MonstrousHunt")

return {
	name = "Monstrous Hunt",
	description = mod:localize("mod_description"),
	is_togglable = true,
	options = {
		widgets = {
			{
				setting_id = "mission_position",
				type = "group",
				title = "mission_position",
				tooltip = "mission_position_desc",
				sub_widgets = {
					{
						setting_id = "mission_x",
						type = "numeric",
						default_value = 950,
						range = { -200, 1500 },
						title = "mission_x",
						tooltip = "mission_x_desc",
					},
					{
						setting_id = "mission_y",
						type = "numeric",
						default_value = 450,
						range = { -200, 1200 },
						title = "mission_y",
						tooltip = "mission_y_desc",
					},
				},
			},
		},
	},
}

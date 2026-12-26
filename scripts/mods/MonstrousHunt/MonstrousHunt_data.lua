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
						setting_id = "mission_count",
						type = "numeric",
						default_value = 1,
						range = { 1, 2 },
						decimals_number = 0,
						title = "mission_count",
						tooltip = "mission_count_desc",
					},
					{
						setting_id = "mission_spacing",
						type = "numeric",
						default_value = 40,
						range = { 0, 300 },
						decimals_number = 0,
						title = "mission_spacing",
						tooltip = "mission_spacing_desc",
					},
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
			{
				setting_id = "status_display",
				type = "group",
				title = "status_display",
				tooltip = "status_display_desc",
				sub_widgets = {
					{
						setting_id = "show_status",
						type = "checkbox",
						default_value = true,
						title = "show_status",
						tooltip = "show_status_desc",
					},
					{
						setting_id = "status_x",
						type = "numeric",
						default_value = 0,
						range = { -200, 1500 },
						title = "status_x",
						tooltip = "status_x_desc",
					},
					{
						setting_id = "status_y",
						type = "numeric",
						default_value = 872,
						range = { -200, 1200 },
						title = "status_y",
						tooltip = "status_y_desc",
					},
				},
			},
		},
	},
}

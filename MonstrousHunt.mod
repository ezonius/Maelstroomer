return {
	run = function()
		fassert(rawget(_G, "new_mod"), "`Monstrous Hunt` encountered an error loading the Darktide Mod Framework.")

		new_mod("MonstrousHunt", {
			mod_script       = "MonstrousHunt/scripts/mods/MonstrousHunt/MonstrousHunt",
			mod_data         = "MonstrousHunt/scripts/mods/MonstrousHunt/MonstrousHunt_data",
			mod_localization = "MonstrousHunt/scripts/mods/MonstrousHunt/MonstrousHunt_localization",
		})
	end,
	packages = {},
}

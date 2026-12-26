return {
	run = function()
		fassert(rawget(_G, "new_mod"), "`Maelstroomer` encountered an error loading the Darktide Mod Framework.")

		new_mod("Maelstroomer", {
			mod_script       = "Maelstroomer/scripts/mods/Maelstroomer/Maelstroomer",
			mod_data         = "Maelstroomer/scripts/mods/Maelstroomer/Maelstroomer_data",
			mod_localization = "Maelstroomer/scripts/mods/Maelstroomer/Maelstroomer_localization",
		})
	end,
	packages = {},
}

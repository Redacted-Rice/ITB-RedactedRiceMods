local mod = {
	id = "redactedrice_memhack_weapons",
	name = "Memhack Weapons",
	icon = "mod_icon.png",
	version = "0.1.0",
	modApiVersion = "2.9.7",
	gameVersion = "1.2.93",
	description = "A number of weapons based on memhack added functionality",
	dependencies = {
		modApiExt = "1.25",
		redactedrice_memhack = "2.0.0",
	},
}

function mod:init()
	require(self.scriptPath .. "images")
	require(self.scriptPath .. "weapons/chrono_beacons")

	modApi:addWeaponDrop("MemhackWeapons_ChronoBeacons")
end

function mod:load(options, version)
end

return mod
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
	require(self.scriptPath .. "weapons/deus_ex_machina")
	require(self.scriptPath .. "weapons/energy_harvester")
	require(self.scriptPath .. "weapons/forced_labor")
	require(self.scriptPath .. "weapons/temporal_stabilizers")
	require(self.scriptPath .. "weapons/quantum_tunneler")

	modApi:addWeaponDrop("MemhackWeapons_ChronoBeacons")
	modApi:addWeaponDrop("MemhackWeapons_DeusExMachina")
	modApi:addWeaponDrop("MemhackWeapons_EnergyHarvester")
	modApi:addWeaponDrop("MemhackWeapons_ForcedLabor")
	modApi:addWeaponDrop("MemhackWeapons_TemporalStabilizers")
	modApi:addWeaponDrop("MemhackWeapons_QuantumTunneler")
end

function mod:load(options, version)
	if PassiveEffect and PassiveEffect.reloadWeaponHooks then
		PassiveEffect:reloadWeaponHooks()
	end
end

return mod
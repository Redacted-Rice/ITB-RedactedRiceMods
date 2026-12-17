local logger = memhack.logger

MemhackWeapons_QuantumTunneler = Skill:new{
	Name = "Quantum Tunneler",
	Description = "Free action. Cracks and tile and generates a strange device. Single use - removed after using.",
	Class = "Science",
	PowerCost = 1,
	Limited = 1,
	Icon = "weapons/passives/passive_chrono_homing.png",
	BaseWeaponId = "MemhackWeapons_QuantumTunneler",
	Range = 7,
	PathSize = 7,
	Upgrades = 0,
	TipImage = {
		Unit = Point(2, 3),
		Target = Point(2, 0),
	},
}

-- TODO later: See if we can control this with memhack? If so allow selecting the point
function MemhackWeapons_QuantumTunneler:GetTargetArea(point)
	local ret = PointList()
	ret:push_back(point)
	return ret
end

function MemhackWeapons_QuantumTunneler:GetSkillEffect(p1, p2)
	local ret = SkillEffect()

	local pawn = Board:GetPawn(p1) or Pawn
	if not pawn then
		logger.logError(self.BaseWeaponId, "Failed to find base pawn to remove weapon from")
		return nil
	end

	if not memhack.dll.dynamic.console.isSecretBound() then
		logger.logError(self.BaseWeaponId, "memhack secret console command is not bound")
		memhack.dll.dynamic.console.logBindings()
		return nil
	end

	ret:AddScript(string.format([[
		memhack.dll.dynamic.console.secret()
		BoardUtils.removeWeaponFromPawn(%d, %q)
		BoardUtils.reactivatePawnFreeAction(%d)
	]], pawn:GetId(), self.BaseWeaponId, pawn:GetId()))

	return ret
end

return MemhackWeapons_QuantumTunneler
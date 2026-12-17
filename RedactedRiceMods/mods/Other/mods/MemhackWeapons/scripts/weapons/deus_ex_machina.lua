local logger = memhack.logger

MemhackWeapons_DeusExMachina = Skill:new{
	Name = "Deus Ex Machina",
	Description = "Instantly win the mission. Single use - removed after using.",
	Class = "",
	PowerCost = 1,
	Limited = 1,
	Icon = "weapons/passives/passive_chrono_homing.png",
	BaseWeaponId = "MemhackWeapons_DeusExMachina",
	Upgrades = 0,
	TipImage = {
		Unit = Point(2, 3),
		Target = Point(2, 3),
	},
}

function MemhackWeapons_DeusExMachina:GetTargetArea(point)
	local ret = PointList()
	ret:push_back(point)
	return ret
end

function MemhackWeapons_DeusExMachina:GetSkillEffect(p1, p2)
	local ret = SkillEffect()

	local pawn = Board:GetPawn(p1) or Pawn
	if not pawn then
		logger.logError(self.BaseWeaponId, "Failed to find base pawn to remove weapon from")
		return nil
	end

	if not memhack.dll.dynamic.console.isWinBound() then
		logger.logError(self.BaseWeaponId, "memhack console win command is not bound")
		memhack.dll.dynamic.console.logBindings()
		return nil
	end

	ret:AddScript(string.format([[
		memhack.dll.dynamic.console.win()
		BoardUtils.removeWeaponFromPawn(%d, %q)
	]], pawn:GetId(), self.BaseWeaponId))
	return ret
end

return MemhackWeapons_DeusExMachina
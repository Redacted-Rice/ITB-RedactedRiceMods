local logger = memhack.logger

MemhackWeapons_ForcedLabor = Skill:new{
	Name = "Forced Labor",
	Class = "",
	PowerCost = 0,
	Limited = 1,
	Icon = "weapons/passives/passive_chrono_homing.png",
	Upgrades = 0,
	BaseWeaponId = "MemhackWeapons_ForcedLabor",
	TipImage = {
		Unit = Point(2, 3),
		Building = Point(2, 2),
		Target = Point(2, 2),
	},
	DifficultyBaseScore = {250, 500, 750, 1000},
}

function MemhackWeapons_ForcedLabor:getForceLaborPopulationPenalty()
	-- Default to highest
	local difficulty = (GetDifficulty() or 3) + 1
	return 2 * self.DifficultyBaseScore[difficulty]
end

modApi:setText("MemhackWeapons_ForcedLabor_Description", function()
	local penalty = MemhackWeapons_ForcedLabor:getForceLaborPopulationPenalty()
	return string.format(
		"Free action. Target any building to instantly gain 2 Grid Power but lose %d population. Single use - removed after using.",
		penalty
	)
end)

function MemhackWeapons_ForcedLabor:GetTargetArea(point)
	return BoardUtils.aliveBuildingPointList()
end

function MemhackWeapons_ForcedLabor:GetSkillEffect(p1, p2)
	local ret = SkillEffect()

	local pawn = Board:GetPawn(p1) or Pawn
	if not pawn then
		logger.logError(self.BaseWeaponId, "Failed to find base pawn to remove weapon from")
		return nil
	end
	if not Game:TryGetActiveProfile() then
		logger.logError(self.BaseWeaponId, "Failed to get active profile")
		return nil
	end

	local scorePenalty = self:getForceLaborPopulationPenalty()
	local building = p2:GetString()
	local populationAlert = string.format("-%d POPULATION", scorePenalty)
	local populationPingColor = "GL_Color(255, 50, 50)"

	ret:AddScript(string.format([[
		Board:AddAlert(%s, %q)
		Board:Ping(%s, %s)
	]], building, populationAlert, building, populationPingColor))

	ret:AddBounce(p2, 3)

	ret:AddScript(string.format("Board:SetPopulated(false, %s)", building))

	ret:AddScript(string.format([[
		Game:ModifyPowerGrid(SERIOUSLY_JUST_ONE)
		Game:ModifyPowerGrid(SERIOUSLY_JUST_ONE)
		Game:TryAddScore(%d)
	]], -scorePenalty))

	ret:AddScript(string.format([[
		local pawnId = %d
		BoardUtils.removeWeaponFromPawn(pawnId, %q)
		BoardUtils.reactivatePawnFreeAction(pawnId)
	]], pawn:GetId(), self.BaseWeaponId))
	return ret
end

return MemhackWeapons_ForcedLabor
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
	DifficultyBaseScore = {500, 1000, 1500, 2000},
}

MemhackWeapons_ForcedLabor.WITNESS_CALLOUTS = {
	"SHAME",
	"SO MUCH SHAME",
	"HOW COULD YOU",
	"MONSTERS",
	"HAVE YOU NO SOUL",
	"THE GRID ISN'T WORTH THIS",
}

MemhackWeapons_ForcedLabor.WITNESS_POP_EVENT = "MemhackWeapons_ForcedLabor_Witness"

function MemhackWeapons_ForcedLabor.hookGetPopulationTexts()
	if MemhackWeapons_ForcedLabor_PopulationHookInstalled then
		return
	end

	MemhackWeapons_ForcedLabor_VanillaGetPopulationTexts = GetPopulationTexts
	MemhackWeapons_ForcedLabor_PopulationHookInstalled = true

	local vanilla = MemhackWeapons_ForcedLabor_VanillaGetPopulationTexts
	local witnessEvent = MemhackWeapons_ForcedLabor.WITNESS_POP_EVENT
	local callouts = MemhackWeapons_ForcedLabor.WITNESS_CALLOUTS

	function GetPopulationTexts(event, count)
		if event ~= witnessEvent then
			return vanilla(event, count)
		end

		local options = {}
		for i = 1, #callouts do
			options[i] = i
		end

		local ret = {}
		for _ = 1, math.min(count, 3) do
			ret[#ret + 1] = callouts[random_removal(options)]
		end
		return ret
	end
end

function MemhackWeapons_ForcedLabor:getForceLaborPopulationPenalty()
	-- Default to highest
	local difficulty = (GetDifficulty() or 3) + 1
	return 2 * self.DifficultyBaseScore[difficulty]
end

modApi:setText("MemhackWeapons_ForcedLabor_Description", function()
	local penalty = MemhackWeapons_ForcedLabor:getForceLaborPopulationPenalty()
	return string.format(
		"Free action. Gain two Grid Power but kill all people in the target building, "
		.. "unpower it, and lose an additional %d population . Single use - removed after using.",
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
	local populationPingColor = "GL_Color(255, 50, 50)"

	ret:AddBounce(p2, 3)
	ret:AddScript(string.format([[
		local target = %s
		local buildingPop = Board:GetPeoplePopulated(target)
		local loss = %d
		local curScore = Game:TryGetScore()
		-- prevent going negative
		if score and score >= 0 then
			loss = math.min(score, loss)
		end
		local populationAlert = string.format("-%%d POPULATION", loss + buildingPop)

		Board:AddAlert(target, populationAlert)
		Board:Ping(target, %s)

		Board:SetPeoplePopulated(target, 0)
		Board:SetPopulated(false, target, true)
		Board:StartPopEvent(%q)

		Game:ModifyPowerGrid(SERIOUSLY_JUST_ONE)
		Game:ModifyPowerGrid(SERIOUSLY_JUST_ONE)
		Game:TryAddScore(-loss)

		local pawnId = %d
		BoardUtils.removeWeaponFromPawn(pawnId, %q)
		BoardUtils.reactivatePawnFreeAction(pawnId)
	]], building, scorePenalty, populationPingColor, MemhackWeapons_ForcedLabor.WITNESS_POP_EVENT,
	pawn:GetId(), self.BaseWeaponId))
	return ret
end

MemhackWeapons_ForcedLabor.hookGetPopulationTexts()

return MemhackWeapons_ForcedLabor
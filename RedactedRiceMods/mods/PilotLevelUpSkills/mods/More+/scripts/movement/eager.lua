local customSkill = cplus_plus_ex.baseClasses.SkillActive:new{
	id = "RrEager",
	name = "Eager",
	description = "Increase this Mech's deployment zone by 1 row to the southeast.",
	reusability = cplus_plus_ex.REUSABLILITY.PER_PILOT,
}

customSkill.DEBUG = false
local logger = memhack.logger
local SUBMODULE = logger.register("More+", "Eager", customSkill.DEBUG)

more_plus:addCustomTraitIcon(customSkill)

function customSkill:_addPointIfNew(zone, seen, point)
	local hash = more_plus.libs.boardUtils.getSpaceHash(point)
	if seen[hash] then
		return
	end
	seen[hash] = true
	table.insert(zone, point)
end

-- Expand every existing zone tile one step forward (southeast / DIR_RIGHT).
-- Mutates currentZone in place; only keeps tiles safe for the selected pawn.
function customSkill:_expandDeploymentZone(defaultZone, currentZone, pawn)
	local seen = {}
	for _, point in ipairs(currentZone) do
		seen[more_plus.libs.boardUtils.getSpaceHash(point)] = true
	end

	for _, point in ipairs(defaultZone) do
		local neighbor = point + DIR_VECTORS[DIR_RIGHT]
		if Board:IsSafeForDeployment(pawn, neighbor) then
			self:_addPointIfNew(currentZone, seen, neighbor)
		end
	end
end

function customSkill.onDeploymentPointsRecalculated(defaultZone, currentZone, pawnId)
	if not Board or not Game or pawnId == nil then
		return
	end

	local pawn = Board:GetPawn(pawnId) or Game:GetPawn(pawnId)
	if not pawn then
		return
	end

	local pilot = pawn:GetPilot()
	if not (pilot and cplus_plus_ex:isSkillOnPilot(customSkill.id, pilot)) then
		return
	end

	customSkill:_expandDeploymentZone(defaultZone, currentZone, pawn)
end

function customSkill:setupEffect()
	table.insert(
		customSkill.events,
		memhack.events.onDeploymentPointsRecalculated:subscribe(customSkill.onDeploymentPointsRecalculated)
	)
end

return customSkill

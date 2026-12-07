local customSkill = cplus_plus_ex.baseClasses.SkillActive:new{
	id = "RrVanguard",
	name = "Vanguard",
	description = "Increase this Mech's deployment zone by 1 row to the southeast. If deployed furthest forward, gain a shield.",
	reusability = cplus_plus_ex.REUSABLILITY.PER_PILOT,
}

customSkill.DEBUG = false
local logger = memhack.logger
local SUBMODULE = logger.register("More+", "Vanguard", customSkill.DEBUG)

more_plus:addCustomTraitIcon(customSkill)

function customSkill:_addPointIfNew(zone, seen, point)
	local hash = more_plus.libs.boardUtils.getSpaceHash(point)
	if seen[hash] then
		return
	end
	seen[hash] = true
	table.insert(zone, point)
end

-- True when no other mech is strictly further southeast / forward.
function customSkill:_isFurthestForward(pawn)
	local space = pawn:GetSpace()
	if not Board:IsValid(space) then
		return false
	end

	local myId = pawn:GetId()
	for otherId = 0, 2 do
		if otherId ~= myId then
			local other = Board:GetPawn(otherId)
			if other and Board:IsValid(other:GetSpace()) and other:GetSpace().x > space.x then
				return false
			end
		end
	end
	return true
end

function customSkill:_getYBoundaries()
	local minY, maxY = 1, 6
	local deployZone = Game:GetDeploymentZone()
	if deployZone and #deployZone >= 1 then
		minY = deployZone[1].y
		maxY = deployZone[1].y
		for _, point in ipairs(deployZone) do
			if point.y < minY then
				minY = point.y
			end
			if point.y > maxY then
				maxY = point.y
			end
		end
	end
	return minY, maxY
end

-- Adds one full column based on the deploy points y boundaries
function customSkill:_expandDeploymentZone(currentZone, pawn)
	local minY, maxY = self:_getYBoundaries()
	local newRowX = currentZone[1].x
	local seen = {}
	for _, point in ipairs(currentZone) do
		if point.x > newRowX then
			newRowX = point.x
		end
		seen[more_plus.libs.boardUtils.getSpaceHash(point)] = true
	end
	newRowX = newRowX + 1
	for y = minY, maxY do
		local neighbor = Point(newRowX, y)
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

	customSkill:_expandDeploymentZone(currentZone, pawn)
end

function customSkill.onPawnLanded(pawnId)
	if not Board or pawnId == nil then
		return
	end

	local pawn = Board:GetPawn(pawnId)
	if not pawn then
		return
	end

	local pilot = pawn:GetPilot()
	if not (pilot and cplus_plus_ex:isSkillOnPilot(customSkill.id, pilot)) then
		return
	end

	if not customSkill:_isFurthestForward(pawn) then
		return
	end

	pawn:SetShield(true)
	Board:AddAlert(pawn:GetSpace(), "VANGUARD")
end

function customSkill:setupEffect()
	table.insert(
		customSkill.events,
		memhack.events.onDeploymentPointsRecalculated:subscribe(customSkill.onDeploymentPointsRecalculated)
	)
	table.insert(
		customSkill.events,
		modApi.events.onPawnLanded:subscribe(customSkill.onPawnLanded)
	)
end

return customSkill

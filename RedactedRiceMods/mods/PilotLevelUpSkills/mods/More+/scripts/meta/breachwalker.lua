local customSkill = cplus_plus_ex.baseClasses.SkillActive:new{
	id = "RrBreachwalker",
	icon = "img/combat/icons/icon_mp_RrBreachwalker.png",
	name = "Breachwalker",
	description = "When this pilot is sold, the next mission (that would not already have a secret pod) will spawn one.",
	reusability = cplus_plus_ex.REUSABLILITY.PER_PILOT,
}

customSkill.DEBUG = true
local logger = memhack.logger
local SUBMODULE = logger.register("More+", "Breachwalker", customSkill.DEBUG)

customSkill.trackedPilotIds = {}

more_plus:addCustomTraitIcon(customSkill)

function customSkill:_initSaveData()
	if GAME == nil then
		GAME = {}
	end
	if GAME.more_plus == nil then
		GAME.more_plus = {}
	end
	if GAME.more_plus.breachwalker == nil then
		GAME.more_plus.breachwalker = {}
	end
	if GAME.more_plus.breachwalker.pendingSecretPodCount == nil then
		GAME.more_plus.breachwalker.pendingSecretPodCount = 0
	end
end

function customSkill:_pendingSecretPodCount()
	customSkill:_initSaveData()
	return GAME.more_plus.breachwalker.pendingSecretPodCount
end

function customSkill:_addPendingSecretPod(amount)
	customSkill:_initSaveData()
	GAME.more_plus.breachwalker.pendingSecretPodCount = GAME.more_plus.breachwalker.pendingSecretPodCount + 1
end

function customSkill:_consumePendingSecretPod()
	customSkill:_initSaveData()
	local count = customSkill:_pendingSecretPodCount()
	if count <= 0 then
		return false
	end
	GAME.more_plus.breachwalker.pendingSecretPodCount = count - 1
	return true
end

function customSkill:_pilotsWithSkillIds()
	local ids = {}
	if not Game then
		return ids
	end
	for _, pilot in ipairs(Game:GetAvailablePilots()) do
		if cplus_plus_ex:isSkillOnPilot(customSkill.id, pilot) then
			ids[pilot:getIdStr()] = true
		end
	end
	return ids
end

function customSkill:refreshPilotTracking()
	if not Game then
		return
	end
	customSkill:_initSaveData()
	local current = customSkill:_pilotsWithSkillIds()
	for pilotId, _ in pairs(customSkill.trackedPilotIds) do
		if not current[pilotId] then
			customSkill:_addPendingSecretPod(1)
			logger.logDebug(SUBMODULE, "Pilot %s removed with Breachwalker, pending secret pods=%d", pilotId,
					customSkill:_pendingSecretPodCount())
		end
	end
	customSkill.trackedPilotIds = current
end

function customSkill:_missionAllowsSecret(mission)
	return not (mission and mission.BlockSecret)
end

function customSkill:_isSecretCompatibileTerrain(loc)
	if not Board:IsValid(loc) then
		return false
	end
	local terrain = Board:GetTerrain(loc)
	return terrain == TERRAIN_MOUNTAIN or terrain == TERRAIN_ICE
end

function customSkill:_boardHasSecretCompatibileTerrain()
	if not Board then
		return false
	end
	local size = Board:GetSize()
	for x = 0, size.x - 1 do
		for y = 0, size.y - 1 do
			local loc = Point(x, y)
			if customSkill:_isSecretCompatibileTerrain(loc) then
				return true
			end
		end
	end
	return false
end

function customSkill:_canTileBecomeSecretMountain(loc)
	if not Board:IsValid(loc) or Board:GetPodLandingPoint() == loc or Board:GetPawn(loc) then
		return false
	end
	return Board:GetTerrain(loc) == TERRAIN_ROAD
end

function customSkill:_findTileForSecretMountain()
	if not Board then
		return nil
	end
	local size = Board:GetSize()
	for x = 0, size.x - 1 do
		for y = 0, size.y - 1 do
			local loc = Point(x, y)
			if customSkill:_canTileBecomeSecretMountain(loc) then
				return loc
			end
		end
	end
	return nil
end

function customSkill:_secretPrechecks(mission)
	customSkill:_initSaveData()
	if customSkill:_pendingSecretPodCount() <= 0 or not Board then
		logger.logDebug(SUBMODULE, "No pending secret pod or board")
		return false
	end
	if not customSkill:_missionAllowsSecret(mission) then
		logger.logDebug(SUBMODULE, "Mission blocks secret pods, skipping")
		return false
	end

	-- TODO later: Need to see if I can figure out how to detect a strange pod space. Probably via memhack
	-- Then add a check here to ensure there is not already a secret on the board

	return true
end

function customSkill:_ensureSecretTerrain(mission)
	if not self:_secretPrechecks(mission) then
		return
	end
	if self:_boardHasSecretCompatibileTerrain() then
		logger.logDebug(SUBMODULE, "Board has compatible terrain already")
		return
	end
	local loc = self:_findTileForSecretMountain()
	if not loc then
		logger.logWarn(SUBMODULE, "No valid tile to place mountain for secret pod - will try again next mission")
		return
	end
	Board:SetTerrain(loc, TERRAIN_MOUNTAIN)
	Board:SetHealth(loc, 2, 2)
	logger.logDebug(SUBMODULE, "Placed mountain at %s for secret pod terrain", loc:GetString())
end

function customSkill:_trySpawnSecretPod()
	if not self:_secretPrechecks(GetCurrentMission()) then
		return
	end
	if not self:_boardHasSecretCompatibileTerrain() then
		logger.logWarn(SUBMODULE, "No valid tile to place mountain for secret pod - will try again next mission")
		return
	end
	if memhack.dll.dynamic.console.isSecretBound() then
		if customSkill:_consumePendingSecretPod() then
			memhack.dll.dynamic.console.secret()
			logger.logDebug(SUBMODULE, "Spawned secret time pod via console secret, pending=%d",
					customSkill:_pendingSecretPodCount())
			-- TODO later: Run a runLater to add alert to the secret location
		end
	else
		logger.logWarn(SUBMODULE, "secret console command not bound - will try again next mission")
	end
end

function customSkill:setupEffect()
	table.insert(customSkill.events, modApi.events.onFrameDrawStart:subscribe(function()
		if Board == nil and Game ~= nil then
			customSkill:refreshPilotTracking()
		end
	end))
	table.insert(customSkill.events, modApi.events.onMissionStart:subscribe(function(mission)
		customSkill:_ensureSecretTerrain(mission)
	end))
	table.insert(customSkill.events, modApi.events.onDeploymentPhaseEnd:subscribe(function()
		customSkill:_trySpawnSecretPod()
	end))
end

return customSkill
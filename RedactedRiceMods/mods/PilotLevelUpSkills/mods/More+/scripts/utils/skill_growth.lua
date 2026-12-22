-- Base class for pilot skills that scale with islands secured this run
--
-- Usage:
--   local customSkill = more_plus.baseClasses.SkillGrowth:new({
--       id = "RrThrive",
--       ...
--   })
--
--   function customSkill:applyBonusForSecuredIslands(mission, pawn, pilot, skill, islandCount, securedIsland)
--       ... Update logic for island count
--   end

local SkillGrowth = {}

setmetatable(SkillGrowth, { __index = cplus_plus_ex.baseClasses.SkillActive })
SkillGrowth.__index = SkillGrowth

SkillGrowth.skills = {}

SkillGrowth.DEBUG = true
local logger = memhack.logger
local SUBMODULE = logger.register("More+", "SkillGrowth", SkillGrowth.DEBUG)

function SkillGrowth:new(tbl)
	tbl = tbl or {}
	local obj = cplus_plus_ex.baseClasses.SkillActive:new(tbl)
	setmetatable(obj, self)
	SkillGrowth.skills[tbl.id] = obj
	return obj
end

function SkillGrowth:applyBonusForSecuredIslands(mission, pawn, pilot, skill, islandCount, securedIsland)
	logger.logError(SUBMODULE, "SkillGrowth applyBonusForSecuredIslands not implemented for skill %s", self.id)
end

function SkillGrowth:initGrowthSaveData()
	if GAME == nil then
		GAME = {}
	end
	if GAME.more_plus == nil then
		GAME.more_plus = {}
	end
	if GAME.more_plus.skillGrowth == nil then
		GAME.more_plus.skillGrowth = {}
	end
	if GAME.more_plus.skillGrowth.islandNumber == nil then
		GAME.more_plus.skillGrowth.islandNumber = 0
	end
end

function SkillGrowth:getCurrentIslandNumber()
	return GetSector() or 1
end

function SkillGrowth:getTrackedIslandNumber()
	self:initGrowthSaveData()
	return GAME.more_plus.skillGrowth.islandNumber
end

function SkillGrowth:updateSecuredIslandOnBossMissionEnd(mission)
	if not mission or not mission.BossMission then
		logger.logDebug(SUBMODULE, "Non-boss mission found")
		return
	end

	self:initGrowthSaveData()
	local gameCount = self:getCurrentIslandNumber()
	GAME.more_plus.skillGrowth.islandNumber = gameCount
	logger.logDebug(SUBMODULE, "Island boss mission ended. Updated secured island count to %d", gameCount)
end

function SkillGrowth:setupEffect()
	self:refreshSkillBonusesForPawns()
end

function SkillGrowth:refreshDescription(islandCount)
	if not self._description or not self.description or not self.buildDescription then
		return
	end
	modApi:setText(self.description, self:buildDescription(islandCount))
end

function SkillGrowth:refreshSkillBonusesForPawns(mission, securedIsland)
	if not Game then
		return
	end

	local islandCount = self:getTrackedIslandNumber()
	for pawnId = 0, 2 do
		local pawn = Game:GetPawn(pawnId)
		if pawn then
			local pilot = pawn:GetPilot()
			if pilot then
				for _, skillIdx in ipairs(cplus_plus_ex:getPilotSkillIndices(self.id, pilot)) do
					local pilotSkill = pilot:getLvlUpSkill(skillIdx)
					if pilotSkill then
						self:applyBonusForSecuredIslands(mission, pawn, pilot, pilotSkill, islandCount, securedIsland)
					end
				end
			end
		end
	end
end

function SkillGrowth:refreshAllBonuses(mission)
	local securedIsland = mission and mission.BossMission or false
	local islandCount = self:getTrackedIslandNumber()
	logger.logDebug(SUBMODULE, "Refreshing growth bonuses for %d islands secured", islandCount)
	for _, skill in pairs(SkillGrowth.skills) do
		skill:refreshSkillBonusesForPawns(mission, securedIsland)
		skill:refreshDescription(islandCount)
	end
end

function SkillGrowth:_baseInit()
	logger.logDebug(SUBMODULE, "SkillGrowth _baseInit")
	cplus_plus_ex.baseClasses.SkillActive:_baseInit()
	if SkillGrowth._growthBaseInited then
		logger.logDebug(SUBMODULE, "SkillGrowth _baseInit already inited")
		return
	end
	SkillGrowth._growthBaseInited = true

	modApi.events.onMissionEnd:subscribe(function(mission)
		SkillGrowth:updateSecuredIslandOnBossMissionEnd(mission)
		SkillGrowth:refreshAllBonuses(mission)
	end)
	modApi.events.onGameEntered:subscribe(function()
		SkillGrowth:refreshAllBonuses()
	end)
	modApi.events.onMissionStart:subscribe(function()
		SkillGrowth:refreshAllBonuses()
	end)
	logger.logDebug(SUBMODULE, "SkillGrowth initialized")
end

return SkillGrowth
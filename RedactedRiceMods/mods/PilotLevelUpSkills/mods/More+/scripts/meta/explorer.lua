local customSkill = cplus_plus_ex.baseClasses.SkillActive:new{
	id = "RrExplorer",
	name = "Explorer",
	description = "After completing a mission, automatically explore the current island.",
	reusability = cplus_plus_ex.REUSABLILITY.REUSABLE,
}

customSkill.DEBUG = false
local logger = memhack.logger
local SUBMODULE = logger.register("More+", "Explorer", customSkill.DEBUG)

customSkill.pendingExploreSector = nil

more_plus:addCustomTraitIcon(customSkill)

function customSkill:_initSaveData()
	if GAME == nil then
		GAME = {}
	end
	if GAME.more_plus == nil then
		GAME.more_plus = {}
	end
	if GAME.more_plus.explorer == nil then
		GAME.more_plus.explorer = {}
	end
	if GAME.more_plus.explorer.exploredSectors == nil then
		GAME.more_plus.explorer.exploredSectors = {}
	end
end

function customSkill:_sectorAlreadyExplored(sector)
	customSkill:_initSaveData()
	return GAME.more_plus.explorer.exploredSectors[sector] == true
end

function customSkill:_markSectorExplored(sector)
	customSkill:_initSaveData()
	GAME.more_plus.explorer.exploredSectors[sector] = true
end

function customSkill:_tryExplore()
	if customSkill.pendingExploreSector == nil or Board ~= nil or Game == nil then
		return
	end
	if customSkill:_sectorAlreadyExplored(customSkill.pendingExploreSector) then
		customSkill.pendingExploreSector = nil
		logger.logDebug(SUBMODULE, "Sector %s already explored, skipping", tostring(customSkill.pendingExploreSector))
		return
	end
	if memhack.dll.dynamic.console.isExploreBound() then
		memhack.dll.dynamic.console.explore()
		customSkill:_markSectorExplored(customSkill.pendingExploreSector)
		customSkill.pendingExploreSector = nil
		logger.logDebug(SUBMODULE, "Ran explore console for sector %s", tostring(customSkill.pendingExploreSector))
	else
		logger.logWarn(SUBMODULE, "explore console command not bound")
	end
end

function customSkill:setupEffect()
	table.insert(customSkill.events, modApi.events.onMissionEnd:subscribe(function()
		local sector = GetSector()
		if sector == nil or customSkill:_sectorAlreadyExplored(sector) then
			logger.logDebug(SUBMODULE, "Sector %s already explored or nil, skipping", tostring(sector))
			return
		end
		customSkill.pendingExploreSector = sector
		logger.logDebug(SUBMODULE, "Queued explore for sector %s after mission end", tostring(sector))
	end))
	table.insert(customSkill.events, modApi.events.onFrameDrawStart:subscribe(function()
		customSkill:_tryExplore()
	end))
end

return customSkill
local this = {}

local mod = mod_loader.mods[modApi.currentMod]
local path = mod.resourcePath
local scriptPath = mod.scriptPath

-- Register with logging system
local DEBUG = false
local logger = memhack.logger
local SUBMODULE = logger.register("Pilots+", "Warbot", DEBUG)

-- Require the pilotSkill_tooltip library
local pilotSkill_tooltip = require(scriptPath .. "libs/pilotSkill_tooltip")

local pilot = {
	Id = "Pilot_Warbot",
	Personality = "Warbot_Personality",
	Name = "Warbot",
	Sex = SEX_MALE,
	Skill = "Combat Protocols",
	Voice = "/voice/ralph",
}

local dialog = require(path .. "scripts/pilots/dialog_warbot")

function this:GetPilot()
	return pilot
end

-- Initialize GAME save data structure
function this:initGameSaveData()
	if GAME == nil then
		GAME = {}
	end

	if GAME.pilots_plus == nil then
		GAME.pilots_plus = {}
	end

	if GAME.pilots_plus.warbot == nil then
		GAME.pilots_plus.warbot = {}
	end

	if GAME.pilots_plus.warbot.added_count == nil
			or type(GAME.pilots_plus.warbot.added_count) == "number" then
		-- old saves used a single count for the whole run
		GAME.pilots_plus.warbot.added_count = {}
	end
end

function this:addVirtualSkills(pilotStruct)
	-- Warbot gains skills equal to their level
	-- At level 1: 1 skill, level 2: 3 skills (2 more)
	local pilotLevel = pilotStruct:getLevel()
	if pilotLevel < 1 then
		return
	end

	self:initGameSaveData()

	local pilotUid = pilotStruct:getUidStr()
	local targetSkillCount = pilotLevel == 1 and 1 or 3
	local currentSkillCount = GAME.pilots_plus.warbot.added_count[pilotUid] or 0

	-- Check if we already have the right number of skills
	if currentSkillCount < targetSkillCount then
		-- Add the missing skills
		local skillsToAdd = targetSkillCount - currentSkillCount
		logger.logDebug(SUBMODULE, "Warbot %s needs %d more virtual skills (current: %d, target: %d)",
				pilotUid, skillsToAdd, currentSkillCount, targetSkillCount)
		local addedCount, _ = cplus_plus_ex:addRandomVirtualSkillsToPilot(pilotStruct, skillsToAdd, "warbot")
		GAME.pilots_plus.warbot.added_count[pilotUid] = currentSkillCount + addedCount
	else
		logger.logDebug(SUBMODULE, "Warbot %s already has %d/%d virtual skills",
				pilotUid, currentSkillCount, targetSkillCount)
	end
	for i, skillId in ipairs(cplus_plus_ex:getVirtualSkills(pilotStruct)) do
		logger.logDebug(SUBMODULE, "  Virtual Skill %d: %s", i, skillId)
	end
end

function this:init(mod)
	logger.logDebug(SUBMODULE, "Initializing Warbot pilot")

	-- Create the pilot
	CreatePilot(pilot)

	-- Use pilotSkill_tooltip for the base registration, then override for dynamic behavior
	pilotSkill_tooltip.Add(pilot.Skill, PilotSkill(pilot.Skill,
			"Gets one level up skill at level 1 and three at level 2."))

	-- Register as a virtual skill source. Not strictly needed since we re-roll anyways
	cplus_plus_ex:registerVirtualSkillSource("warbot")

	logger.logDebug(SUBMODULE, "Warbot pilot initialized")
end

-- Handle pilot level changes to add virtual skills
-- Uses skill ID check to work with any pilot that has Combat Protocols
function this:onPilotLevelChanged(pilotStruct, changes)
	if not changes.level then
		return
	end
	-- Check by skill ID to be more generic
	local pilotSkill = pilotStruct:getSkill():get()
	if pilotSkill == pilot.Skill then
		logger.logDebug(SUBMODULE, "Warbot level changed to %d, checking virtual skills", pilotStruct:getLevel())
		self:addVirtualSkills(pilotStruct)
	end
end

-- Handle skill assignment completion to ensure virtual skills are correct
-- Uses skill ID check to work with any pilot that has Combat Protocols
function this:onSkillsAssigned()
	if not Game then return end

	local pilots = Game:GetAvailablePilots()
	for _, pilotStruct in ipairs(pilots) do
		-- Check by skill ID to be more generic
		local pilotSkill = pilotStruct:getSkill():get()
		if pilotSkill == pilot.Skill then
			logger.logDebug(SUBMODULE, "Skills assigned event, checking Warbot virtual skills")
			self:addVirtualSkills(pilotStruct)
		end
	end
end

function this:load(options, version)
	logger.logDebug(SUBMODULE, "Loading Warbot pilot module")

	-- Use memhack's onPilotChanged event which fires when pilot properties change
	memhack.hooks:addPilotChangedHook(function(pilotStruct, changes)
		self:onPilotLevelChanged(pilotStruct, changes)
	end)

	-- After skills are assigned, ensure warbot has the correct number of virtual skills
	cplus_plus_ex:addPostAssigningLvlUpSkillsHook(function()
		self:onSkillsAssigned()
	end)

	-- Register warbot's added_count data to persist across time travel
	cplus_plus_ex:registerTimeTravelerData(
		"pilots_plus",
		"warbot_added_count",
		function(pilotStruct)
			if pilotStruct:getIdStr() ~= pilot.Id then
				return nil
			end
			local pilotUid = pilotStruct:getUidStr()
			local count = (GAME and GAME.pilots_plus and GAME.pilots_plus.warbot
				and GAME.pilots_plus.warbot.added_count
				and GAME.pilots_plus.warbot.added_count[pilotUid]) or 0
			logger.logDebug(SUBMODULE, "Saving warbot added_count for time traveler %s: %d", pilotUid, count)
			return count
		end,
		function(pilotStruct, value)
			if pilotStruct:getIdStr() ~= pilot.Id or value == nil then
				return
			end
			self:initGameSaveData()
			local pilotUid = pilotStruct:getUidStr()
			GAME.pilots_plus.warbot.added_count[pilotUid] = value
			logger.logDebug(SUBMODULE, "Restored warbot added_count from time travel for %s: %d", pilotUid, value)
		end
	)
end

-- Register personality with dialog
local personality = CreatePilotPersonality(pilot.Personality, pilot.Name)
personality:AddDialogTable(dialog)
Personality[pilot.Personality] = personality

Pilot_Warbot_Ref = this
return Pilot_Warbot_Ref

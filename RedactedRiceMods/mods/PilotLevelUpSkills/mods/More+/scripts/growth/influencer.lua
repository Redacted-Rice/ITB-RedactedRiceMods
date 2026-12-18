local SkillGrowth = require(GetParentPath(GetParentPath(...)) .. "utils/skill_growth")

local customSkill = SkillGrowth:new{
	id = "RrInfluencer",
	icon = "img/advanced/combat/icons/icon_Pilot_Popular.png",
	name = "Influencer",
	description = "After securing an island, gain 1 Reputation for each island already secured before it.",
	reusability = cplus_plus_ex.REUSABLILITY.PER_PILOT,
	constraints = {
		skillExclusions = {"Popular"},
	},
}

customSkill.DEBUG = false
local logger = memhack.logger
local SUBMODULE = logger.register("More+", "Influencer", customSkill.DEBUG)

function customSkill:initSaveData()
	if GAME == nil then
		GAME = {}
	end
	if GAME.more_plus == nil then
		GAME.more_plus = {}
	end
	if GAME.more_plus.influencer == nil then
		GAME.more_plus.influencer = {}
	end
	if GAME.more_plus.influencer.lastIslandSecuredCount == nil then
		GAME.more_plus.influencer.lastIslandSecuredCount = 0
	end
end

function customSkill:applyBonusForSecuredIslands(pawn, pilot, skill, islandsSecured)
	self:initSaveData()
	local last = GAME.more_plus.influencer.lastIslandSecuredCount
	if islandsSecured > last and islandsSecured > 1 then
		Game:AddReputation(islandsSecured - 1)
		GAME.more_plus.influencer.lastIslandSecuredCount = islandsSecured
	end
end

return customSkill
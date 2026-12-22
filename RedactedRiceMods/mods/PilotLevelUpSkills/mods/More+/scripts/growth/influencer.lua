local SkillGrowth = require(GetParentPath(GetParentPath(...)) .. "utils/skill_growth")

local customSkill = SkillGrowth:new{
	id = "RrInfluencer",
	icon = "img/combat/icons/icon_mp_RrInfluencer.png",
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

function customSkill:totalRepEarned(islandsSecured)
	if islandsSecured <= 1 then
		return 0
	end
	return (islandsSecured - 1) * islandsSecured / 2
end

function customSkill:buildDescription(islandsSecured)
	return "Current: +" .. islandsSecured .. " Rep on island secured. Secured " ..
			islandsSecured .. " islands. " .. self._description
end

function customSkill:applyBonusForSecuredIslands(pawn, pilot, skill, islandsSecured, securedIsland)
	self:initSaveData()
	local last = GAME.more_plus.influencer.lastIslandSecuredCount
	if islandsSecured > last and islandsSecured > 1 then
		local repGain = islandsSecured - 1
		Game:AddReputation(repGain)
		GAME.more_plus.influencer.lastIslandSecuredCount = islandsSecured
		if securedIsland and Board and pawn then
			Board:AddAlert(pawn:GetSpace(), "+" .. repGain .. " Rep")
			Board:Ping(pawn:GetSpace(), GL_Color(200, 200, 200))
		end
	end
end

return customSkill
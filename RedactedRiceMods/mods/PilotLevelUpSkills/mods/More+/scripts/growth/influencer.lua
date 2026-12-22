local SkillGrowth = require(GetParentPath(GetParentPath(...)) .. "utils/skill_growth")

local customSkill = SkillGrowth:new{
	id = "RrInfluencer",
	icon = "img/combat/icons/icon_mp_RrInfluencer.png",
	name = "Influencer",
	description = "After securing an island, gain 1 Reputation for each island already secured before it.",
	reusability = cplus_plus_ex.REUSABLILITY.PER_PILOT,
	constraints = {
		skillExclusions = {"Popular", "Glamorous"},
		groups = {PlusHelper.GROUPS.REPUTATION},
	},
}

customSkill.DEBUG = false
local logger = memhack.logger
local SUBMODULE = logger.register("More+", "Influencer", customSkill.DEBUG)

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

function customSkill:applyBonusForSecuredIslands(mission, pawn, pilot, skill, islandsSecured, securedIsland)
	if securedIsland then
		local repGain = islandsSecured - 1
		Game:AddReputation(repGain)
		if Board and pawn then
			Board:AddAlert(pawn:GetSpace(), "+" .. repGain .. " Rep")
			Board:Ping(pawn:GetSpace(), GL_Color(200, 200, 200))
		end
	end
end

return customSkill
local SkillGrowth = require(GetParentPath(GetParentPath(...)) .. "utils/skill_growth")

local REP_BONUS_RATIO = 0.2

local customSkill = SkillGrowth:new{
	id = "RrGlamorous",
	icon = "img/combat/icons/icon_mp_RrInfluencer.png",
	name = "Glamorous",
	description = "After securing an island, gain extra Reputation equal to 20% of Rep earned from mission objectives (rounded down).",
	reusability = cplus_plus_ex.REUSABLILITY.REUSABLE,
	constraints = {
		skillExclusions = {"Popular", "Influencer"},
		groups = {PlusHelper.GROUPS.REPUTATION},
	},
}

customSkill.DEBUG = false
local logger = memhack.logger
local SUBMODULE = logger.register("More+", "Glamorous", customSkill.DEBUG)

function customSkill:_repEarnedFromMissionObjectives(mission)
	if not mission then
		return 0
	end
	local total = 0
	for _, obj in ipairs(mission:BaseCompletedObjectives()) do
		local rep = obj.rep
		if rep and rep > 0 and (obj.category == nil or obj.category == REWARD_REP) then
			total = total + rep
		end
	end
	return total
end

function customSkill:repBonusForIslands(mission)
	local rep = Game:GetReputation()
	if mission then
		rep = rep + self:_repEarnedFromMissionObjectives(mission)
	end
	return math.floor(rep * REP_BONUS_RATIO)
end

function customSkill:buildDescription(islandsSecured)
	-- Probably will be nil but thats fine
	local bonus = self:repBonusForIslands(GetCurrentMission())
	return "Current: +" .. bonus .. " Rep on island secured. " .. self._description
end

function customSkill:applyBonusForSecuredIslands(mission, pawn, pilot, skill, islandsSecured, securedIsland)
	if securedIsland then
		local repGain = self:repBonusForIslands(mission)
		Game:AddReputation(repGain)
		if Board and pawn then
			Board:AddAlert(pawn:GetSpace(), "+" .. repGain .. " Rep")
			Board:Ping(pawn:GetSpace(), GL_Color(200, 200, 200))
		end
	end
end

return customSkill
local SkillGrowth = require(GetParentPath(GetParentPath(...)) .. "utils/skill_growth")

local customSkill = SkillGrowth:new{
	id = "RrThrive",
	icon = "img/combat/icons/icon_mp_RrThrive.png",
	name = "Thrive",
	description = "+1 Max Health. +1 more per island secured up to 3 times (max +4 HP).",
	reusability = cplus_plus_ex.REUSABLILITY.REUSABLE,
	bonuses = {health = 0},
	constraints = {
		skillExclusions = {"Health", "HealthPlus"},
		groups = {cplus_plus_ex.GROUPS.ADD_HEALTH},
		pilotExclusions = {"Pilot_Zoltan", "Pilot_Rock"},
	},
}

function customSkill:healthBonusForIslands(islandsSecured)
	return 1 + math.min(islandsSecured, 3)
end

function customSkill:buildDescription(islandsSecured)
	local bonus = self:healthBonusForIslands(islandsSecured)
	return "Current: +" .. bonus .. " Max Health. Secured " ..
			islandsSecured .. " islands. " .. self._description
end

function customSkill:applyBonusForSecuredIslands(mission, pawn, pilot, skill, islandsSecured, securedIsland)
	local bonus = self:healthBonusForIslands(islandsSecured)
	local oldBonus = skill:getHealthBonus() or 0
	skill:setHealthBonus(bonus)
	local delta = bonus - oldBonus
	if securedIsland and Board and pawn and delta > 0 then
		Board:AddAlert(pawn:GetSpace(), "+" .. delta .. " HP")
		Board:Ping(pawn:GetSpace(), GL_Color(200, 50, 50))
	end
end

return customSkill
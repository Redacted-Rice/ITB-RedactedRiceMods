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

function customSkill:applyBonusForSecuredIslands(pawn, pilot, skill, islandsSecured)
	local bonus = 1 + math.min(islandsSecured, 3)
	skill:setHealthBonus(bonus)
end

return customSkill
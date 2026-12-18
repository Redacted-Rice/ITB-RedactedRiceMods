local SkillGrowth = require(GetParentPath(GetParentPath(...)) .. "utils/skill_growth")

local customSkill = SkillGrowth:new{
	id = "RrEmpower",
	icon = "img/combat/icons/icon_mp_RrEmpower.png",
	name = "Empower",
	description = "+1 Reactor Core after clearing one island, +1 more after clearing 3 islands.",
	reusability = cplus_plus_ex.REUSABLILITY.REUSABLE,
	bonuses = {cores = 0},
	constraints = {
		skillExclusions = {"Reactor"},
		groups = {PlusHelper.GROUPS.ADD_REACTOR},
	},
}

function customSkill:applyBonusForSecuredIslands(pawn, pilot, skill, islandsSecured)
	local bonus = islandsSecured >= 1 and 1 or 0
	if islandsSecured >= 3 then
		bonus = bonus + 1
	end
	skill:setCoresBonus(bonus)
end

return customSkill
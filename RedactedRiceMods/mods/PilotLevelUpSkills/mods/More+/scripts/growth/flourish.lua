local SkillGrowth = require(GetParentPath(GetParentPath(...)) .. "utils/skill_growth")

local customSkill = SkillGrowth:new{
	id = "RrFlourish",
	icon = "img/combat/icons/icon_mp_RrFlourish.png",
	name = "Flourish",
	description = "+1 Move, +1 more after securing a second island.",
	reusability = cplus_plus_ex.REUSABLILITY.REUSABLE,
	bonuses = {move = 0},
	constraints = {
		skillExclusions = {"Move", "MovePlus"},
		groups = {cplus_plus_ex.GROUPS.ADD_MOVE},
	},
}

function customSkill:applyBonusForSecuredIslands(pawn, pilot, skill, islandsSecured)
	local bonus = islandsSecured >= 2 and 2 or 1
	skill:setMoveBonus(bonus)
end

return customSkill
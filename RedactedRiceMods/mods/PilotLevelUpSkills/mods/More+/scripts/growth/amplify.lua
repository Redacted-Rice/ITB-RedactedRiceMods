local GRID_BASE = 3
local GRID_PER_ISLAND = 3
local SkillGrowth = require(GetParentPath(GetParentPath(...)) .. "utils/skill_growth")

local customSkill = SkillGrowth:new{
	id = "RrAmplify",
	icon = "img/combat/icons/icon_mp_RrAmplify.png",
	name = "Amplify",
	description = "+" .. GRID_BASE .. " Grid Defense, +" .. GRID_PER_ISLAND .. " more per island secured.",
	reusability = cplus_plus_ex.REUSABLILITY.REUSABLE,
	bonuses = {grid = 0},
	constraints = {
		skillExclusions = {"Grid", "GridPlus"},
		groups = {PlusHelper.GROUPS.ADD_GRID_DEF},
	},
}

function customSkill:applyBonusForSecuredIslands(pawn, pilot, skill, islandsSecured)
	local bonus = GRID_BASE + GRID_PER_ISLAND * islandsSecured
	skill:setGridBonus(bonus)
end

return customSkill
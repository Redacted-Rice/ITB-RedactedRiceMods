local GRID_BASE = 2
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

function customSkill:gridBonusForIslands(islandsSecured)
	return GRID_BASE + GRID_PER_ISLAND * islandsSecured
end

function customSkill:buildDescription(islandsSecured)
	local bonus = self:gridBonusForIslands(islandsSecured)
	return "Current: +" .. bonus .. " Grid Defense. Secured " ..
			islandsSecured .. " islands. " .. self._description
end

function customSkill:applyBonusForSecuredIslands(mission, pawn, pilot, skill, islandsSecured, securedIsland)
	local bonus = self:gridBonusForIslands(islandsSecured)
	local oldBonus = skill:getGridBonus() or 0
	skill:setGridBonus(bonus)
	local delta = bonus - oldBonus
	if securedIsland and Board and pawn and delta > 0 then
		Board:AddAlert(pawn:GetSpace(), "+" .. delta .. " Grid DEF")
		Board:Ping(pawn:GetSpace(), GL_Color(50, 200, 50))
	end
end

return customSkill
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

function customSkill:moveBonusForIslands(islandsSecured)
	return islandsSecured >= 2 and 2 or 1
end

function customSkill:buildDescription(islandsSecured)
	local bonus = self:moveBonusForIslands(islandsSecured)
	return "Current: +" .. bonus .. " Move. Secured " ..
			islandsSecured .. " islands. " .. self._description
end

function customSkill:applyBonusForSecuredIslands(mission, pawn, pilot, skill, islandsSecured, securedIsland)
	local bonus = self:moveBonusForIslands(islandsSecured)
	local oldBonus = skill:getMoveBonus() or 0
	skill:setMoveBonus(bonus)
	local delta = bonus - oldBonus
	if securedIsland and Board and pawn and delta > 0 then
		Board:AddAlert(pawn:GetSpace(), "+" .. delta .. " Move")
		Board:Ping(pawn:GetSpace(), GL_Color(200, 200, 50))
	end
end

return customSkill
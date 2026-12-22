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

function customSkill:coresBonusForIslands(islandsSecured)
	local bonus = islandsSecured >= 1 and 1 or 0
	if islandsSecured >= 3 then
		bonus = bonus + 1
	end
	return bonus
end

function customSkill:buildDescription(islandsSecured)
	local bonus = self:coresBonusForIslands(islandsSecured)
	return "Current: +" .. bonus .. " Reactor Core(s). Secured " ..
			islandsSecured .. " islands. " .. self._description
end

function customSkill:applyBonusForSecuredIslands(mission, pawn, pilot, skill, islandsSecured, securedIsland)
	local bonus = self:coresBonusForIslands(islandsSecured)
	local oldBonus = skill:getCoresBonus() or 0
	skill:setCoresBonus(bonus)
	local delta = bonus - oldBonus
	if securedIsland and Board and pawn and delta > 0 then
		Board:AddAlert(pawn:GetSpace(), "+" .. delta .. " Core")
		Board:Ping(pawn:GetSpace(), GL_Color(50, 50, 200))
	end
end

return customSkill
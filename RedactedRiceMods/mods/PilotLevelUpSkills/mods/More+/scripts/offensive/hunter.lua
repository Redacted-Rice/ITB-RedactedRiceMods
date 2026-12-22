local customSkill = cplus_plus_ex.baseClasses.SkillEffectModifier:new{
	id = "RrHunter",
	name = "Hunter",
	description = "+1 damage to enemies with the highest health among living enemies.",
	reusability = cplus_plus_ex.REUSABLILITY.REUSABLE,
	constraints = {
		groups = {PlusHelper.GROUPS.ADD_DAMAGE},
	},
	priority = 80,
	modifiesKillDamage = true,
}

customSkill.DEBUG = false
local logger = memhack.logger
local SUBMODULE = logger.register("More+", "Hunter", customSkill.DEBUG)

more_plus:addCustomTraitIcon(customSkill)

function customSkill:_isBonusDamageCandidate(currentDamage)
	return 
end

function customSkill:_maxLivingEnemyHealth()
	if not Board then
		return -1
	end
	local maxHealth = -1
	for _, enemy in ipairs(extract_table(Board:GetPawns(TEAM_ENEMY))) do
		local ePawn = Board:GetPawn(enemy)
		if ePawn and not ePawn:IsDead() then
			maxHealth = math.max(maxHealth, ePawn:GetHealth())
		end
	end
	return maxHealth
end

function customSkill:modifyKillDamage(source, attackingPawn, spaceDamage, indexes, targetPawn, currentDamage)
	if source ~= customSkill.SOURCE_ATTACKER or not targetPawn or not targetPawn:IsEnemy() then
		return currentDamage
	end
	if currentDamage <= 0 or currentDamage == DAMAGE_DEATH or currentDamage == DAMAGE_ZERO then
		return currentDamage
	end

	local maxEnemyHealth = self:_maxLivingEnemyHealth()
	if maxEnemyHealth < 0 then
		return currentDamage
	end
	if targetPawn:GetHealth() == maxEnemyHealth then
		return currentDamage + 1
	end
	return currentDamage
end

function customSkill:modifySpaceDamage(source, attackingPawn, phase, spaceDamage, indexes, targetPawn)
	local newDamage = self:modifyKillDamage(source, attackingPawn, spaceDamage, indexes, targetPawn, spaceDamage.iDamage)
	if newDamage == spaceDamage.iDamage then
		return
	end

	logger.logDebug(SUBMODULE, "Adding icon for %s", spaceDamage.loc:GetString())
	more_plus.libs.weaponPreview.ExecuteWithState(PlusHelper.convertPhase(phase),
		function()
			more_plus.addWeaponPreviewIcon(phase, spaceDamage.loc, more_plus.commonIcons.extraDamage.key, GetText(customSkill.name) .. ": " .. GetText(customSkill.description))
		end, attackingPawn:GetId()
	)
	spaceDamage.iDamage = newDamage
	logger.logDebug(SUBMODULE, "Added +1 damage to highest-HP vek at %s (health %d)",
			spaceDamage.loc:GetString(), targetPawn:GetHealth())
end

return customSkill
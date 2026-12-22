local customSkill = cplus_plus_ex.baseClasses.SkillEffectModifier:new{
	id = "RrBalanced",
	name = "Balanced",
	description = "Doubles damage to enemies when the piloted mech has the same health as the target.",
	reusability = cplus_plus_ex.REUSABLILITY.REUSABLE,
	constraints = {
		groups = {PlusHelper.GROUPS.ADD_DAMAGE},
	},
	priority = 50,
	modifiesKillDamage = true,
}

customSkill.DEBUG = false
local logger = memhack.logger
local SUBMODULE = logger.register("More+", "Balanced", customSkill.DEBUG)

more_plus:addCustomTraitIcon(customSkill)

function customSkill:modifyKillDamage(source, attackingPawn, spaceDamage, indexes, targetPawn, currentDamage)
	if source ~= customSkill.SOURCE_ATTACKER or not attackingPawn or not targetPawn or not targetPawn:IsEnemy() then
		return currentDamage
	end
	if attackingPawn:GetHealth() == targetPawn:GetHealth() and
			currentDamage > 0 and currentDamage ~= DAMAGE_DEATH and currentDamage ~= DAMAGE_ZERO then
		return currentDamage * 2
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
			more_plus.addWeaponPreviewIcon(phase, spaceDamage.loc, more_plus.commonIcons.crit.key, GetText(customSkill.name) .. ": " .. GetText(customSkill.description))
		end, attackingPawn:GetId()
	)
	local originalDamage = spaceDamage.iDamage
	spaceDamage.iDamage = newDamage
	logger.logDebug(SUBMODULE, "Doubled damage at %s from %d to %d (matching HP %d)",
			spaceDamage.loc:GetString(), originalDamage, spaceDamage.iDamage, attackingPawn:GetHealth())
end

return customSkill
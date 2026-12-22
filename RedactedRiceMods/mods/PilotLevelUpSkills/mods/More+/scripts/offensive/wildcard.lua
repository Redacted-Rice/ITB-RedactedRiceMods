local customSkill = cplus_plus_ex.baseClasses.SkillEffectModifier:new{
	id = "RrWildcard",
	name = "Wildcard",
	description = "+1 damage when attacking with a weapon from a different mech class.",
	reusability = cplus_plus_ex.REUSABLILITY.REUSABLE,
	constraints = {
		groups = {PlusHelper.GROUPS.ADD_DAMAGE},
	},
	priority = 80,
	modifiesKillDamage = true,
}

customSkill.DEBUG = false
local logger = memhack.logger
local SUBMODULE = logger.register("More+", "Wildcard", customSkill.DEBUG)

more_plus:addCustomTraitIcon(customSkill)

function customSkill:_weaponClass(weaponId)
	if not weaponId or weaponId == "Move" then
		return nil
	end
	local weapon = _G[weaponId]
	if type(weapon) ~= "table" then
		return nil
	end
	return weapon.Class
end

function customSkill:_isMismatchedClassWeapon(pawn, weaponId)
	local weaponClass = self:_weaponClass(weaponId)
	if not weaponClass or weaponClass == "Enemy" or weaponClass == "" then
		return false
	end
	local mechClass = pawn:GetClass()
	if not mechClass or mechClass == "" then
		return false
	end
	return weaponClass ~= mechClass
end

function customSkill:modifyKillDamage(source, attackingPawn, spaceDamage, indexes, targetPawn, currentDamage)
	logger.logDebug(SUBMODULE, "Modifying kill damage: %s", tostring(currentDamage))
	if source ~= customSkill.SOURCE_ATTACKER or not attackingPawn then
		return currentDamage
	end
	if currentDamage <= 0 or currentDamage == DAMAGE_DEATH or currentDamage == DAMAGE_ZERO then
		return currentDamage
	end

	local weaponId = attackingPawn:GetArmedWeapon()
	logger.logDebug(SUBMODULE, "Armed weapon: %s", tostring(weaponId))
	if weaponId and self:_isMismatchedClassWeapon(attackingPawn, weaponId) then
		logger.logDebug(SUBMODULE, "Adding +1 wrong class damage")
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
	logger.logDebug(SUBMODULE, "Added +1 wrong class damage at %s (weapon %s, mech class %s)",
			spaceDamage.loc:GetString(), tostring(attackingPawn:GetArmedWeapon()),
			tostring(attackingPawn:GetClass()))
end

return customSkill
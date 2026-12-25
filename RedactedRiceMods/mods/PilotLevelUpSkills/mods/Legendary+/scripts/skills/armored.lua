local customSkill = cplus_plus_ex.baseClasses.SkillTrait:new{
	id = "RrArmored",
	icon = "img/combat/icons/icon_armor.png",
	name = "Armored",
	description = "Piloted mech gains Armored, reducing incoming weapon damage by 1.",
	constraints = {
		pilotExclusions = {"Pilot_Assassin"},
	},
	reusabilityLimit = cplus_plus_ex.REUSABLILITY.REUSABLE,
}

customSkill.DEBUG = true
local logger = memhack.logger
local SUBMODULE = logger.register("Legendary+", "Armored", customSkill.DEBUG)

legendary_plus:addCustomTraitIcon(customSkill)

function customSkill:applyTrait(pawnId, pawn, isActive)
	if isActive then
		if not PawnTraits.hasTrait(pawn, "Armor") then
			logger.logDebug(SUBMODULE, "Setting pawn %d Armored", pawnId)
			PawnTraits.setTrait(pawn, "Armor", true)
			customSkill.modified[pawnId] = pawn
		else
			logger.logDebug(SUBMODULE, "Pawn %d already has Armored", pawnId)
		end
	elseif customSkill.modified[pawnId] then
		logger.logDebug(SUBMODULE, "Removing Armored from pawn %d", pawnId)
		PawnTraits.setTrait(pawn, "Armor", false)
		customSkill.modified[pawnId] = nil
	end
end

return customSkill
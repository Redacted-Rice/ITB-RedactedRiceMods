MemhackWeapons_EnergyHarvester = Skill:new{
	Name = "Energy Harvester",
	Description = "Attacks an adjacent square. On kill, heals 1 and gain boosted. On boss kill, gain a core.",
	Class = "",
	PowerCost = 1,
	Damage = 1,
	Icon = "weapons/passives/passive_chrono_homing.png",
	Range = 1,
	PathSize = 1,
	Upgrades = 1,
	UpgradeCost = {2},
	BaseWeaponId = "MemhackWeapons_EnergyHarvester",
	LaunchSound = "/weapons/electric_whip",
	TipImage = {
		Unit = Point(2, 3),
		Enemy = Point(2, 2),
		Target = Point(2, 2),
	},
}

Weapon_Texts.MemhackWeapons_EnergyHarvester_Upgrade1 = "+1 Damage"

MemhackWeapons_EnergyHarvester_A = MemhackWeapons_EnergyHarvester:new{
	Damage = 2,
	UpgradeDescription = "+1 Damage",
}

function MemhackWeapons_EnergyHarvester:GetSkillEffect(p1, p2)
	local ret = SkillEffect()

	if Board:IsPawnSpace(p2) or Board:IsBuilding(p2) then
		ret:AddAnimation(p1, "Lightning_Hit")
	end

	local direction = GetDirection(p2 - p1)
	local damage = SpaceDamage(p2, self.Damage)
	damage.sAnimation = "Lightning_Attack_" .. direction
	ret:AddDamage(damage)

	if Board:IsPawnSpace(p2) and not Board:IsBuilding(p2) then
		ret:AddAnimation(p2, "Lightning_Hit")
	end

	local attacker = Board:GetPawn(p1) or Pawn
	local target = Board:GetPawn(p2)
	if not attacker or not target or not target:IsEnemy() or not Board:IsDeadly(damage, attacker) then
		return ret
	end

	-- Small delay for visual effects
	local delayDamage = SpaceDamage(Point(0, 0), 0)
	delayDamage.bHide = true
	delayDamage.fDelay = 0.5
	ret:AddDamage(delayDamage)

	local repairDamage = SpaceDamage(p1, -1)
	repairDamage.iFire = EFFECT_REMOVE
	repairDamage.iAcid = EFFECT_REMOVE

	repairDamage.sScript = string.format([[
		local pawnId = %d
		local pawn = Board:GetPawn(pawnId) or Game:GetPawn(pawnId)
		if pawn then
			pawn:SetBoosted(true)
		end
	]], attacker:GetId())

	local alert = "ENERGY HARVESTED"
	if PawnTypeUtils.isBoss(target) then
		alert = "CORE HARVESTED"
		repairDamage.sScript = repairDamage.sScript .. string.format([[
			Game:AddCores(1)
		]])
	end
	repairDamage.sScript = repairDamage.sScript .. string.format([[
		Board:AddAlert(%s, %q)
	]], p1:GetString(), alert)

	ret:AddDamage(repairDamage)
	return ret
end

return MemhackWeapons_EnergyHarvester
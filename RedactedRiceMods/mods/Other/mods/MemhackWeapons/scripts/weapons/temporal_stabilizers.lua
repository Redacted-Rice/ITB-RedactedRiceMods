MemhackWeapons_TemporalStabilizers = PassiveSkill:new{
	Name = "Temporal Stabilizers",
	Description = "Start each mission with +1 turn reset.",
	PowerCost = 0,
	Icon = "weapons/passives/passive_chrono_homing.png",
	Passive = "MemhackWeapons_TemporalStabilizers",
	ResetBonus = 1,
	Upgrades = 2,
	UpgradeCost = {1, 1},
	UpgradeList = {"+1 Reset", "+1 Reset"},
	TipImage = {
		Unit = Point(2, 3),
		Target = Point(2, 3),
	},
}

Weapon_Texts.MemhackWeapons_TemporalStabilizers_Upgrade1 = "+1 Reset"
Weapon_Texts.MemhackWeapons_TemporalStabilizers_Upgrade2 = "+1 Reset"

MemhackWeapons_TemporalStabilizers_A = MemhackWeapons_TemporalStabilizers:new{
	ResetBonus = 2,
	UpgradeDescription = "Gain an additional reset per mission.",
}

MemhackWeapons_TemporalStabilizers_B = MemhackWeapons_TemporalStabilizers:new{
	ResetBonus = 2,
	UpgradeDescription = "Gain an additional reset per mission.",
}

MemhackWeapons_TemporalStabilizers_AB = MemhackWeapons_TemporalStabilizers:new{
	ResetBonus = 3,
}

function MemhackWeapons_TemporalStabilizers:GetSkillEffect(p1, p2)
	Board:AddAlert(p1, "+1 Reset Turn")
	return SkillEffect()
end

function MemhackWeapons_TemporalStabilizers:applyResetBonus()
	local bonus = self.ResetBonus or 0
	if bonus > 0 then
		Game:AddTurnResetsRemaining(bonus)
	end
end

function MemhackWeapons_TemporalStabilizers:GetPassiveSkillEffect_MissionStartHook(mission)
	self:applyResetBonus()
end

function MemhackWeapons_TemporalStabilizers:GetPassiveSkillEffect_OnMissionNextPhaseCreated(prevMission, nextMission)
	self:applyResetBonus()
end

PassiveEffect:addPassiveEffect("MemhackWeapons_TemporalStabilizers", {
	"missionStartHook",
	"onMissionNextPhaseCreated",
})

return MemhackWeapons_TemporalStabilizers
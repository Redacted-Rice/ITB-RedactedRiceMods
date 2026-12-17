MemhackWeapons_ChronoBeacons = PassiveSkill:new{
	Name = "Chrono Beacons",
	Description = "Time Pods target the strongest Vek on the board.",
	PowerCost = 1,
	Icon = "weapons/passives/passive_chrono_homing.png",
	Passive = "MemhackWeapons_ChronoBeacons",
	Upgrades = 1,
	UpgradeCost = {1},
	Overcharged = false,
	TipImage = {
		Unit = Point(2, 1),
		Enemy = Point(2, 3),
		Target = Point(2, 3),
	},
	TargetId = nil,

	DebrisImage = mod_loader.mods[modApi.currentMod].resourcePath .. "img/effects/chrono_debris.png",
	OverchargedDamage = 2,

	-- Experimentally seems the right delay
	DebrisSpeed = 13, -- tiles per second
	DebrisOffsetX = -14,
	DebrisOffsetY = 5,
	DebrisNumFrames = 7,
	DebrisFrameDelay = 0.09,
	DebrisDelayBefore = 0.5,
	DebrisDelayAfter = 0.5,
	DebrisDelayForSound = 0.2,

	_debrisFlight = nil,
	_debrisSurface = nil,
	_debrisScaledSurface = nil,
	_debrisScaledFor = nil,
	_debrisClipRect = sdl.rect(0, 0, 0, 0),
}

Weapon_Texts.MemhackWeapons_ChronoBeacons_Upgrade1 = "Overcharged"

MemhackWeapons_ChronoBeacons_A = MemhackWeapons_ChronoBeacons:new{
	UpgradeDescription = "After deployment, a chrono debris fragment strikes the weakest Vek for 2 damage.",
	Overcharged = true,
}

-- This is all a bit janky but its working so I don't want to
-- mess with it too much
function MemhackWeapons_ChronoBeacons:boardTileToScreen(tileX, tileY)
	local scale = GetBoardScale()
	local uiScale = GetUiScale()
	local tile00, _, _, tw, th = getScreenRefs(scale)
	local tileW = tw * uiScale
	local tileH = th * uiScale

	return {
		x = tile00.x + tileW * (tileX - tileY) * scale,
		y = tile00.y + tileH * (tileX + tileY) * scale,
	}
end

function MemhackWeapons_ChronoBeacons:getChronoDebrisOffscreenStart(target)
	local tileX = target.x
	local tileY = target.y

	while tileX > -4 and tileY > -4 do
		tileX = tileX - 7
		tileY = tileY + 1
	end

	return tileX, tileY
end

function MemhackWeapons_ChronoBeacons:getChronoDebrisScaledSurface(drawScale)
	if not self._debrisSurface then
		self._debrisSurface = sdlext.surface(self.DebrisImage)
	end
	if self._debrisScaledFor ~= drawScale then
		self._debrisScaledFor = drawScale
		self._debrisScaledSurface = sdl.scaled(drawScale, self._debrisSurface)
	end
	return self._debrisScaledSurface
end

function MemhackWeapons_ChronoBeacons:getChronoDebrisFallDistance(target)
	local fromX, fromY = self:getChronoDebrisOffscreenStart(target)
	local dx = target.x - fromX
	local dy = target.y - fromY
	return fromX, fromY, math.sqrt(dx * dx + dy * dy)
end

function MemhackWeapons_ChronoBeacons:getChronoDebrisFallTime(distance)
	if distance <= 0 then
		return 0
	end
	return distance / self.DebrisSpeed
end

function MemhackWeapons_ChronoBeacons:getChronoDebrisTiming(target)
	local fromX, fromY, distance = self:getChronoDebrisFallDistance(target)
	local fallTime = self:getChronoDebrisFallTime(distance)
	local trailingFrameTime = (self.DebrisNumFrames - 1) * self.DebrisFrameDelay
	local firstFrameDuration = fallTime - trailingFrameTime

	if firstFrameDuration < 0 then
		firstFrameDuration = 0
	end

	return {
		fromX = fromX,
		fromY = fromY,
		distance = distance,
		fallTime = fallTime,
		firstFrameDuration = firstFrameDuration,
		totalDuration = self.DebrisDelayBefore + fallTime,
		delayBefore = self.DebrisDelayBefore,
	}
end

function MemhackWeapons_ChronoBeacons:getChronoDebrisFrameIndex(flight, elapsed)
	if elapsed < flight.firstFrameDuration then
		return 0
	end

	local animElapsed = elapsed - flight.firstFrameDuration
	return math.min(
		self.DebrisNumFrames - 1,
		1 + math.floor(animElapsed / self.DebrisFrameDelay)
	)
end

function MemhackWeapons_ChronoBeacons:blitChronoDebrisFrame(screen, drawScale, frameIndex, screenPos)
	local surface = self:getChronoDebrisScaledSurface(drawScale)
	local frameW = math.floor(surface:w() / self.DebrisNumFrames)
	local frameH = surface:h()
	local x = math.floor(screenPos.x + self.DebrisOffsetX * drawScale)
	local y = math.floor(screenPos.y + self.DebrisOffsetY * drawScale)

	self._debrisClipRect.x = x
	self._debrisClipRect.y = y
	self._debrisClipRect.w = frameW
	self._debrisClipRect.h = frameH

	local currentClipRect = screen:getClipRect()
	if currentClipRect then
		self._debrisClipRect = self._debrisClipRect:getIntersect(currentClipRect)
	end

	screen:clip(self._debrisClipRect)
	screen:blit(surface, nil, x - frameIndex * frameW, y)
	screen:unclip()
end

function MemhackWeapons_ChronoBeacons:queueChronoDebrisFlight(target)
	local timing = self:getChronoDebrisTiming(target)
	self._debrisFlight = {
		fromX = timing.fromX,
		fromY = timing.fromY,
		toX = target.x,
		toY = target.y,
		startTime = os.clock(),
		fallTime = timing.fallTime,
		delayBefore = 0,
		firstFrameDuration = timing.firstFrameDuration,
		totalDuration = timing.totalDuration,
	}
end

function MemhackWeapons_ChronoBeacons:buildChronoDebrisEffect(target)
	local effect = SkillEffect()
	if not target or not Board or not Board:IsValid(target) then
		return effect
	end

	local timing = self:getChronoDebrisTiming(target)

	effect:AddScript([[local p = ]] .. target:GetString() .. [[
			Board:AddAlert(p, "DEBRIS INCOMING")
			Board:Ping(p, GL_Color(255, 50, 50))]])
	effect:AddDelay(timing.delayBefore)
	effect:AddSound("/props/pod_incoming")
	effect:AddDelay(self.DebrisDelayForSound)
	effect:AddScript("MemhackWeapons_ChronoBeacons:queueChronoDebrisFlight(" .. target:GetString() .. ")")
	effect:AddDelay(timing.fallTime)

	local damage = SpaceDamage(target, self.OverchargedDamage)
	damage.sSound = "/impact/dynamic/rock"
	effect:AddDamage(damage)

	if self.DebrisDelayAfter > 0 then
		effect:AddDelay(self.DebrisDelayAfter)
	end

	return effect
end

function MemhackWeapons_ChronoBeacons:GetSkillEffect(p1, p2)
	local effect = SkillEffect()
	local damage = self.Overcharged and 2 or DAMAGE_DEATH
	local target = self.TipImage.Target
	local alertStr = self.Overcharged and "DEBRIS INCOMING" or "POD INCOMING"
	effect:AddScript([[local p = ]] .. target:GetString() .. [[
			Board:AddAlert(p, "]] .. alertStr .. [[")
			Board:Ping(p, GL_Color(255, 50, 50))]])
	effect:AddDelay(2)
	effect:AddDamage(SpaceDamage(target, damage))
	effect:AddDelay(2)
	return effect
end

function MemhackWeapons_ChronoBeacons:getVekPriorityTier(pawn)
	if PawnTypeUtils.isBoss(pawn) then
		return 4
	end
	-- psion
	if PawnTypeUtils.isSpawnCategory(pawn, "Leader") then
		return 3
	end
	if _G[pawn:GetType()].Tier == TIER_ALPHA then
		return 2
	end
	if PawnTypeUtils.isSpawnCategory(pawn, "Unique") then
		return 1
	end
	if PawnTypeUtils.isSpawnCategory(pawn, "Core") then
		return 0
	end
	return -1
end

function MemhackWeapons_ChronoBeacons:isStrongerVekTarget(tier, health, pawnId, bestTier, bestHealth, bestId)
	if health ~= bestHealth then
		return health > bestHealth
	end
	if tier ~= bestTier then
		return tier > bestTier
	end
	return pawnId > bestId
end

function MemhackWeapons_ChronoBeacons:isWeakerVekTarget(tier, health, pawnId, bestTier, bestHealth, bestId)
	return not self:isStrongerVekTarget(tier, health, pawnId, bestTier, bestHealth, bestId)
end

function MemhackWeapons_ChronoBeacons:findVekSpace(isPreferred)
	if not Board then
		return nil
	end

	local bestSpace, bestTier, bestHealth, bestId
	for _, pawnId in ipairs(extract_table(Board:GetPawns(TEAM_ANY))) do
		local pawn = Board:GetPawn(pawnId)
		if pawn and pawn:IsEnemy() and pawn:GetHealth() > 0 and
				not PawnTypeUtils.isSpawnCategory(pawn, "Bots")then
			local tier = self:getVekPriorityTier(pawn)
			local health = pawn:GetMaxHealth()
			if not bestSpace or isPreferred(tier, health, pawnId, bestTier, bestHealth, bestId) then
				bestTier = tier
				bestHealth = health
				bestId = pawnId
				bestSpace = pawn:GetSpace()
			end
		end
	end
	return bestSpace, bestId
end

function MemhackWeapons_ChronoBeacons:fireOverchargedStrike()
	local target = self:findVekSpace(function(tier, health, pawnId, bestTier, bestHealth, bestId)
		return self:isWeakerVekTarget(tier, health, pawnId, bestTier, bestHealth, bestId)
	end)
	if not target or not Board:IsValid(target) then
		return
	end
	Board:AddEffect(self:buildChronoDebrisEffect(target))
end

function MemhackWeapons_ChronoBeacons:GetPassiveSkillEffect_OnDeploymentPhaseEnd()
	if not Board then
		return
	end

	if self.Overcharged then
		self:fireOverchargedStrike()
	end

	local target, id = self:findVekSpace(function(tier, health, pawnId, bestTier, bestHealth, bestId)
		return self:isStrongerVekTarget(tier, health, pawnId, bestTier, bestHealth, bestId)
	end)
	if not target or not Board:IsValid(target) then
		return
	end

	self.TargetId = id
	Board:SetPodLandingPoint(target)
end

-- This keeps the vek from soft locking on being killed
function MemhackWeapons_ChronoBeacons:GetPassiveSkillEffect_OnPodLanded()
	local pawn = Board:GetPawn(self.TargetId)
	if pawn then
		Board:RemovePawn(pawn)
	end
end

function MemhackWeapons_ChronoBeacons:GetPassiveSkillEffect_OnFrameDrawStart(screen)
	if not Board or not self._debrisFlight then
		return
	end

	local flight = self._debrisFlight
	local elapsed = os.clock() - flight.startTime

	if elapsed >= flight.fallTime then
		self._debrisFlight = nil
		return
	end

	local moveElapsed = elapsed
	local flyProgress = 0
	if moveElapsed > 0 and flight.fallTime > 0 then
		flyProgress = math.min(1, moveElapsed / flight.fallTime)
	end

	local tileX = flight.fromX + (flight.toX - flight.fromX) * flyProgress
	local tileY = flight.fromY + (flight.toY - flight.fromY) * flyProgress
	local drawScale = GetBoardScale() * GetUiScale()
	local screenPos = self:boardTileToScreen(tileX, tileY)
	local frameIndex = self:getChronoDebrisFrameIndex(flight, elapsed)

	self:blitChronoDebrisFrame(screen, drawScale, frameIndex, screenPos)
end

function MemhackWeapons_ChronoBeacons:GetPassiveSkillEffect_OnGameExited()
	self._debrisFlight = nil
end

PassiveEffect:addPassiveEffect("MemhackWeapons_ChronoBeacons", {
	"onDeploymentPhaseEnd",
	"onFrameDrawStart",
	"onGameExited",
	"onPodLanded",
})

return MemhackWeapons_ChronoBeacons
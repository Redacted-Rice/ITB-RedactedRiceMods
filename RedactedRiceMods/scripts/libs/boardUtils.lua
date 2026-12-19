--[[
BoardUtils - Utilities related to board, pathing, and movement

Wiki: https://github.com/Redacted-Rice/ITB-RedactedRiceMods/wiki/%5BLib%5D-BoardUtils

Author: Das Keifer of Redacted Rice
Discord Server: https://discord.gg/CNjTVrpN4v
]]

local VERSION = "1.8.4"

-- Version check
local isNewestVersion = false
	or BoardUtils == nil
	or modApi:isVersionAbove(VERSION, BoardUtils.version)

if isNewestVersion then
	LOG("BoardUtils: Loading version " .. VERSION .. " (previous: " .. tostring(BoardUtils and BoardUtils.version or "none") .. ")")

	-- Initialize global singleton
	BoardUtils = BoardUtils or {}
	BoardUtils.version = VERSION

	-- Initialize data tables
	BoardUtils.hijackedFlying = BoardUtils.hijackedFlying or {}
	BoardUtils.hijackedPath = BoardUtils.hijackedPath
	BoardUtils.hijackedPathPawnId = BoardUtils.hijackedPathPawnId
	-- Caches pathing for performance reasons
	BoardUtils.movePathCache = {}
	BoardUtils.reachableCache = {}
	BoardUtils.NO_PATH = BoardUtils.NO_PATH or {}

	-- Constants
	BoardUtils.SPACE_DAMAGE_KEYS = {
		"bEvacuate",
		"iInjure",
		"iCrack",
		"bSimpleMark",
		"iPush",
		"sPawn",
		"iDamage",
		"bKO_Effect",
		"sItem",
		"iPawnTeam",
		"iFrozen",
		"sScript",
		"bHideIcon",
		"sSound",
		"iFire",
		"sImageMark",
		"iShield",
		"iSmoke",
		"iAcid",
		"sAnimation",
		"iTerrain",
		--"loc",
		"bHide",
		"fDelay",
		"bHidePath",
	}

	function BoardUtils.isPawnHijackedFlying(pawn)
		return BoardUtils.hijackedFlying[pawn:GetId()]
	end

	function BoardUtils.isPawnFlying(pawn)
		return pawn:IsFlying() and not BoardUtils.isPawnHijackedFlying(pawn)
	end

	-- Removes web/grapple from a pawn using and off board hop
	-- Thanks Generic for the pattern.
	function BoardUtils.breakGrapple(pawn, options)
		if not pawn or not Board or Board:IsTipImage() then
			return
		end
		options = options or {}
		modApi:scheduleHook(550, function()
			local space = pawn:GetSpace()
			pawn:SetSpace(Point(-1, -1))
			modApi:runLater(function()
				pawn:SetSpace(space)
				if options.alert and space then
					Board:AddAlert(space, options.alert)
				end
				if options.pingColor and space then
					Board:Ping(space, options.pingColor)
				end
			end)
		end)
	end

	-- Helper for building the common "allow this if a condition is met, otherwise
	-- defer to whatever was already there" override chain used by CanMoveOn*/
	-- CanMoveThrough*
	-- Example: BoardUtils.CanMoveOnWater = BoardUtils.makeAllowIf(BoardUtils.CanMoveOnWater, myPredicate)
	function BoardUtils.makeAllowIf(original, allowIfFn)
		return function(pawn)
			if allowIfFn(pawn) then
				return true
			end
			if original ~= nil then
				return original(pawn)
			end
			return false
		end
	end

	-- Convenience wrapper: allowIfFn checks cplus_plus_ex:isSkillOnPawn for skillId.
	-- Example: BoardUtils.CanMoveOnWater = BoardUtils.makeAllowIfHasSkill(BoardUtils.CanMoveOnWater, customSkill.id)
	function BoardUtils.makeAllowIfHasSkill(original, skillId)
		return BoardUtils.makeAllowIf(original, function(pawn)
			return cplus_plus_ex:isSkillOnPawn(skillId, pawn)
		end)
	end

	function BoardUtils.setHijackedFlying(pawn, enabled)
		if enabled then
			BoardUtils.hijackedFlying[pawn:GetId()] = true
			pawn:SetFlying(true)
		elseif BoardUtils.hijackedFlying[pawn:GetId()] then
			BoardUtils.hijackedFlying[pawn:GetId()] = nil
			pawn:SetFlying(false)
		end
	end

	-- Road Runner (Kwan): pilot can pass through enemy units while moving
	-- So can flying and jumping but those currently are handled by the
	-- pawnCheckType setting. In the future maybe migrate to using this
	-- instead?
	function BoardUtils.canPassThroughEnemyPawns(pawn)
		local pilot = pawn:GetPilot()
		return pilot ~= nil and pilot:getSkillStr() == "Road_Runner"
	end

	-- Override as needed per skills that allow this.
	-- Make sure to call original
	if not BoardUtils.CanMoveOnMountains then
		function BoardUtils.CanMoveOnMountains(pawn)
			return false
		end
	end

	-- Override as needed per skills that allow this.
	-- Make sure to call original
	if not BoardUtils.CanMoveOnBuildings then
		function BoardUtils.CanMoveOnBuildings(pawn)
			return false
		end
	end

	-- Vanilla: only flying pawns can be over holes
	-- Override for skills that grant hole immunity without granting full flight.
	if not BoardUtils.CanMoveOnHoles then
		function BoardUtils.CanMoveOnHoles(pawn)
			return BoardUtils.isPawnFlying(pawn)
		end
	end

	-- Vanilla: flying pawns hover above water/lava/acid, and massive pawns can
	-- move into them but not fire
	if not BoardUtils.CanMoveOnWater then
		function BoardUtils.CanMoveOnWater(pawn)
			return BoardUtils.isPawnFlying(pawn) or pawn:IsMassive()
		end
	end

	-- CanMoveThrough* below governs passing over terrain without landing on it,
	-- distinct from CanMoveOn* above (ending movement). Jumpers and teleporters
	-- can pass over much unlandable terrain. Fliers can do so as well but are
	-- already covered via the matching CanMoveOn* fallback (if you can land on
	-- it, you can pass  through it). Skills only need to override CanMoveOn* (eg.
	-- Nimble, Pontoons/Admiral) and get the matching CanMoveThrough* for "free".
	if not BoardUtils.CanMoveThroughHoles then
		function BoardUtils.CanMoveThroughHoles(pawn)
			return pawn:IsJumper() or pawn:IsTeleporter()
					or BoardUtils.CanMoveOnHoles(pawn)
		end
	end

	if not BoardUtils.CanMoveThroughWater then
		function BoardUtils.CanMoveThroughWater(pawn)
			return pawn:IsJumper() or pawn:IsTeleporter()
					or BoardUtils.CanMoveOnWater(pawn)
		end
	end

	if not BoardUtils.CanMoveThroughBuildings then
		function BoardUtils.CanMoveThroughBuildings(pawn)
			return pawn:IsJumper() or pawn:IsTeleporter()
					or BoardUtils.CanMoveOnBuildings(pawn)
		end
	end

	if not BoardUtils.CanMoveThroughMountains then
		function BoardUtils.CanMoveThroughMountains(pawn)
			return pawn:IsJumper() or pawn:IsTeleporter()
					or BoardUtils.CanMoveOnMountains(pawn)
		end
	end

	function BoardUtils.setHijackedPath(path, pawnId)
		BoardUtils.hijackedPath = path
		BoardUtils.hijackedPathPawnId = pawnId
	end

	function BoardUtils.getHijackedPath()
		return BoardUtils.hijackedPath
	end

	-- Returns the stored path only when it matches this pawn's move (pawn, start, end).
	-- Hijacked paths are global and can be left over from another pawn's move or an attack preview.
	function BoardUtils.getHijackedPathForMove(pawnId, p1, p2)
		local path = BoardUtils.hijackedPath
		if not path or path:size() == 0 then
			return nil
		end

		if BoardUtils.hijackedPathPawnId ~= pawnId then
			return nil
		end

		local pathStart = path:index(1)
		local pathEnd = path:index(path:size())
		if pathStart == p1 and pathEnd == p2 then
			return path
		end

		return nil
	end

	function BoardUtils.clearHijackedPath()
		BoardUtils.hijackedPath = nil
		BoardUtils.hijackedPathPawnId = nil
	end

	-- Move types from memedit constants.lua (SPACE_DAMAGE_PLIST_TYPE_*)
	function BoardUtils.skillEffectUsesPathMovement(skillEffect)
		if not skillEffect or not skillEffect.effect then
			return true
		end

		for idx = 1, skillEffect.effect:size() do
			local spaceDamage = skillEffect.effect:index(idx)
			if spaceDamage:IsMovement() then
				if not spaceDamage.GetMoveType then
					return true
				end
				local moveType = spaceDamage:GetMoveType()
				if moveType == SPACE_DAMAGE_PLIST_TYPE_MOVE
						or moveType == SPACE_DAMAGE_PLIST_TYPE_BURROW then
					return true
				end
				return false
			end
		end

		return true
	end

	function BoardUtils.skillEffectUsesPointToPointMovement(skillEffect)
		return not BoardUtils.skillEffectUsesPathMovement(skillEffect)
	end

	function BoardUtils.addForcedSingleMove(skillEffect, pawnId, dest)
		local moveDamage = SpaceDamage(dest, 0)
		moveDamage.sScript = [[Board:GetPawn(]] .. pawnId .. [[):SetSpace(]] .. dest:GetString() .. [[)]]
		skillEffect:AddDamage(moveDamage)
	end

	-- Copy non-movement skill effect entries so movement can be replaced safely.
	function BoardUtils.extractNonMoveSkillEffectEntries(skillEffect)
		local preservedDamages = {}
		for i = 1, skillEffect.effect:size() do
			local spaceDamage = skillEffect.effect:index(i)
			if not spaceDamage:IsMovement() then
				-- This seems to get a reference that can be changed so
				-- instead copy the data to a table
				local copy = {}
				for _, key in ipairs(BoardUtils.SPACE_DAMAGE_KEYS) do
					copy[key] = spaceDamage[key]
				end
				-- Point is userdata and needs to be copied too
				copy.loc = Point(spaceDamage.loc)
				table.insert(preservedDamages, copy)
			end
		end
		return preservedDamages
	end

	function BoardUtils.addSkillEffectEntries(skillEffect, preservedDamages)
		for _, damage in ipairs(preservedDamages) do
			local recreated = SpaceDamage()
			for _, key in ipairs(BoardUtils.SPACE_DAMAGE_KEYS) do
				recreated[key] = damage[key]
			end
			-- Already copied the point so don't need to again
			recreated.loc = damage.loc
			skillEffect:AddDamage(recreated)
		end
	end

	function BoardUtils.addForcedMove(skillEffect, path, delay, pawnId)
		delay = delay or FULL_DELAY

		-- Preserve any existing damage effects (e.g. momentum, rally, shatterstep).
		local preservedDamages = BoardUtils.extractNonMoveSkillEffectEntries(skillEffect)

		-- Clear the existing move from the skilleffect
		skillEffect.effect = SkillEffect().effect

		-- Add move for display purposes. This won't let us move onto unmovable spaces reliably
		skillEffect:AddMove(path, delay)

		if not pawnId then
			local pathPawn = Board:GetPawn(path:index(1))
			pawnId = pathPawn and pathPawn:GetId()
		end

		-- Store the hijacked path so other systems can use it
		BoardUtils.setHijackedPath(path, pawnId)
		local secondToLastSpace = path:index(path:size() - 1)
		local lastSpace = path:index(path:size())
		BoardUtils.addForcedSingleMove(skillEffect, pawnId, lastSpace)

		BoardUtils.addSkillEffectEntries(skillEffect, preservedDamages)
	end

	function BoardUtils.makeInSubsetMatcher(tiles)
		return function(point, hash)
			return tiles[hash] ~= nil
		end
	end

	function BoardUtils.isAPlayerTeam(team)
		return team == TEAM_PLAYER or team == TEAM_MECH
	end
	function BoardUtils.isAnEnemyTeam(team)
		return team == TEAM_BOTS or team == TEAM_ENEMY or team == TEAM_ENEMY_MAJOR
	end

	function BoardUtils.makeTerrainBasedMatcher(pawn, pawnCheckType, exclTerrainCheckFn)
		return function(point, hash)
			if exclTerrainCheckFn(point) then
				return false
			end
			if pawnCheckType == "none" then
				return true
			end

			local otherPawn = Board:GetPawn(point)
			if otherPawn then
				if pawnCheckType == "any" then
					return false
				end
				-- Flying, jumping, and teleporting pawns can pass through any other pawn
				if BoardUtils.isPawnFlying(pawn) or pawn:IsJumper() or pawn:IsTeleporter() then
					return true
				end
				-- Block opposing team pawns as default (Road Runner exempt)
				if pawnCheckType == "default" then
					local moverTeam = pawn:GetTeam()
					local otherTeam = otherPawn:GetTeam()
					if BoardUtils.isAPlayerTeam(moverTeam) and BoardUtils.isAnEnemyTeam(otherTeam) or
							BoardUtils.isAnEnemyTeam(moverTeam) and BoardUtils.isAPlayerTeam(otherTeam) then
						return BoardUtils.canPassThroughEnemyPawns(pawn)
					end
				end
			end
			return true
		end
	end

	function BoardUtils.isLiquid(terrain)
		return terrain == TERRAIN_WATER or terrain == TERRAIN_LAVA or terrain == TERRAIN_ACID
	end

	-- Mountains/ice take HP damage from crack instead of becoming cracked terrain.
	function BoardUtils.isCrackHealthTerrain(loc)
		local terrain = Board:GetTerrain(loc)
		return terrain == TERRAIN_MOUNTAIN or terrain == TERRAIN_ICE
	end

	function BoardUtils.canCrack(loc)
		local terrain = Board:GetTerrain(loc)
		if not Board:IsValid(loc) or Board:IsBuilding(loc) or
				Board:IsPod(loc) or Board:IsItem(loc) or Board:IsCracked(loc) or
				BoardUtils.isLiquid(terrain) or terrain == TERRAIN_HOLE then
			return false
		end

		-- Mountains/ice take damage from crack instead of cracking so only affect undamaged ones
		if BoardUtils.isCrackHealthTerrain(loc) then
			return Board:GetHealth(loc) >= Board:GetMaxHealth(loc)
		end

		return true
	end

	-- Undo a crack or restore mountain/ice health
	function BoardUtils.undoCrack(loc)
		if BoardUtils.isCrackHealthTerrain(loc) then
			local maxHp = Board:GetMaxHealth(loc)
			Board:SetHealth(loc, maxHp, maxHp)
			return true
		end
		if Board:IsCracked(loc) then
			Board:SetCracked(loc, false)
			return true
		end
		return false
	end

	-- pawnCheckType "none", "default", "any"
	-- Normal move end space: respects CanMoveOnHoles/CanMoveOnWater/CanMoveOnBuildings/
	-- CanMoveOnMountains
	function BoardUtils.makeMoveLandableMatcher(pawn, pawnCheckType)
		return BoardUtils.makeTerrainBasedMatcher(pawn, pawnCheckType, function(point)
			local terrain = Board:GetTerrain(point)
			return (terrain == TERRAIN_HOLE and not BoardUtils.CanMoveOnHoles(pawn)) or
					(BoardUtils.isLiquid(terrain) and not BoardUtils.CanMoveOnWater(pawn)) or
					(terrain == TERRAIN_BUILDING and not BoardUtils.CanMoveOnBuildings(pawn)) or
					(terrain == TERRAIN_MOUNTAIN and not BoardUtils.CanMoveOnMountains(pawn))
		end)
	end

	-- pawnCheckType "none", "default", "any"
	-- Normal move path through spaces: respects CanMoveThroughHoles/CanMoveThroughWater/
	-- CanMoveThroughBuildings/CanMoveThroughMountains (which each respect the *CanMoveOn*
	-- versions)
	function BoardUtils.makeMovePassableMatcher(pawn, pawnCheckType)
		return BoardUtils.makeTerrainBasedMatcher(pawn, pawnCheckType, function(point)
			local terrain = Board:GetTerrain(point)
			return (terrain == TERRAIN_HOLE and not BoardUtils.CanMoveThroughHoles(pawn)) or
					(BoardUtils.isLiquid(terrain) and not BoardUtils.CanMoveThroughWater(pawn)) or
					(terrain == TERRAIN_BUILDING and not BoardUtils.CanMoveThroughBuildings(pawn)) or
					(terrain == TERRAIN_MOUNTAIN and not BoardUtils.CanMoveThroughMountains(pawn))
		end)
	end

	function BoardUtils.clearMoveCaches()
		BoardUtils.movePathCache = {}
		BoardUtils.reachableCache = {}
	end

	-- Cache key has many parts in case it modifies and is called multiple times in a build
	function BoardUtils.makeMoveCacheKey(pawnId, startHash, extraHash, passThroughMode)
		return pawnId .. ":" .. startHash .. ":" .. extraHash .. ":" .. (passThroughMode or "default")
	end

	function BoardUtils.hashesToPointList(hashes, asPointList)
		if asPointList == false then
			local path = {}
			for _, hash in ipairs(hashes) do
				local x, y = BoardUtils.unhashSpace(hash)
				table.insert(path, Point(x, y))
			end
			return path
		end
		local points = PointList()
		for _, hash in ipairs(hashes) do
			local x, y = BoardUtils.unhashSpace(hash)
			points:push_back(Point(x, y))
		end
		return points
	end

	function BoardUtils.pointListToHashes(pointList)
		local hashes = {}
		for idx = 1, pointList:size() do
			table.insert(hashes, BoardUtils.getSpaceHash(pointList:index(idx)))
		end
		return hashes
	end

	function BoardUtils.getReachableInRange(reachable, range, start, predicatePassable, predicateStoppable)
		-- dont include start in reachable
		local visited = {}
		visited[BoardUtils.getSpaceHash(start)] = true

		local queue = { start }
		local dist = { [BoardUtils.getSpaceHash(start)] = 0 }

		local boardSize = Board:GetSize()
		while #queue > 0 do
			local cur = table.remove(queue, 1)
			local curDist = dist[BoardUtils.getSpaceHash(cur)]

			if curDist < range then
				for idx = 0, 3 do
					local adj = cur + DIR_VECTORS[idx]

					if adj.x >= 0 and adj.x < boardSize.x and adj.y >= 0 and adj.y < boardSize.y then
						local adjHash = BoardUtils.getSpaceHash(adj)

						if not visited[adjHash] then
							if not predicatePassable or predicatePassable(adj, adjHash) then
								visited[adjHash] = true
								dist[adjHash] = curDist + 1
								if not predicateStoppable or predicateStoppable(adj, adjHash) then
									reachable:push_back(adj)
								end
								table.insert(queue, adj)
							end
						end
					end
				end
			end
		end
	end

	-- Cached wrapper around getReachableInRange using standard move matchers.
	function BoardUtils.getMoveReachableInRange(pawn, range, start, passThroughMode)
		passThroughMode = passThroughMode or "default"
		local cacheKey = BoardUtils.makeMoveCacheKey(
				pawn:GetId(),
				BoardUtils.getSpaceHash(start),
				range,
				passThroughMode)
		local cached = BoardUtils.reachableCache[cacheKey]
		if cached then
			return BoardUtils.hashesToPointList(cached, true)
		end

		local reachable = PointList()
		BoardUtils.getReachableInRange(reachable, range, start,
				BoardUtils.makeMovePassableMatcher(pawn, passThroughMode),
				BoardUtils.makeMoveLandableMatcher(pawn, "any"))
		BoardUtils.reachableCache[cacheKey] = BoardUtils.pointListToHashes(reachable)
		return BoardUtils.hashesToPointList(BoardUtils.reachableCache[cacheKey], true)
	end

	function BoardUtils.findBfsPath(p1, p2, predicatePassable, predicateStoppable, asPointList)
		local boardSize = Board:GetSize()
		local queue = {p1}
		local head = 1

		local cameFrom = {}
		cameFrom[BoardUtils.getSpaceHash(p1)] = false

		while queue[head] do
			local cur = queue[head]
			head = head + 1

			if cur == p2 then
				-- Convert to points list
				local path = {}
				local k = BoardUtils.getSpaceHash(cur)

				while k do
					local x, y = BoardUtils.unhashSpace(k)
					table.insert(path, 1, Point(x, y))
					k = cameFrom[k]
				end
				if asPointList then
					local pointsPath = PointList()
					for _, point in ipairs(path) do
						pointsPath:push_back(point)
					end
					return pointsPath
				end
				return path
			end

			for idx = 0, 3 do
				local adj = cur + DIR_VECTORS[idx]

				if adj.x >= 0 and adj.x < boardSize.x and adj.y >= 0 and adj.y < boardSize.y then
					local h = BoardUtils.getSpaceHash(adj)
					if cameFrom[h] == nil then
						-- Same rules as getReachableInRange: passable for traversal,
						-- and destination must also be landable.
						local canTraverse = not predicatePassable or predicatePassable(adj, h)
						if adj == p2 then
							canTraverse = canTraverse
									and (not predicateStoppable or predicateStoppable(adj, h))
						end
						if canTraverse then
							cameFrom[h] = BoardUtils.getSpaceHash(cur)
							table.insert(queue, adj)
						end
					end
				end
			end
		end
		return nil
	end

	-- BFS move path using the same passable/landable matchers as getReachableInRange.
	function BoardUtils.findMovePath(pawn, p1, p2, passThroughMode, asPointList)
		passThroughMode = passThroughMode or "default"
		local cacheKey = BoardUtils.makeMoveCacheKey(
				pawn:GetId(),
				BoardUtils.getSpaceHash(p1),
				BoardUtils.getSpaceHash(p2),
				passThroughMode)
		local cached = BoardUtils.movePathCache[cacheKey]
		if cached ~= nil then
			if cached == BoardUtils.NO_PATH then
				return nil
			end
			return BoardUtils.hashesToPointList(cached, asPointList)
		end

		local path = BoardUtils.findBfsPath(p1, p2,
				BoardUtils.makeMovePassableMatcher(pawn, passThroughMode),
				BoardUtils.makeMoveLandableMatcher(pawn, "any"),
				true)
		if path then
			BoardUtils.movePathCache[cacheKey] = BoardUtils.pointListToHashes(path)
		else
			BoardUtils.movePathCache[cacheKey] = BoardUtils.NO_PATH
		end
		if BoardUtils.movePathCache[cacheKey] == BoardUtils.NO_PATH then
			return nil
		end
		return BoardUtils.hashesToPointList(BoardUtils.movePathCache[cacheKey], asPointList)
	end

	function BoardUtils.getSpaceHash(spaceOrX, y)
		local pX = spaceOrX
		local pY = y
		if not y then
			pX = spaceOrX.x
			pY = spaceOrX.y
		end
		return pY * 10 + pX
	end

	function BoardUtils.unhashSpace(hash)
		return hash % 10, math.floor(hash / 10)
	end

	function BoardUtils.getManhattanDistance(p1, p2)
		return math.abs(p1.x - p2.x) + math.abs(p1.y - p2.y)
	end

	-- Append point to list if valid and not already in seenSet
	function BoardUtils.pushUniquePoint(pointsList, seenSet, point)
		if not Board:IsValid(point) then
			return false
		end
		local hash = BoardUtils.getSpaceHash(point)
		if seenSet[hash] then
			return false
		end
		seenSet[hash] = true
		pointsList:push_back(point)
		return true
	end

	-- 90 degree forward cone - main axis plus widening perpendicular offsets each step
	function BoardUtils.addForwardConeToList(pointsList, seenSet, origin, direction, startRadius, minRange, maxRange)
		local basePoint = origin + DIR_VECTORS[direction]
		local currRadius = startRadius or 1

		local leftDir = (direction + 1) % 4
		local rightDir = (direction + 3) % 4

		local leftVec = DIR_VECTORS[leftDir]
		local rightVec = DIR_VECTORS[rightDir]

		while Board:IsValid(basePoint) do
			local baseDistance = BoardUtils.getManhattanDistance(origin, basePoint)
			if baseDistance > maxRange then
				-- Stop if we've exceeded max range even on the main axis as this will be the "furthest" point
				-- in our algorithm
				break
			elseif baseDistance >= minRange then
				-- Otherwise add this point as long as its in range
				BoardUtils.pushUniquePoint(pointsList, seenSet, basePoint)
			end

			-- Go out both directions and add points as long as they are in range
			for i = 1, currRadius do
				local leftTarget = basePoint + leftVec * i
				local rightTarget = basePoint + rightVec * i
				local leftDistance = BoardUtils.getManhattanDistance(origin, leftTarget)
				local rightDistance = BoardUtils.getManhattanDistance(origin, rightTarget)

				-- Will add if its valid and unique and in range
				if leftDistance >= minRange and leftDistance <= maxRange then
					BoardUtils.pushUniquePoint(pointsList, seenSet, leftTarget)
				end
				if rightDistance >= minRange and rightDistance <= maxRange then
					BoardUtils.pushUniquePoint(pointsList, seenSet, rightTarget)
				end
			end

			-- Gradually widen each step
			basePoint = basePoint + DIR_VECTORS[direction]
			currRadius = currRadius + 1
		end
	end

	-- Check if any adjacent point matches the given matcher function
	-- matcher(point) should return true if the point matches the desired condition
	function BoardUtils.isAdjacent(loc, matcher)
		for dir = DIR_START, DIR_END do
			local adjacentLoc = loc + DIR_VECTORS[dir]
			if Board:IsValid(adjacentLoc) and matcher(adjacentLoc) then
				return true
			end
		end
		return false
	end

	-- Get all adjacent points that match the given matcher function
	-- matcher(point) should return true if the point matches the desired condition
	-- Returns a table of Points
	function BoardUtils.getAdjacent(loc, matcher)
		local adjacent = {}
		for dir = DIR_START, DIR_END do
			local adjacentLoc = loc + DIR_VECTORS[dir]
			if Board:IsValid(adjacentLoc) and matcher(adjacentLoc) then
				table.insert(adjacent, adjacentLoc)
			end
		end
		return adjacent
	end

	function BoardUtils.weaponIdStartsWith(weaponId, prefix)
		if type(weaponId) == "table" then
			weaponId = weaponId.__Id
		end
		return weaponId ~= nil and string.sub(weaponId, 1, string.len(prefix)) == prefix
	end

	function BoardUtils.findWeaponIndex(pawn, baseWeaponId)
		if not pawn or not baseWeaponId then
			return nil
		end
		for i = pawn:GetWeaponCount(), 1, -1 do
			local weaponType = pawn:GetWeaponBaseType(i)
			if BoardUtils.weaponIdStartsWith(weaponType, baseWeaponId) then
				return i
			end
		end
		return nil
	end

	function BoardUtils.removeWeaponFromPawn(pawnId, baseWeaponId)
		local pawn =  Game:GetPawn(pawnId) or Board:GetPawn(pawnId)
		if not pawn then
			LOGF("[BoardUtils] removeWeaponFromPawn: could not find pawn %s", tostring(pawnId))
			return
		end
		local index = BoardUtils.findWeaponIndex(pawn, baseWeaponId)
		if index then
			pawn:RemoveWeapon(index)
		else
			LOGF("[BoardUtils] removeWeaponFromPawn: %s not equipped on pawn %s", tostring(baseWeaponId), tostring(pawnId))
		end
	end

	if memhack then
		function BoardUtils.reactivatePawnFreeAction(pawnId)
			local pawn = Game:GetPawn(pawnId) or Board:GetPawn(pawnId)
			if not pawn then
				LOGF("[BoardUtils] reactivatePawnFreeAction: could not find pawn %s", tostring(pawnId))
				return
			end
			if pawn:IsDead() then
				LOGF("[BoardUtils] reactivatePawnFreeAction: pawn %s is dead", tostring(pawnId))
				return
			end
			pawn:SetActive(true)
			Game:SetSelectedPawn(pawn)
		end
	end

	function BoardUtils.aliveBuildingPointList(includeUnpowered)
		includeUnpowered = includeUnpowered or false
		local ret = PointList()
		local boardSize = Board:GetSize()
		for x = 0, boardSize.x - 1 do
			for y = 0, boardSize.y - 1 do
				local tile = Point(x, y)
				if Board:IsBuilding(tile) and Board:GetHealth(tile) > 0 and
						(includeUnpowered or Board:IsPowered(tile)) then
					ret:push_back(tile)
				end
			end
		end
		return ret
	end

	-- Last Acted Pawn Tracking
	-- Tracks the last pawn that performed an action for use by skills that need to reference it
	BoardUtils.lastActed = nil

	function BoardUtils.setLastActed(pawn)
		BoardUtils.lastActed = pawn
	end

	function BoardUtils.unsetLastActed()
		BoardUtils.lastActed = nil
	end

	local function startsWith(str, prefix)
		return string.sub(str, 1, #prefix) == prefix
	end

	-- Custom tiles that are not cosmetic ground overlays. Spawn logic treats
	-- these as unsafe. Mirrors WorldBuilders Shift's unallowed terrain swaps,
	-- plus mission tiles such as train rails.
	BoardUtils.UNSAFE_CUSTOM_TILE_PREFIXES = {
		-- Vanilla missions
		"ground_rail",          -- train / armored train tracks
		"square_missilesilo",   -- satellite silos
		"supervolcano",         -- final island volcano
		"tele_",                -- teleporter pads
		"conveyor",             -- conveyor belts
		-- Into the Wild
		"lmn_ground_geyser",
		"lmn_ground_volcanic_vent",
		-- Nautilus
		"ground_buried_s",
		"ground_buried_f",
		"ground_mineral",
		-- Far Line
		"tosx_whirlpool",
		"tosx_vent_",
		-- Vertex
		"tosx_evacsite",
	}

	function BoardUtils.isUnallowedCustomTerrain(customTile)
		if customTile == nil or customTile == "" then
			return false
		end
		for _, prefix in ipairs(BoardUtils.UNSAFE_CUSTOM_TILE_PREFIXES) do
			if startsWith(customTile, prefix) then
				return true
			end
		end
		return false
	end

	function BoardUtils.isSafeCustomTile(point)
		if not Board:IsValid(point) then
			return false
		end
		return not BoardUtils.isUnallowedCustomTerrain(Board:GetCustomTile(point))
	end

	function BoardUtils.addCancelEffect(p, effect, isDamaging)
		local smoked = Board:IsSmoke(p)
		if not smoked then
			local fireType = Board:GetFireType(p)
			local pawn = Board:GetPawn(p)
			local pawnFire = pawn and pawn:IsFire() or false
			local isSand = Board:GetTerrain(p) == TERRAIN_SAND

			effect:AddScript([[Board:SetSmoke(]]..p:GetString()..[[, true, false)]])

			local damage = SpaceDamage(p, DAMAGE_ZERO)
			damage.bHide = true
			-- Needs a frame to cancel attack but not to cancel web interestingly
			damage.fDelay = 0.00017 --force a one frame delay on the board
			effect:AddDamage(damage)

			-- Handle fire
			if fireType ~= FIRE_TYPE_NONE then
				if fireType == FIRE_TYPE_FOREST_FIRE then
					effect:AddScript([[Board:SetTerrain(]]..p:GetString()..[[, TERRAIN_FOREST)]])
				end
				effect:AddScript([[Board:SetFire(]]..p:GetString()..[[, true)]])
			end
			if pawnFire then
				effect:AddScript([[Board:GetPawn(]] .. pawn:GetId() .. [[):SetFire(true)]])
			end

			-- Check to restore smoke/sand
			if not (isSand and isDamaging == true) then
				-- Its not sand or not damaging, we remove smoke
				effect:AddScript([[Board:SetSmoke(]]..p:GetString()..[[, false, false)]])
			end
			if isSand and isDamaging ~= true then
				-- Sand but not damaging - preserve sand
				local resand = SpaceDamage(p, DAMAGE_ZERO)
				resand.iTerrain = TERRAIN_SAND
				effect:AddDamage(resand)
			end
			-- otherwise its sand and damaging so we leave the smoke
		end
	end

	function BoardUtils.isSafeSpawnTile(point, pathing)
		if not Board:IsValid(point) then
			return false
		end
		if Board:IsPawnSpace(point) then
			return false
		end
		if Board:IsItem(point) then
			return false
		end
		if not BoardUtils.isSafeCustomTile(point) then
			return false
		end
		if pathing and Board:IsBlocked(point, pathing) then
			return false
		end
		-- Some of these may be redundant
		if not Board:IsSafe(point) then
			return false
		end
		if Board:IsDangerous(point) then
			return false
		end
		if Board:IsDangerousItem(point) then
			return false
		end
		if Board:IsSpawning(point) then
			return false
		end
		if Board:IsEnvironmentDanger(point) then
			return false
		end
		if Board:IsFire(point) then
			return false
		end
		if Board:IsAcid(point) then
			return false
		end
		return true
	end

	function BoardUtils.pickRandomSafeSpawnTile(pathing, randSalt)
		local choices = BoardUtils.getSafeSpawnTiles(pathing)
		if #choices == 0 then
			return nil
		end
		if randSalt ~= nil then
			local index = PredictableRandom:getNextValue(
				"BoardUtils.pickRandomSafeSpawnTile", 1, #choices, randSalt)
			return choices[index]
		end
		return choices[math.random(#choices)]
	end

	function BoardUtils.getSafeSpawnTiles(pathing)
		local candidates = {}
		local boardSize = Board:GetSize()

		for x = 0, boardSize.x - 1 do
			for y = 0, boardSize.y - 1 do
				local point = Point(x, y)
				if BoardUtils.isSafeSpawnTile(point, pathing) then
					table.insert(candidates, point)
				end
			end
		end

		return candidates
	end

	function BoardUtils:finalizeInit()
		modapiext.events.onPawnUndoMove:subscribe(function(mission, pawn, undonePosition)
			BoardUtils.clearHijackedPath()
			BoardUtils.clearMoveCaches()
		end)

		modapiext.events.onPawnPositionChanged:subscribe(function()
			BoardUtils.clearHijackedPath()
			BoardUtils.clearMoveCaches()
		end)

		modApi.events.onMissionStart:subscribe(function()
			BoardUtils.clearMoveCaches()
		end)

		modApi.events.onMissionEnd:subscribe(function()
			BoardUtils.clearMoveCaches()
		end)

		-- Setup last acted pawn tracking
		modapiext.events.onSkillStart:subscribe(function(mission, pawn) BoardUtils.setLastActed(pawn) end)
		modapiext.events.onFinalEffectStart:subscribe(function(mission, pawn) BoardUtils.setLastActed(pawn) end)
		modapiext.events.onQueuedSkillStart:subscribe(function(mission, pawn) BoardUtils.setLastActed(pawn) end)
		modapiext.events.onQueuedFinalEffectStart:subscribe(function(mission, pawn) BoardUtils.setLastActed(pawn) end)
		modApi.events.onSaveGame:subscribe(function() BoardUtils.unsetLastActed() end)
	end
else
	LOG("BoardUtils: Skipping version " .. VERSION .. " (already have " .. BoardUtils.version .. ")")
end

local function onModsInitialized()
	if VERSION < BoardUtils.version then
		return
	end

	if BoardUtils.initialized then
		return
	end

	BoardUtils:finalizeInit()
	BoardUtils.initialized = true
end

modApi:addModsInitializedHook(onModsInitialized)

return BoardUtils

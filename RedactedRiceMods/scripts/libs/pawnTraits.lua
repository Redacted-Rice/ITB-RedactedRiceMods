--[[
PawnTraits - Dynamically modify pawn traits (e.g. armored) by run time copying pawn types 
with overrides. Changes the underlying pawn type.

Wiki: https://github.com/Redacted-Rice/ITB-RedactedRiceMods/wiki/%5BLib%5D-PawnTraits

Author: Das Keifer of Redacted Rice
Discord Server: https://discord.gg/CNjTVrpN4v
]]

local VERSION = "1.0.0"
local TRAIT_MARKER = "_Rr_Pt_"

local function logDebug(...)
	if PawnTraits and PawnTraits.DEBUG then
		LOG("PawnTraits: " .. string.format(...))
	end
end

local isNewestVersion = false
	or PawnTraits == nil
	or modApi:isVersionAbove(VERSION, PawnTraits.version)

if isNewestVersion then
	LOG("PawnTraits: Loading version " .. VERSION .. " (previous: "
			.. tostring(PawnTraits and PawnTraits.version or "none") .. ")")

	PawnTraits = PawnTraits or {}
	PawnTraits.version = VERSION
	PawnTraits.DEBUG = true
	-- overrides[pawnId][traitKey] == true
	PawnTraits.overrides = {}

	function PawnTraits._pawnHasTraitOverride(pawnId, traitKey)
		local byTrait = PawnTraits.overrides[pawnId]
		return byTrait ~= nil and byTrait[traitKey] == true
	end

	function PawnTraits._pawnHasAnyOverride(pawnId)
		local byTrait = PawnTraits.overrides[pawnId]
		return byTrait ~= nil and next(byTrait) ~= nil
	end

	function PawnTraits._setPawnTraitOverride(pawn, traitKey, active)
		local pawnId = pawn:GetId()
		if active then
			if PawnTraits.overrides[pawnId] == nil then
				PawnTraits.overrides[pawnId] = {}
			end
			PawnTraits.overrides[pawnId][traitKey] = true
		elseif PawnTraits.overrides[pawnId] then
			PawnTraits.overrides[pawnId][traitKey] = nil
		end
	end

	function PawnTraits._getVariantType(baseType, traits)
		local keys = {}
		for key, value in pairs(traits or {}) do
			if value == true then
				keys[#keys + 1] = key
			end
		end
		table.sort(keys)
		if #keys == 0 then
			return baseType
		end
		return baseType .. TRAIT_MARKER .. table.concat(keys, "_")
	end

	function PawnTraits._defineVariantTypeInG(baseType, variantType, traits, forceOverwrite)
		if type(baseType) ~= "string" or baseType == ""
			or type(variantType) ~= "string" or variantType == ""
			or _G[baseType] == nil then
			return baseType
		end

		local existing = _G[variantType]
		if existing ~= nil and not forceOverwrite then
			logDebug("Reused existing pawn type %s", variantType)
			return variantType
		end

		_G[variantType] = _G[baseType]:new(traits or {})
		if existing ~= nil and forceOverwrite then
			logDebug("overwrote existing pawn type %s", variantType)
		else
			logDebug("Created pawn type %s from %s", variantType, baseType)
		end
		return variantType
	end

	function PawnTraits._getAndEnsureVariantType(baseType, traits)
		local variantType = PawnTraits._getVariantType(baseType, traits)
		if variantType == baseType then
			return baseType
		end
		return PawnTraits._defineVariantTypeInG(baseType, variantType, traits, false)
	end

	function PawnTraits._resolveBaseType(pawnType)
		if type(pawnType) ~= "string" then
			return pawnType
		end
		local idx = pawnType:find(TRAIT_MARKER, 1, true)
		if idx then
			return pawnType:sub(1, idx - 1)
		end
		return pawnType
	end

	function PawnTraits._traitKeysFromVariantType(pawnType)
		if type(pawnType) ~= "string" then
			return nil
		end
		local markerStart = pawnType:find(TRAIT_MARKER, 1, true)
		if not markerStart then
			return nil
		end
		local suffix = pawnType:sub(markerStart + #TRAIT_MARKER)
		if suffix == "" then
			return nil
		end
		local traits = {}
		for key in suffix:gmatch("[^_]+") do
			traits[key] = true
		end
		return traits
	end

	function PawnTraits._ensureVariantTypeInGFromSavePawnType(pawnType)
		if type(pawnType) ~= "string" or pawnType == "" then
			return false
		end
		if not pawnType:find(TRAIT_MARKER, 1, true) then
			return false
		end
		local traits = PawnTraits._traitKeysFromVariantType(pawnType)
		if traits == nil then
			logDebug("saveVariants: could not parse traits from %s", pawnType)
			return false
		end
		local baseType = PawnTraits._resolveBaseType(pawnType)
		if _G[baseType] == nil then
			logDebug("saveVariants: base type %s missing for %s", baseType, pawnType)
			return false
		end
		logDebug("saveVariants: ensure from save %s", pawnType)
		PawnTraits._defineVariantTypeInG(baseType, pawnType, traits, true)
		return true
	end

	function PawnTraits._ensureVariantTypesInGFromSaveSource(sourceLabel, sourceTable)
		if not sourceTable then
			return 0
		end
		local variantCount = 0
		for k, v in pairs(sourceTable) do
			if type(v) == "table" and modApi:stringStartsWith(k, "pawn") and type(v.type) == "string" then
				if PawnTraits._ensureVariantTypeInGFromSavePawnType(v.type) then
					variantCount = variantCount + 1
				end
			end
		end
		if variantCount > 0 then
			logDebug("saveVariants: %s ensured %d variant type(s)", tostring(sourceLabel), variantCount)
		end
		return variantCount
	end

	-- RegionData only so we can add before the game loads the save. If we
	-- wait, its too late
	function PawnTraits._regionFromRegionData(regionData)
		if not regionData or not regionData.iBattleRegion then
			return nil
		end
		if regionData.iBattleRegion == 20 then
			return regionData.final_region
		end
		return regionData["region" .. regionData.iBattleRegion]
	end

	-- ReadSaveData to get the save game data before vanilla loads it as it will
	-- automatically create and use a placeholder pawn before we can set it
	function PawnTraits.ensureVariantTypesFromSave()
		logDebug("saveVariants: rebuild from save (onModsLoaded)")
		if type(ReadSaveData) ~= "function" or Settings == nil then
			logDebug("saveVariants: ReadSaveData or Settings unavailable")
			return
		end
		local ok, saveEnv = pcall(function()
			return ReadSaveData(Settings)
		end)
		if not ok or type(saveEnv) ~= "table" then
			logDebug("saveVariants: save read failed (%s)", tostring(saveEnv))
			return
		end

		-- Handle the squad data and map data in case pawns in the mission also use
		-- overrides. Otherwise use the squad data
		local region = PawnTraits._regionFromRegionData(saveEnv.RegionData)
		if region and region.player and region.player.map_data then
			local total = PawnTraits._ensureVariantTypesInGFromSaveSource("map_data", region.player.map_data)
			logDebug("saveVariants: finished (%d variant type(s) from map_data)", total)
		else
			local total = PawnTraits._ensureVariantTypesInGFromSaveSource("SquadData", saveEnv.SquadData)
			logDebug("saveVariants: finished (%d variant type(s) from SquadData)", total)
		end
	end

	function PawnTraits._syncPawnType(pawn)
		if not pawn then
			return
		end
		local pawnId = pawn:GetId()
		local currentType = pawn:GetType()
		local baseType = PawnTraits._resolveBaseType(currentType)
		if not PawnTraits._pawnHasAnyOverride(pawnId) then
			if currentType ~= baseType and _G[baseType] then
				pawn:SetType(baseType)
				logDebug("Restored pawn %d to base type %s", pawnId, baseType)
			else
				logDebug("No type change needed for pawn %d currentType=%s (base type)", pawnId, currentType)
			end
			return
		end
		local pawnOverrides = PawnTraits.overrides[pawnId]
		local newType = PawnTraits._getAndEnsureVariantType(baseType, pawnOverrides)
		if newType and currentType ~= newType then
			pawn:SetType(newType)
			logDebug("Set pawn %d type to %s", pawnId, newType)
		else
			logDebug("No type change needed for pawn %d currentType=%s (variant type)", pawnId, currentType)
		end
	end

	function PawnTraits.hasTrait(pawn, traitKey)
		if not pawn or type(traitKey) ~= "string" then
			return false
		end
		return PawnTraits._pawnHasTraitOverride(pawn:GetId(), traitKey)
	end

	function PawnTraits.setTrait(pawn, traitKey, active)
		if not pawn or type(traitKey) ~= "string" then
			return
		end
		PawnTraits._setPawnTraitOverride(pawn, traitKey, active)
		PawnTraits._syncPawnType(pawn)
	end

	function PawnTraits:finalizeInit()
		-- We need to do it on loading so we can add it before vanilla starts
		-- loading the game. Otherwise its too late and the game will have already
		-- create the pawn with a placeholder type
		modApi.events.onModsLoaded:subscribe(function()
			PawnTraits.ensureVariantTypesFromSave()
		end)
	end
else
	LOG("PawnTraits: Skipping version " .. VERSION .. " (previous: "
			.. PawnTraits.version .. ")")
end

local function onModsInitialized()
	if VERSION < PawnTraits.version then
		return
	end

	if PawnTraits.initialized then
		return
	end

	PawnTraits:finalizeInit()
	PawnTraits.initialized = true
	logDebug("Finalized version %s", VERSION)
end

modApi:addModsInitializedHook(onModsInitialized)

return PawnTraits
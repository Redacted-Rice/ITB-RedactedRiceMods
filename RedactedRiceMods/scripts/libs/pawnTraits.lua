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

	function PawnTraits._getAndEnsureVariantType(baseType, traits)
		if type(baseType) ~= "string" or baseType == "" or _G[baseType] == nil then
			return baseType
		end

		local keys = {}
		for key, value in pairs(traits) do
			if value == true then
				keys[#keys + 1] = key
			end
		end
		table.sort(keys)
		if #keys == 0 then
			return baseType
		end

		local variantType = baseType .. TRAIT_MARKER .. table.concat(keys, "_")
		if _G[variantType] == nil then
			_G[variantType] = _G[baseType]:new(traits or {})
			logDebug("Created pawn type %s from %s", variantType, baseType)
		else
			logDebug("Reused existing pawn type %s", variantType)
		end
		return variantType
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

	function PawnTraits._syncPawnType(pawn)
		if not pawn then
			return
		end
		local pawnId = pawn:GetId()
		local currentType = pawn:GetType()
		local pawnOverrides = PawnTraits.overrides[pawnId]
		local baseType = PawnTraits._resolveBaseType(currentType)
		local newType = PawnTraits._getAndEnsureVariantType(baseType, pawnOverrides)
		if newType and currentType ~= newType then
			pawn:SetType(newType)
			logDebug("Set pawn %d type to %s", pawnId, newType)
		else
			logDebug("No type change needed for pawn %d currentType=%s", pawnId, currentType)
		end
	end

	function PawnTraits.hasTrait(pawn, traitKey)
		if not pawn or type(traitKey) ~= "string" then
			return false
		end
		if PawnTraits._pawnHasTraitOverride(pawn:GetId(), traitKey) then
			return true
		end
		local typeTable = _G[pawn:GetType()]
		return typeTable ~= nil and typeTable[traitKey] == true
	end

	function PawnTraits.setTrait(pawn, traitKey, active)
		if not pawn or type(traitKey) ~= "string" then
			return
		end
		PawnTraits._setPawnTraitOverride(pawn, traitKey, active)
		PawnTraits._syncPawnType(pawn)
	end
else
	LOG("PawnTraits: Skipping version " .. VERSION .. " (previous: "
			.. PawnTraits.version .. ")")
end

return PawnTraits
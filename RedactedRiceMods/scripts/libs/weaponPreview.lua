
local VERSION = "4.2.1"
----------------------------------------------------------------------
-- Weapon Preview - code library
--
-- Wiki: https://github.com/Redacted-Rice/ITB-RedactedRiceMods/wiki/%5BLib%5D-WeaponPreview
--
-- by Lemonymous
-- Enhanced by Das Keifer to allow usage in skill build events and
-- for two click weapon support
----------------------------------------------------------------------
--  A library for
--   - enhancing preview of weapons/move/repair skills with
--      - damage marks
--      - colored tiles
--      - tile descriptions
--      - tile images
--      - animations
--      - emitters
--
--  The following methods are meant to be used in either GetTargetArea
--  or GetSkillEffect, whichever makes the most sense.
--  GetTargetArea can display marks as soon as a weapon is selected.
--  GetSkillEffect can display marks only after a tile is highlighted,
--  and should be used if mark is dependent of target location.
--
--  methods:
--      :AddAnimation(point, animation, delay, groupId, description, alwaysShow)
--      :AddColor(point, gl_color, duration, alwaysShow)
--      :AddDamage(spaceDamage, duration, alwaysShow)
--      :AddDelay(duration)
--      :AddDesc(point, desc, flag, duration, alwaysShow)
--      :AddEmitter(point, emitter, duration, alwaysShow)
--      :AddFlashing(point, flag, duration, alwaysShow)
--      :AddImage(point, path, gl_color, duration, alwaysShow)
--      :AddSimpleColor(point, gl_color, duration, alwaysShow)
--      :ClearMarks()
--      :SetLooping(flag)
--
--  Queued marks are stored by attacker pawn id. They fully display while
--  hovering that attacker, or while hovering any tile that has one of that
--  attack's marks (e.g. the attack target). alwaysShow (optional bool on mark
--  methods above): if true, that queued mark stays visible without hover
--  (default false).
--
--  The following methods can be used at any time to gain information
--  about what is being currently previewed.
--
--      :GetQueuedSkillEffectMarker()
--      :GetSkillEffectMarker()
--      :GetTargetAreaMarker()
--      :IsQueuedSkillEffectMarker()
--      :IsSkillEffectMarker()
--      :IsTargetAreaMarker()
--
--  The following methods will reset the animation timer for the various
--  markers.
--
--      :ResetQueuedSkillEffectTimer()
--      :ResetSkillEffectTimer()
--      :ResetTargetAreaTimer()
--
--  The following events can be subscribed to in order to be informed
--  when the preview state changes. Note that these events will be
--  dispatched for all weapons, even if they have no custom preview
--  marks added with this library.
--
--      :events.onTargetAreaShown()
--      :events.onTargetAreaHidden()
--      :events.onSecondTargetAreaShown()
--      :events.onSecondTargetAreaHidden()
--      :events.onSkillEffectShown()
--      :events.onSkillEffectHidden()
--      :events.onFinalEffectShown()
--      :events.onFinalEffectHidden()
--      :events.onQueuedSkillEffectShown()
--      :events.onQueuedSkillEffectHidden()
--
--  If tooltips is enabled, tooltips will be shown for the highlighted
--  tile when you hold H. If attacking with a pawn, G will show the
--  attacking pawn's tooltip.
--
----------------------------------------------------------------------

local WP_DEBUG = false
local wpLogLast = nil
local function wpDebugLog(fmt, ...)
	if not WP_DEBUG then
		return
	end
	local msg = string.format(fmt, ...)
	-- Skip duplicate logs for hot loops (i.e. on hover logs)
	if msg == wpLogLast then
		return
	end
	wpLogLast = msg
	LOG("[WP] " .. msg)
end


if Assert.TypeGLColor == nil then
	local function traceback()
		return Assert.Traceback and debug.traceback("\n", 3) or ""
	end

	function Assert.TypeGLColor(arg, msg)
		msg = (msg and msg .. ": ") or ""
		msg = msg .. string.format("Expected GL_Color, but was %s%s", tostring(type(arg)), traceback())
		assert(
			type(arg) == "userdata" and
			type(arg.r) == "number" and
			type(arg.g) == "number" and
			type(arg.b) == "number" and
			type(arg.a) == "number", msg
		)
	end
end

local OUT_OF_BOUNDS = Point(-1, -1)
local PREFIX = "_weapon_preview_%s_"
local PREFIX_ANIM = string.format(PREFIX, "1")
local PREFIX_EMITTER = string.format(PREFIX, "emitter")

local STATE_NONE = 0
local STATE_SKILL_EFFECT = 1
local STATE_TARGET_AREA = 2
local STATE_QUEUED_SKILL = 3
local STATE_SECOND_TARGET_AREA = 4
local STATE_FINAL_EFFECT = 5
local STATE_QUEUED_FINAL_EFFECT = 6

local NULL_PAWNID = -1
local NULL_WEAPON = ""
local NULL_WEAPID = -1
local INT_MAX = 2147483647

-- Repair is always armed as Skill_Repair, but GetSkillEffect may run on
-- Skill_Repair_Punch/Power or a ReplaceRepair weapon. Treat those as the same
-- preview so More+ / custom repair effect icons can display.
local function isRepairSkillId(skillId)
	return skillId == "Skill_Repair"
		or skillId == "Skill_Repair_Orig"
		or (type(skillId) == "string" and skillId:sub(1, 13) == "Skill_Repair_")
end

local function getReplaceRepairWeaponId(pawn)
	if ReplaceRepair == nil or pawn == nil or ReplaceRepair.repairSkills == nil then
		return nil
	end
	for _, repairSkill in ipairs(ReplaceRepair.repairSkills) do
		if repairSkill:isActive(pawn) then
			return repairSkill.weapon or repairSkill.Weapon
		end
	end
	return nil
end

local function matchesWeapon(skillId, armedWeapon, pawn)
	if skillId == armedWeapon then
		return true
	end
	if armedWeapon ~= "Skill_Repair" then
		return false
	end
	if isRepairSkillId(skillId) then
		return true
	end
	local replaceWeapon = getReplaceRepairWeaponId(pawn)
	return replaceWeapon ~= nil and skillId == replaceWeapon
end

-- Tooltip key configuration
local TOOLTIP_KEY = SDLKeycodes.h
local TOOLTIP_KEY_TEXT = "H"
-- Tooltip key config for selected pawn
local SHOW_SELECTED_ICONS_KEY = SDLKeycodes.g
local SHOW_SELECTED_ICONS_KEY_TEXT = "G"

-- Group consolidation support
local DEFAULT_MULTI_ICON = nil  -- Will be initialized during finalizeInit
local DEFAULT_MULTI_ICON_MARK_DATA = nil  -- Will be initialized after createAnim is available
local groupRegistry = {}  -- Maps groupId -> {offset = Point, multiIcon = string, multiIconMarkData = {duration, delay, loop}, groupMultiIconKey = string}
local animationDescriptions = {}  -- Maps anim name -> description string

-- Track state for tooltip key display
local isTooltipKeyHeld = false
local lastTooltipKeyState = false
local isShowSelectedIconsKeyHeld = false
local lastShowSelectedKeyState = false
local lastTipLoc = nil

-- TutorialTips library
local tutorialTips

local Marker = Class.new()
local selfMetatable = setmetatable({}, Marker)
selfMetatable.__index = Marker
selfMetatable.__call = function()
	error("attempted to call an instance\n", 2)
end
selfMetatable.__eq = function(a, b)
	return
		a.pawnId == b.pawnId and
		a.weapon == b.weapon and
		a.weapId == b.weapId
end

local Marker_mt = getmetatable(Marker)
function Marker_mt:__call(...)
	local newInstance = setmetatable({}, selfMetatable)
	newInstance:new(...)
	return newInstance
end

function Marker:new()
	self:clear()
end

function Marker:unpack()
	return self.pawnId, self.weapon, self.weapId
end

function Marker:clear()
	self.pawnId = NULL_PAWNID
	self.weapon = NULL_WEAPON
	self.weapId = NULL_WEAPID
	self.ticker = 0
end

function Marker:copy(other)
	if other then
		self.pawnId = other.pawnId
		self.weapon = other.weapon
		self.weapId = other.weapId
	else
		self:clear()
	end
end

function Marker:setArmed(pawn)
	if pawn then
		self.pawnId = pawn:GetId()
		self.weapon = pawn:GetArmedWeapon()
		self.weapId = pawn:GetArmedWeaponId()
	else
		self:clear()
	end
end

function Marker:setQueued(pawn)
	if pawn then
		self.pawnId = pawn:GetId()
		self.weapon = pawn:GetQueuedWeapon()
		self.weapId = pawn:GetQueuedWeaponId()
	else
		self:clear()
	end
end

function Marker:isActive()
	return self.weapId > NULL_WEAPID
end

function Marker:isInActive()
	return not self:isActive()
end

local actingMarker
local targetMarker
local secondTargetMarker
local effectMarker
local finalEffectMarker
local queuedMarker
local queuedFinalEffectMarker
local time_prev = 0

local getTargetAreaCallers = {}
local getSecondTargetAreaCallers = {}
local getSkillEffectCallers = {}
local getFinalEffectCallers = {}
local oldGetTargetAreas = {}
local oldGetSecondTargetAreas = {}
local oldGetSkillEffects = {}
local oldGetFinalEffects = {}
local oldGetTargetScores = {}
local armedTargetAreaTimer = 0
local armedSkillEffectTimer = 0
local queuedSkillEffectTimer = 0
local previewTargetArea = PointList()
local previewSecondTargetArea = PointList()
local previewState = STATE_NONE
local previewMarks = {}
local queuedPreviewMarks = {}
local events = {}
local isScoring = false

local function spaceEmitter(loc, emitter)
	local fx = SkillEffect()
	fx:AddEmitter(loc, emitter)
	return fx.effect:index(1)
end

local function createAnim(anim)
	local base = ANIMS[anim]

	-- chop up animation to single frame units.
	if not ANIMS[PREFIX_ANIM..anim] then
		local frames = base.Frames
		local lengths = base.Lengths

		if not frames then
			frames = {}
			for i = 1, base.NumFrames do
				frames[i] = i - 1
			end
		end

		if not lengths then
			lengths = {}
			for i = 1, #frames do
				lengths[i] = base.Time
			end
		end

		for i, frame in ipairs(frames) do
			local prefix = string.format(PREFIX, i)
			ANIMS[prefix..anim] = base:new{
				__NumFrames = #frames,
				__Lengths = lengths,
				Frames = { frame },
				Lengths = nil,
				Loop = false,
				Time = 0,
			}
		end
	end
end

local function sum(t)
	local result = 0
	for i = 1, #t do
		result = result + t[i]
	end
	return result
end

local function list_contains(list, value)
	for _, v in ipairs(list) do
		if v == value then
			return true
		end
	end
	return false
end

local function pointListContains(pointList, obj)
	if not pointList then return false end
	for i = 1, pointList:size() do
		if obj == pointList:index(i) then
			return true
		end
	end

	return false
end

local function isPreviewerUnavailable()
	return previewState == STATE_NONE or Board:IsTipImage() or isScoring
end

-- Get group data
local function getGroupData(groupId)
	return groupRegistry[groupId]
end

-- Get multi-icon for a group
local function getGroupMultiIcon(groupId)
	local groupData = groupRegistry[groupId]
	if groupData and groupData.multiIcon then
		return groupData.multiIcon
	end
	return DEFAULT_MULTI_ICON
end

local function addAnimation(self, p, anim, delay, groupId, description, alwaysShow)
	if isPreviewerUnavailable() then return end

	Assert.TypePoint(p, "Argument #1")
	Assert.Equals('string', type(anim), "Argument #2")
	Assert.NotEquals('nil', type(ANIMS[anim]), "Argument #2")
	Assert.Equals({'nil', 'string'}, type(groupId), "Argument #4 (groupId)")
	Assert.Equals({'nil', 'string'}, type(description), "Argument #5 (description)")
	Assert.Equals({'nil', 'boolean'}, type(alwaysShow), "Argument #6 (alwaysShow)")

	alwaysShow = alwaysShow == true

	-- Store the original animation name before any group modifications
	local originalAnimName = anim

	-- Global map is a fallback when only one tip is used per anim.
	-- Prefer per mark description so the same anim can tip differently by tile.
	if description then
		animationDescriptions[originalAnimName] = description
	end

	-- If groupId provided, apply group offset to the animation
	if groupId then
		local groupData = getGroupData(groupId)
		Assert.NotEquals('nil', type(groupData), "Group ID '"..tostring(groupId).."' not registered. Call RegisterGroup first.")
		if groupData.offset then
			-- base anims already asserted above
			local baseAnim = ANIMS[anim]
			-- Create a group specific variant with offset applied
			local groupAnimKey = anim .. "_group_" .. groupId
			if not ANIMS[groupAnimKey] then
				ANIMS[groupAnimKey] = baseAnim:new{
					PosX = groupData.offset.x,
					PosY = groupData.offset.y
				}
			end
			anim = groupAnimKey
		end
	end

	createAnim(anim)

	local base = ANIMS[anim]
	local duration = sum(ANIMS[PREFIX_ANIM..anim].__Lengths)

	if delay == ANIM_DELAY then
		delay = duration
	else
		delay = nil
	end

	-- Track grouped animations for consolidation on this marks list only
	if groupId then
		local marks = previewMarks[previewState]
		if not marks._pendingGroups then
			marks._pendingGroups = {}
		end
		if not marks._pendingGroups[groupId] then
			marks._pendingGroups[groupId] = {}
		end

		local locHash = p.x * 10 + p.y
		if not marks._pendingGroups[groupId][locHash] then
			marks._pendingGroups[groupId][locHash] = {
				loc = Point(p),
				anims = {}
			}
		end

		-- Add animation to array with its mark data, storing the original animation name
		table.insert(marks._pendingGroups[groupId][locHash].anims, {
			anim = anim,  -- Store the adjusted animation name with group offset
			duration = duration,
			delay = delay,
			loop = base.Loop,
			originalAnim = originalAnimName,  -- Store original anim name for description lookup
			description = description,
			alwaysShow = alwaysShow
		})

		-- Don't add grouped animations to marks yet - consolidation will handle it
		return
	end

	-- Normal (non-grouped) animations are added directly to marks
	table.insert(previewMarks[previewState], {
		fn = 'AddAnimation',
		anim = anim,
		data = {Point(p), anim, ANIM_NO_DELAY},
		duration = duration,
		delay = delay,
		loop = base.Loop,
		originalAnim = originalAnimName,  -- Store original anim name for description lookup
		description = description,
		alwaysShow = alwaysShow
	})
end

local function addColor(self, p, gl_color, duration, alwaysShow)
	if isPreviewerUnavailable() then return end

	Assert.TypePoint(p, "Argument #1")
	Assert.TypeGLColor(gl_color, "Argument #2")
	Assert.Equals({'nil', 'number'}, type(duration), "Argument #3")
	Assert.Equals({'nil', 'boolean'}, type(alwaysShow), "Argument #4 (alwaysShow)")

	table.insert(previewMarks[previewState], {
		fn = 'MarkSpaceColor',
		data = {Point(p), gl_color},
		duration = duration,
		alwaysShow = alwaysShow == true
	})
end

local function addDamage(self, d, duration, alwaysShow)
	if isPreviewerUnavailable() then return end

	Assert.Equals({'userdata', 'table'}, type(d), "Argument #1")
	Assert.Equals({'nil', 'number'}, type(duration), "Argument #2")
	Assert.Equals({'nil', 'boolean'}, type(alwaysShow), "Argument #3 (alwaysShow)")
	Assert.TypePoint(d.loc, "Argument #1 - Field 'loc'")

	table.insert(previewMarks[previewState], {
		fn = 'MarkSpaceDamage',
		data = {shallow_copy(d)},
		duration = duration,
		alwaysShow = alwaysShow == true
	})
end

local function addDelay(self, duration)
	if isPreviewerUnavailable() then return end

	Assert.Equals('number', type(duration), "Argument #1")

	table.insert(previewMarks[previewState], {
		delay = duration
	})
end

local function addDesc(self, p, desc, flag, duration, alwaysShow)
	if isPreviewerUnavailable() then return end

	Assert.TypePoint(p, "Argument #1")
	Assert.Equals('string', type(desc), "Argument #2")
	Assert.Equals({'nil', 'boolean'}, type(flag), "Argument #3")
	Assert.Equals({'nil', 'number'}, type(duration), "Argument #4")
	Assert.Equals({'nil', 'boolean'}, type(alwaysShow), "Argument #5 (alwaysShow)")

	flag = flag ~= false

	table.insert(previewMarks[previewState], {
		fn = 'MarkSpaceDesc',
		data = {Point(p), desc, flag},
		duration = duration,
		alwaysShow = alwaysShow == true
	})
end

local function addEmitter(self, p, emitter, duration, alwaysShow)
	if isPreviewerUnavailable() then return end

	Assert.TypePoint(p, "Argument #1")
	Assert.Equals('string', type(emitter), "Argument #2")
	Assert.NotEquals('nil', type(_G[emitter]), "Argument #2")
	Assert.Equals({'nil', 'number'}, type(duration), "Argument #3")
	Assert.Equals({'nil', 'boolean'}, type(alwaysShow), "Argument #4 (alwaysShow)")

	local base = _G[emitter]

	if not _G[PREFIX_EMITTER..emitter] then
		_G[PREFIX_EMITTER..emitter] = base:new{
			birth_rate = base.birth_rate / 4,
			burst_count = base.burst_count / 4
		}
	end

	table.insert(previewMarks[previewState], {
		fn = 'DamageSpace',
		loc = Point(p),
		emitter = emitter,
		data = {},
		duration = duration,
		alwaysShow = alwaysShow == true
	})
end

local function addFlashing(self, p, flag, duration, alwaysShow)
	if isPreviewerUnavailable() then return end

	Assert.TypePoint(p, "Argument #1")
	Assert.Equals({'nil', 'boolean'}, type(flag), "Argument #2")
	Assert.Equals({'nil', 'number'}, type(duration), "Argument #3")
	Assert.Equals({'nil', 'boolean'}, type(alwaysShow), "Argument #4 (alwaysShow)")

	flag = flag ~= false

	table.insert(previewMarks[previewState], {
		fn = 'MarkFlashing',
		data = {Point(p), flag},
		duration = duration,
		alwaysShow = alwaysShow == true
	})
end

local function addImage(self, p, path, gl_color, duration, alwaysShow)
	if isPreviewerUnavailable() then return end

	Assert.TypePoint(p, "Argument #1")
	Assert.Equals('string', type(path), "Argument #2")
	Assert.TypeGLColor(gl_color, "Argument #3")
	Assert.Equals({'nil', 'number'}, type(duration), "Argument #4")
	Assert.Equals({'nil', 'boolean'}, type(alwaysShow), "Argument #5 (alwaysShow)")

	table.insert(previewMarks[previewState], {
		fn = 'MarkSpaceImage',
		data = {Point(p), path, gl_color},
		duration = duration,
		alwaysShow = alwaysShow == true
	})
end

local function addSimpleColor(self, p, gl_color, duration, alwaysShow)
	if isPreviewerUnavailable() then return end

	Assert.TypePoint(p, "Argument #1")
	Assert.TypeGLColor(gl_color, "Argument #2")
	Assert.Equals({'nil', 'number'}, type(duration), "Argument #3")
	Assert.Equals({'nil', 'boolean'}, type(alwaysShow), "Argument #4 (alwaysShow)")

	table.insert(previewMarks[previewState], {
		fn = 'MarkSpaceSimpleColor',
		data = {Point(p), gl_color},
		duration = duration,
		alwaysShow = alwaysShow == true
	})
end

local function addFunction(self, fn, duration, ...)
	if isPreviewerUnavailable() then return end

	Assert.Equals('function', type(fn), "Argument #1")

	table.insert(previewMarks[previewState], {
		script = true,
		fn = fn,
		data = {...},
		duration = duration
	})
end

local function clearMarks(state)
	if state then
		previewMarks[state] = {}
	else
		for _, s in ipairs({STATE_TARGET_AREA, STATE_SECOND_TARGET_AREA, STATE_SKILL_EFFECT,
				STATE_FINAL_EFFECT, STATE_QUEUED_SKILL, STATE_QUEUED_FINAL_EFFECT}) do
			previewMarks[s] = {}
		end
	end
end

-- Register a group with icon offset, optional multi-icon, and optional multi-icon mark data
-- groupId: unique identifier for the group
-- offset: Point - offset for all icons in this group
-- multiIcon: optional string - animation key for multi-icon (uses default if not provided)
-- multiIconMarkData: optional table - {duration, delay, loop} for the multi-icon (uses defaults if not provided)
local function registerGroup(self, groupId, offset, multiIcon, multiIconMarkData)
	Assert.Equals('string', type(groupId), "Argument #1 (groupId)")
	Assert.TypePoint(offset, "Argument #2 (offset)")
	Assert.Equals({'nil', 'string'}, type(multiIcon), "Argument #3 (multiIcon)")
	Assert.Equals({'nil', 'table'}, type(multiIconMarkData), "Argument #4 (multiIconMarkData)")

	if multiIcon then
		Assert.NotEquals('nil', type(ANIMS[multiIcon]), "Animation '"..multiIcon.."' does not exist")
	end

	-- Only register if not already registered
	if not groupRegistry[groupId] then
		local finalMultiIcon = multiIcon or DEFAULT_MULTI_ICON
		local groupMultiIconKey = nil

		-- Create group specific multi-icon with offset applied when a multi-icon is available
		if finalMultiIcon and ANIMS[finalMultiIcon] then
			groupMultiIconKey = finalMultiIcon .. "_group_" .. groupId
			if not ANIMS[groupMultiIconKey] then
				ANIMS[groupMultiIconKey] = ANIMS[finalMultiIcon]:new{
					PosX = offset.x,
					PosY = offset.y
				}
				createAnim(groupMultiIconKey)
			end
		end

		groupRegistry[groupId] = {
			offset = Point(offset.x, offset.y),
			multiIcon = multiIcon,
			multiIconMarkData = multiIconMarkData,
			groupMultiIconKey = groupMultiIconKey
		}
	end
end

local function addGroupedAnimMark(marks, loc, animData)
	table.insert(marks, {
		fn = 'AddAnimation',
		anim = animData.anim,
		data = {Point(loc), animData.anim, ANIM_NO_DELAY},
		duration = animData.duration,
		delay = animData.delay,
		loop = animData.loop,
		originalAnim = animData.originalAnim,
		description = animData.description,
		alwaysShow = animData.alwaysShow
	})
end

-- Consolidate grouped animations - add individual or multi-icon marks as appropriate
-- This function ONLY processes animations that were added with a groupId parameter.
-- Normal animations (without groupId) are added directly to marks and bypass this entirely.
-- Pending groups live on the marks table (keyed by attacker for queued display) and
-- combine by space (locHash) within that list — not by which skill wrote them.
local function consolidateGroupedAnimations(marks, state)
	local pending = marks and marks._pendingGroups
	if not pending then
		return
	end

	-- Process each group
	for groupId, locations in pairs(pending) do
		for locHash, data in pairs(locations) do
			-- Consolidate if there are multiple icons
			if #data.anims > 1 then
				local groupData = getGroupData(groupId)
				local groupMultiIconKey = groupData and groupData.groupMultiIconKey
				local markData = (groupData and groupData.multiIconMarkData) or DEFAULT_MULTI_ICON_MARK_DATA

				if groupMultiIconKey and ANIMS[groupMultiIconKey] and markData then
					-- Collect original animation names/per icon tips for tooltips
					-- multi-icon alwaysShows if any one of the marks making it up does
					local combinedAnims = {}
					local combinedDescriptions = {}
					local alwaysShow = false
					for _, animData in ipairs(data.anims) do
						table.insert(combinedAnims, animData.originalAnim)
						table.insert(combinedDescriptions, animData.description
								or animationDescriptions[animData.originalAnim])
						if animData.alwaysShow then
							alwaysShow = true
						end
					end

					table.insert(marks, {
						fn = 'AddAnimation',
						anim = groupMultiIconKey,
						data = {Point(data.loc), groupMultiIconKey, ANIM_NO_DELAY},
						duration = markData.duration,
						delay = markData.delay,
						loop = markData.loop,
						isMultiIcon = true,
						combinedAnims = combinedAnims,
						combinedDescriptions = combinedDescriptions,
						alwaysShow = alwaysShow
					})
				else
					-- No multi-icon available - show each grouped icon individually
					for _, animData in ipairs(data.anims) do
						addGroupedAnimMark(marks, data.loc, animData)
					end
				end
			elseif #data.anims == 1 then
				-- Single animation - add it normally
				addGroupedAnimMark(marks, data.loc, data.anims[1])
			end
		end
	end

	-- Clear pending animations for this marks list after consolidation
	marks._pendingGroups = nil
end

local function setLooping(self, flag)
	if isPreviewerUnavailable() then return end

	if flag == nil then
		flag = true
	end

	previewMarks[previewState].loop = flag
end

local function resetTargetTimer()
	targetMarker.ticker = 0
end

local function resetSecondTargetTimer()
	secondTargetMarker.ticker = 0
end

local function resetEffectTimer()
	effectMarker.ticker = 0
end

local function resetFinalEffectTimer()
	finalEffectMarker.ticker = 0
end

local function resetQueuedTimer()
	queuedMarker.ticker = 0
end

local function resetQueuedFinalEffectTimer()
	queuedFinalEffectMarker.ticker = 0
end

local function isTargetMarker()
	return targetMarker:isActive()
end

local function isSecondTargetMarker()
	return secondTargetMarker:isActive()
end

local function isEffectMarker()
	return effectMarker:isActive()
end

local function isFinalEffectMarker()
	return finalEffectMarker:isActive()
end

local function isQueuedMarker()
	return queuedMarker:isActive()
end

local function isQueuedFinalEffectMarker()
	return queuedFinalEffectMarker:isActive()
end

local function getTargetMarker()
	return targetMarker:unpack()
end

local function getSecondTargetMarker()
	return secondTargetMarker:unpack()
end

local function getEffectMarker()
	return effectMarker:unpack()
end

local function getFinalEffectMarker()
	return finalEffectMarker:unpack()
end

local function getQueuedMarker()
	return queuedMarker:unpack()
end

local function getQueuedFinalEffectMarker()
	return queuedFinalEffectMarker:unpack()
end

local function executeWithState(newPreviewState, fn, queuedPawnId)
	Assert.Equals('number', type(newPreviewState), "Argument #1")
	Assert.Equals('function', type(fn), "Argument #2")
	Assert.Equals({'nil', 'number'}, type(queuedPawnId), "Argument #3")

	-- Bail out early if we're in AI scoring mode
	if isScoring then
		return
	end

	-- Already inside a matching GetSkillEffect capture - keep writing to that list.
	-- Do not consolidate here. Pending groups accumulate by locHash so multiple
	-- icons on the same tile can merge into one multi-icon.
	if previewState == newPreviewState
			and (previewState == STATE_QUEUED_SKILL or previewState == STATE_QUEUED_FINAL_EFFECT) then
		local captureState = previewState
		local writeList = previewMarks[captureState]
		if writeList then
			fn()
			if queuedPawnId then
				if not queuedPreviewMarks[captureState] then
					queuedPreviewMarks[captureState] = {}
				end
				queuedPreviewMarks[captureState][queuedPawnId] = writeList
			end
			wpDebugLog("queued write (capture) state=%s pawn=%s pending=%s marks=%d",
					tostring(captureState), tostring(queuedPawnId),
					tostring(writeList._pendingGroups ~= nil), #writeList)
			return
		end
	end

	local isQueuedState = newPreviewState == STATE_QUEUED_SKILL or newPreviewState == STATE_QUEUED_FINAL_EFFECT

	if isQueuedState then
		Assert.NotEquals('nil', type(queuedPawnId), "Argument #3 can't be nil if preview state is for queued skill")
		if not queuedPreviewMarks[newPreviewState] then
			queuedPreviewMarks[newPreviewState] = {}
		end
		if not queuedPreviewMarks[newPreviewState][queuedPawnId] then
			queuedPreviewMarks[newPreviewState][queuedPawnId] = {}
		end
	end

	local prevState = previewState
	previewState = newPreviewState

	-- Queued overlays key by attacker for hover display. Within that list,
	-- grouped icons combine by space so multiple sources on the same tile
	-- will still group together
	local writeList = nil
	if isQueuedState then
		if prevState == newPreviewState and previewMarks[newPreviewState] then
			writeList = previewMarks[newPreviewState]
		else
			writeList = queuedPreviewMarks[newPreviewState][queuedPawnId]
		end
		previewMarks[newPreviewState] = writeList
	elseif not previewMarks[newPreviewState] then
		previewMarks[newPreviewState] = {}
	end

	local activeList = writeList or previewMarks[newPreviewState]

	-- If fn throws we must still restore the previous state. Otherwise previewState
	-- stays stuck and every later preview wrapper (which needs STATE_NONE) is disabled.
	local fnOk, fnErr = pcall(fn)

	if fnOk then
		if isQueuedState then
			-- Keep the list we opened. Do not reread previewMarks after fn.
			-- (a nested build can retarget previewMarks).
			queuedPreviewMarks[previewState][queuedPawnId] = writeList
		end

		wpDebugLog("queued write state=%s pawn=%s pending=%s marks=%d",
				tostring(newPreviewState), tostring(queuedPawnId),
				tostring(activeList and activeList._pendingGroups ~= nil), #(activeList or {}))
	end

	previewState = prevState

	if not fnOk then
		error(fnErr, 0)
	end
end

local function getTargetArea(self, p1, ...)
	local skillId = getTargetAreaCallers[#getTargetAreaCallers]
	local pawn = ( Pawn and Pawn.GetOrigin and Pawn:GetOrigin() == p1 and Pawn ) or Board:GetPawn(p1)
	local result = nil

	if pawn and previewState == STATE_NONE and not Board:IsTipImage() and not isScoring then

		actingMarker:setArmed(pawn)

		if matchesWeapon(skillId, actingMarker.weapon, pawn) and actingMarker ~= targetMarker then
			if targetMarker:isActive() then
				events.onTargetAreaHidden:dispatch(targetMarker:unpack())
				targetMarker:clear()
			end

			previewState = STATE_TARGET_AREA
			previewMarks[previewState] = {}

			targetMarker:copy(actingMarker)
			events.onTargetAreaShown:dispatch(targetMarker:unpack())

			-- Always reset the state even if the weapon throws, then rethrow so the
			-- original error is still reported. A stuck state disables all previews
			local ok, res = pcall(oldGetTargetAreas[skillId], self, p1, ...)
			previewState = STATE_NONE
			if not ok then
				error(res, 0)
			end
			result = res
			previewTargetArea = result
		end
	end

	if not result then
		result = oldGetTargetAreas[skillId](self, p1, ...)
		previewTargetArea = result
	end

	return result
end

local function getSecondTargetArea(self, p1, p2, ...)
	local skillId = getSecondTargetAreaCallers[#getSecondTargetAreaCallers]
	local pawn = ( Pawn and Pawn.GetOrigin and Pawn:GetOrigin() == p1 and Pawn ) or Board:GetPawn(p1)
	local result = nil

	if pawn and previewState == STATE_NONE and not Board:IsTipImage() and not isScoring then

		actingMarker:setArmed(pawn)

		if matchesWeapon(skillId, actingMarker.weapon, pawn) and actingMarker ~= secondTargetMarker then
			if secondTargetMarker:isActive() then
				events.onSecondTargetAreaHidden:dispatch(secondTargetMarker:unpack())
				secondTargetMarker:clear()
			end

			previewState = STATE_SECOND_TARGET_AREA
			previewMarks[previewState] = {}

			secondTargetMarker:copy(actingMarker)
			events.onSecondTargetAreaShown:dispatch(secondTargetMarker:unpack())

			-- Always reset the state even if the weapon throws (see getTargetArea)
			local ok, res = pcall(oldGetSecondTargetAreas[skillId], self, p1, p2, ...)
			previewState = STATE_NONE
			if not ok then
				error(res, 0)
			end
			result = res
			previewSecondTargetArea = result
		end
	end

	if not result then
		result = oldGetSecondTargetAreas[skillId](self, p1, p2, ...)
		previewSecondTargetArea = result
	end

	return result
end

local function getSkillEffect(self, p1, p2, ...)
	local skillId = getSkillEffectCallers[#getSkillEffectCallers]
	local pawn = ( Pawn and Pawn.GetOrigin and Pawn:GetOrigin() == p1 and Pawn ) or Board:GetPawn(p1)
	local result = nil

	if pawn and previewState == STATE_NONE and not Board:IsTipImage() and not isScoring then

		actingMarker:setArmed(pawn)

		if matchesWeapon(skillId, actingMarker.weapon, pawn) then
			if effectMarker ~= actingMarker and effectMarker:isActive() then
				events.onSkillEffectHidden:dispatch(effectMarker:unpack())
				effectMarker:clear()
			end

			previewState = STATE_SKILL_EFFECT
			previewMarks[previewState] = {}

			if effectMarker:isInActive() then
				effectMarker:copy(actingMarker)
				events.onSkillEffectShown:dispatch(effectMarker:unpack())
			end

			-- Always reset the state even if the weapon throws (see getTargetArea)
			local ok, res = pcall(oldGetSkillEffects[skillId], self, p1, p2, ...)
			previewState = STATE_NONE
			if not ok then
				error(res, 0)
			end
			result = res

		elseif pawn and matchesWeapon(skillId, pawn:GetQueuedWeapon(), pawn) then
			previewState = STATE_QUEUED_SKILL
			local pawnId = pawn:GetId()

			-- Initialize queued marks structure if needed
			if not queuedPreviewMarks[previewState] then
				queuedPreviewMarks[previewState] = {}
			end
			-- Always regenerate marks for this pawn
			queuedPreviewMarks[previewState][pawnId] = {}
			previewMarks[previewState] = queuedPreviewMarks[previewState][pawnId]

			local ok, res = pcall(oldGetSkillEffects[skillId], self, p1, p2, ...)
			if ok then
				queuedPreviewMarks[previewState][pawnId] = previewMarks[previewState]
			end
			previewState = STATE_NONE
			if not ok then
				error(res, 0)
			end
			result = res
		end
	end

	return result or oldGetSkillEffects[skillId](self, p1, p2, ...)
end

local function getFinalEffect(self, p1, p2, p3, ...)
	local skillId = getFinalEffectCallers[#getFinalEffectCallers]
	local pawn = ( Pawn and Pawn.GetOrigin and Pawn:GetOrigin() == p1 and Pawn ) or Board:GetPawn(p1)
	local result = nil

	if pawn and previewState == STATE_NONE and not Board:IsTipImage() and not isScoring then

		actingMarker:setArmed(pawn)

		if matchesWeapon(skillId, actingMarker.weapon, pawn) then
			if finalEffectMarker ~= actingMarker and finalEffectMarker:isActive() then
				events.onFinalEffectHidden:dispatch(finalEffectMarker:unpack())
				finalEffectMarker:clear()
			end

			previewState = STATE_FINAL_EFFECT
			previewMarks[previewState] = {}

			if finalEffectMarker:isInActive() then
				finalEffectMarker:copy(actingMarker)
				events.onFinalEffectShown:dispatch(finalEffectMarker:unpack())
			end

			-- Always reset the state even if the weapon throws (see getTargetArea)
			local ok, res = pcall(oldGetFinalEffects[skillId], self, p1, p2, p3, ...)
			previewState = STATE_NONE
			if not ok then
				error(res, 0)
			end
			result = res

		elseif pawn and matchesWeapon(skillId, pawn:GetQueuedWeapon(), pawn) then
			previewState = STATE_QUEUED_FINAL_EFFECT
			local pawnId = pawn:GetId()

			-- Initialize queued marks structure if needed
			if not queuedPreviewMarks[previewState] then
				queuedPreviewMarks[previewState] = {}
			end
			-- Always regenerate marks for this pawn
			queuedPreviewMarks[previewState][pawnId] = {}
			previewMarks[previewState] = queuedPreviewMarks[previewState][pawnId]

			local ok, res = pcall(oldGetFinalEffects[skillId], self, p1, p2, p3, ...)
			if ok then
				queuedPreviewMarks[previewState][pawnId] = previewMarks[previewState]
			end
			previewState = STATE_NONE
			if not ok then
				error(res, 0)
			end
			result = res
		end
	end

	return result or oldGetFinalEffects[skillId](self, p1, p2, p3, ...)
end

local function getPreviewLength(marks, markFilter)
	local delay = 0
	local length = 0

	for _, mark in ipairs(marks) do
		if not markFilter or markFilter(mark) then
			if mark.duration then
				length = math.max(length, delay + mark.duration)
			end

			if mark.delay then
				delay = delay + mark.delay
				length = math.max(length, delay)
			end
		end
	end

	return length
end

local function getAnimFrame(mark, time_start, time_curr)
	local base = ANIMS[PREFIX_ANIM..mark.anim]
	local lengths = base.__Lengths
	local duration = mark.duration

	if mark.loop then
		time_curr = time_start + (time_curr - time_start) % duration
	end

	local frame = time_start
	for i = 1, base.__NumFrames do
		frame = frame + lengths[i]
		if frame > time_curr or i == base.__NumFrames then
			local prefix = string.format(PREFIX, i)
			return prefix..mark.anim
		end
	end
end

-- markFilter: optional function(mark) -> bool - when set, only matching marks are drawn
local function markSpaces(marks, time_curr, markFilter)
	local time_start = 0
	local looping = marks.loop

	if looping ~= false then
		local length = getPreviewLength(marks, markFilter)
		if length > 0 then
			time_curr = time_curr % length
		else
			time_curr = 0
		end
	end

	for _, mark in ipairs(marks) do
		local include = not markFilter or markFilter(mark)
		if include and mark.fn then
			local duration = mark.duration or INT_MAX
			if mark.fn == "AddAnimation" then
				mark.data[2] = getAnimFrame(mark, time_start, time_curr)

			elseif mark.fn == "DamageSpace" then
				mark.data[1] = spaceEmitter(mark.loc, PREFIX_EMITTER..mark.emitter)
			end

			if mark.loop or time_start <= time_curr and time_curr <= time_start + duration then
				if mark.script then
					mark.fn(unpack(mark.data))
				else
					Board[mark.fn](Board, unpack(mark.data))
				end
			end
		end

		if include then
			time_start = time_start + (mark.delay or 0)
		end
	end
end

local function onMissionChanged(mission, missionOld)
	time_prev = os.clock()
end

-- Collect and show tooltip when the hover tip key or selected pawn tip key is held.
-- Selected tip wins if both are held (hover is ignored entirely in that case).
local function checkAndShowTooltipKey(highlighted, selected)
	local hoverHeld = isTooltipKeyHeld
	local selectedHeld = isShowSelectedIconsKeyHeld
	local hoverPressed = hoverHeld and not lastTooltipKeyState
	local hoverReleased = (not hoverHeld) and lastTooltipKeyState
	local selectedPressed = selectedHeld and not lastShowSelectedKeyState
	local selectedReleased = (not selectedHeld) and lastShowSelectedKeyState

	lastTooltipKeyState = hoverHeld
	lastShowSelectedKeyState = selectedHeld

	local tipLoc = nil
	local showNow = false

	if selectedHeld and selected then
		-- Selected tip only. Do not clear/recheck hover while this key is held
		tipLoc = selected:GetSpace()
		showNow = selectedPressed or tipLoc ~= lastTipLoc
	elseif hoverHeld and highlighted and highlighted ~= OUT_OF_BOUNDS then
		tipLoc = highlighted
		showNow = hoverPressed or tipLoc ~= lastTipLoc
	else
		if hoverReleased or selectedReleased then
			Game:ClearTips()
			lastTipLoc = nil
		end
		return
	end

	if not showNow or not tipLoc or tipLoc == OUT_OF_BOUNDS then
		return
	end

	if tipLoc ~= lastTipLoc then
		Game:ClearTips()
	end
	lastTipLoc = tipLoc

	local descriptions = {}

	-- Helper function to collect descriptions from marks at location
	-- Prefer per mark description (same anim can tip differently by tile)
	local function collectDescriptions(marks)
		if not marks then return end

		for _, mark in ipairs(marks) do
			if mark.fn == 'AddAnimation' and mark.data and mark.data[1] == tipLoc then
				-- Check if this is a multi icon mark
				if mark.isMultiIcon and mark.combinedAnims then
					-- Collect descriptions from all combined animations
					for i, originalAnim in ipairs(mark.combinedAnims) do
						local desc = (mark.combinedDescriptions and mark.combinedDescriptions[i])
								or animationDescriptions[originalAnim]
						if desc and not list_contains(descriptions, desc) then
							table.insert(descriptions, desc)
						end
					end
				else
					-- Add just its description for a single icon
					local originalAnim = mark.originalAnim or mark.anim
					local desc = mark.description or animationDescriptions[originalAnim]
					if desc and not list_contains(descriptions, desc) then
						table.insert(descriptions, desc)
					end
				end
			end
		end
	end

	-- Collect from all active preview states
	if targetMarker:isActive() then
		collectDescriptions(previewMarks[STATE_TARGET_AREA])
	end
	if secondTargetMarker:isActive() then
		collectDescriptions(previewMarks[STATE_SECOND_TARGET_AREA])
	end
	if effectMarker:isActive() then
		collectDescriptions(previewMarks[STATE_SKILL_EFFECT])
	end
	if finalEffectMarker:isActive() then
		collectDescriptions(previewMarks[STATE_FINAL_EFFECT])
	end

	-- Collect from queued marks
	if queuedPreviewMarks[STATE_QUEUED_SKILL] then
		for pawnId, marks in pairs(queuedPreviewMarks[STATE_QUEUED_SKILL]) do
			collectDescriptions(marks)
		end
	end
	if queuedPreviewMarks[STATE_QUEUED_FINAL_EFFECT] then
		for pawnId, marks in pairs(queuedPreviewMarks[STATE_QUEUED_FINAL_EFFECT]) do
			collectDescriptions(marks)
		end
	end

	-- Show tooltip if we have any descriptions
	if #descriptions > 0 then
		local desc = ""
		for i, text in ipairs(descriptions) do
			if i > 1 then
				desc = desc .. "\n"
			end
			desc = desc .. text
		end

		Global_Texts["WeaponPreview_TempExplanation_Title"] = "Space Effects Details"
		Global_Texts["WeaponPreview_TempExplanation_Text"] = desc
		Game:AddTip("WeaponPreview_TempExplanation", tipLoc)
		Global_Texts["WeaponPreview_TempExplanation_Title"] = nil
		Global_Texts["WeaponPreview_TempExplanation_Text"] = nil
	end
end

-- Check for features in marks and show first time notifications using tutorialTips
local function checkAndShowFirstTimeNotifications(marks, loc)
	if not marks or not loc or not tutorialTips then return end

	-- Check if we need to show any first-time notifications
	local hasDescriptions = false
	local hasMultiIcon = false

	for _, mark in ipairs(marks) do
		if mark.fn == 'AddAnimation' and mark.data and mark.data[1] == loc then
			-- Check if this is a multiicon
			if mark.isMultiIcon then
				hasMultiIcon = true
				-- Multi icons with descriptions
				if mark.combinedDescriptions then
					for _, desc in ipairs(mark.combinedDescriptions) do
						if desc then
							hasDescriptions = true
							break
						end
					end
				elseif mark.combinedAnims then
					for _, originalAnim in ipairs(mark.combinedAnims) do
						if animationDescriptions[originalAnim] then
							hasDescriptions = true
							break
						end
					end
				end
			else
				-- Regular animation with description
				local originalAnim = mark.originalAnim or mark.anim
				if mark.description or animationDescriptions[originalAnim] then
					hasDescriptions = true
				end
			end
		end
	end

	-- Show multi-icon notification first if needed
	if hasMultiIcon then
		tutorialTips:Trigger("WeaponPreview_MultiIconNotification", loc)
	end

	-- Then show first-time notification for descriptions if needed
	if hasDescriptions then
		tutorialTips:Trigger("WeaponPreview_DescriptionNotification", loc)
	end
end

local function onMissionUpdate()

	local time_now = os.clock()
	local time_delta = time_now - time_prev
	time_prev = time_now

	-- Clean up queued preview marks for removed pawns or pawns without queued weapons
	for state, pawnMarks in pairs(queuedPreviewMarks) do
		for pawnId, _ in pairs(pawnMarks) do
			local pawn = Board:GetPawn(pawnId)
			-- Clear marks if pawn doesn't exist, has no queued weapon, or queued weapon ID is invalid
			if not pawn or not pawn:GetQueuedWeapon() or pawn:GetQueuedWeaponId() < 0 then
				pawnMarks[pawnId] = nil
			end
		end
	end

	local selected = Board:GetSelectedPawn()
	local highlighted = Board:GetHighlighted() or OUT_OF_BOUNDS
	local highlightedPawn = Board:GetPawn(highlighted)
	local boardIsBusy = Board:IsBusy()

	actingMarker:setArmed(selected)

	if targetMarker:isActive() and actingMarker:isInActive() then
		events.onTargetAreaHidden:dispatch(targetMarker:unpack())
		targetMarker:clear()
	end

	if secondTargetMarker:isActive() and actingMarker:isInActive() then
		events.onSecondTargetAreaHidden:dispatch(secondTargetMarker:unpack())
		secondTargetMarker:clear()
	end

	if effectMarker:isActive() and actingMarker:isInActive() then
		events.onSkillEffectHidden:dispatch(effectMarker:unpack())
		effectMarker:clear()
	end

	if finalEffectMarker:isActive() and actingMarker:isInActive() then
		events.onFinalEffectHidden:dispatch(finalEffectMarker:unpack())
		finalEffectMarker:clear()
	end

	if targetMarker:isActive() then
		consolidateGroupedAnimations(previewMarks[STATE_TARGET_AREA], STATE_TARGET_AREA)
		markSpaces(previewMarks[STATE_TARGET_AREA], targetMarker.ticker)
		-- Check for first time notifications when displaying marks
		checkAndShowFirstTimeNotifications(previewMarks[STATE_TARGET_AREA], highlighted)
		targetMarker.ticker = targetMarker.ticker + time_delta
	end

	if secondTargetMarker:isActive() then
		consolidateGroupedAnimations(previewMarks[STATE_SECOND_TARGET_AREA], STATE_SECOND_TARGET_AREA)
		markSpaces(previewMarks[STATE_SECOND_TARGET_AREA], secondTargetMarker.ticker)
		-- Check for first time notifications when displaying marks
		checkAndShowFirstTimeNotifications(previewMarks[STATE_SECOND_TARGET_AREA], highlighted)
		secondTargetMarker.ticker = secondTargetMarker.ticker + time_delta
	end

	if effectMarker:isActive() then
		if not boardIsBusy and pointListContains(previewTargetArea, highlighted) then
			consolidateGroupedAnimations(previewMarks[STATE_SKILL_EFFECT], STATE_SKILL_EFFECT)
			markSpaces(previewMarks[STATE_SKILL_EFFECT], effectMarker.ticker)
			-- Check for first time notifications when displaying marks
			checkAndShowFirstTimeNotifications(previewMarks[STATE_SKILL_EFFECT], highlighted)
			effectMarker.ticker = effectMarker.ticker + time_delta
		else
			events.onSkillEffectHidden:dispatch(effectMarker:unpack())
			effectMarker:clear()
		end
	end

	if finalEffectMarker:isActive() then
		if not boardIsBusy and pointListContains(previewSecondTargetArea, highlighted) then
			consolidateGroupedAnimations(previewMarks[STATE_FINAL_EFFECT], STATE_FINAL_EFFECT)
			markSpaces(previewMarks[STATE_FINAL_EFFECT], finalEffectMarker.ticker)
			-- Check for first time notifications when displaying marks
			checkAndShowFirstTimeNotifications(previewMarks[STATE_FINAL_EFFECT], highlighted)
			finalEffectMarker.ticker = finalEffectMarker.ticker + time_delta
		else
			events.onFinalEffectHidden:dispatch(finalEffectMarker:unpack())
			finalEffectMarker:clear()
		end
	end

	if actingMarker.weapId <= 0 then
		actingMarker:setQueued(highlightedPawn)
	else
		actingMarker:clear()
	end

	-- Hover based queued markers (alwaysShow icons still draw without hover later)
	if queuedMarker ~= actingMarker then
		if queuedMarker:isActive() then
			events.onQueuedSkillEffectHidden:dispatch(queuedMarker:unpack())
			queuedMarker:clear()
		end

		queuedMarker:copy(actingMarker)

		if queuedMarker:isActive() then
			events.onQueuedSkillEffectShown:dispatch(queuedMarker:unpack())
		end
	end

	-- Hover based queued markers (alwaysShow icons still draw without hover later)
	if queuedFinalEffectMarker ~= actingMarker then
		if queuedFinalEffectMarker:isActive() then
			events.onQueuedFinalEffectHidden:dispatch(queuedFinalEffectMarker:unpack())
			queuedFinalEffectMarker:clear()
		end

		queuedFinalEffectMarker:copy(actingMarker)

		if queuedFinalEffectMarker:isActive() then
			events.onQueuedFinalEffectShown:dispatch(queuedFinalEffectMarker:unpack())
		end
	end

	local function getMarkLoc(mark)
		if not mark or not mark.data or not mark.data[1] then
			return nil
		end
		local d = mark.data[1]
		-- MarkSpaceDamage stores a SpaceDamage copy; most others store a Point
		if type(d) == "userdata" and d.loc then
			return d.loc
		end
		return d
	end

	-- True if this attack's mark list paints the highlighted tile (target hover).
	local function markListTouchesPoint(marks, point)
		if not marks or not point or point == OUT_OF_BOUNDS then
			return false
		end
		for _, mark in ipairs(marks) do
			local loc = getMarkLoc(mark)
			if loc and loc == point then
				return true
			end
		end
		local pending = marks._pendingGroups
		if pending then
			for _, locations in pairs(pending) do
				for _, data in pairs(locations) do
					if data.loc and data.loc == point then
						return true
					end
				end
			end
		end
		return false
	end

	local function displayQueuedMarks(state, marker)
		local pawnMarks = queuedPreviewMarks[state]
		if not pawnMarks then
			return false
		end

		-- Selected pawn tip key focuses the selected pawn. If none, the highlighted pawn.
		-- Match by attacker id or by marks that land on that pawn's tile
		local focusPawn = selected or highlightedPawn
		local focusPawnId = focusPawn and focusPawn:GetId() or nil
		local focusLoc = focusPawn and focusPawn:GetSpace() or nil

		local displayed = false
		local drawn = {}
		for pawnId, marks in pairs(pawnMarks) do
			if marks and not drawn[marks] then
				consolidateGroupedAnimations(marks, state)
				local isSourceHovered = marker:isActive() and pawnId == marker.pawnId
				local isTargetHovered = markListTouchesPoint(marks, highlighted)
				local isFocusHotkey = isShowSelectedIconsKeyHeld and focusPawnId and (
						pawnId == focusPawnId or markListTouchesPoint(marks, focusLoc))
				if isSourceHovered or isTargetHovered or isFocusHotkey then
					wpDebugLog("queued display pawn=%s source=%s target=%s hotkey=%s marks=%d",
							tostring(pawnId), tostring(isSourceHovered),
							tostring(isTargetHovered), tostring(isFocusHotkey), #marks)
					markSpaces(marks, marker.ticker)
					checkAndShowFirstTimeNotifications(marks, highlighted)
					drawn[marks] = true
					displayed = true
				else
					local hasAlwaysShow = false
					for _, mark in ipairs(marks) do
						if mark.alwaysShow then
							hasAlwaysShow = true
							break
						end
					end
					if hasAlwaysShow then
						markSpaces(marks, marker.ticker, function(m) return m.alwaysShow end)
						drawn[marks] = true
						displayed = true
					end
				end
			end
		end
		return displayed
	end

	if displayQueuedMarks(STATE_QUEUED_SKILL, queuedMarker) then
		queuedMarker.ticker = queuedMarker.ticker + time_delta
	end

	if displayQueuedMarks(STATE_QUEUED_FINAL_EFFECT, queuedFinalEffectMarker) then
		queuedFinalEffectMarker.ticker = queuedFinalEffectMarker.ticker + time_delta
	end

	-- Hover tip key tips the highlighted tile. Selected tip key tips the selected pawn
	checkAndShowTooltipKey(highlighted, selected)
end

local function onQueuedSkillEnd(pawn, state)
	if pawn then
		local pawnId = pawn:GetId()
		if queuedPreviewMarks[state] and queuedPreviewMarks[state][pawnId] then
			queuedPreviewMarks[state][pawnId] = nil
		end
	end
end

local function overrideAllSkillMethods()
	local skills = {}
	for skillId, skill in pairs(_G) do
		if type(skill) == 'table' then
			skills[skillId] = skill
		end
	end

	for skillId, skill in pairs(skills) do
		if type(skill.GetTargetArea) == 'function' then
			oldGetTargetAreas[skillId] = skill.GetTargetArea
			skill.__Id = skillId
		end
		if type(skill.GetSecondTargetArea) == 'function' then
			oldGetSecondTargetAreas[skillId] = skill.GetSecondTargetArea
			skill.__Id = skillId
		end
		if type(skill.GetSkillEffect) == 'function' then
			oldGetSkillEffects[skillId] = skill.GetSkillEffect
			skill.__Id = skillId
		end
		if type(skill.GetFinalEffect) == 'function' then
			oldGetFinalEffects[skillId] = skill.GetFinalEffect
			skill.__Id = skillId
		end
		if type(skill.GetTargetScore) == 'function' then
			oldGetTargetScores[skillId] = skill.GetTargetScore
			skill.__Id = skillId
		end
	end

	for skillId, _ in pairs(oldGetTargetAreas) do
		local skill = _G[skillId]

		function skill.GetTargetArea(...)
			getTargetAreaCallers[#getTargetAreaCallers + 1] = skillId

			-- Always pop the caller even if the weapon throws, then rethrow
			local ok, result = pcall(getTargetArea, ...)

			getTargetAreaCallers[#getTargetAreaCallers] = nil

			if not ok then
				error(result, 0)
			end
			return result
		end
	end

	for skillId, _ in pairs(oldGetSecondTargetAreas) do
		local skill = _G[skillId]

		function skill.GetSecondTargetArea(...)
			getSecondTargetAreaCallers[#getSecondTargetAreaCallers + 1] = skillId

			local ok, result = pcall(getSecondTargetArea, ...)

			getSecondTargetAreaCallers[#getSecondTargetAreaCallers] = nil

			if not ok then
				error(result, 0)
			end
			return result
		end
	end

	for skillId, _ in pairs(oldGetSkillEffects) do
		local skill = _G[skillId]

		function skill.GetSkillEffect(...)
			getSkillEffectCallers[#getSkillEffectCallers + 1] = skillId

			local ok, result = pcall(getSkillEffect, ...)

			getSkillEffectCallers[#getSkillEffectCallers] = nil

			if not ok then
				error(result, 0)
			end
			return result
		end
	end

	for skillId, _ in pairs(oldGetFinalEffects) do
		local skill = _G[skillId]

		function skill.GetFinalEffect(...)
			getFinalEffectCallers[#getFinalEffectCallers + 1] = skillId

			local ok, result = pcall(getFinalEffect, ...)

			getFinalEffectCallers[#getFinalEffectCallers] = nil

			if not ok then
				error(result, 0)
			end
			return result
		end
	end

	for skillId, _ in pairs(oldGetTargetScores) do
		local skill = _G[skillId]
		local oldGetTargetScore = oldGetTargetScores[skillId]

		function skill.GetTargetScore(...)
			isScoring = true
			-- Always clear isScoring even if the scorer throws, otherwise previews
			-- stay disabled. Rethrow so the original error is still reported
			local ok, result = pcall(oldGetTargetScore, ...)
			isScoring = false
			if not ok then
				error(result, 0)
			end
			return result
		end
	end
end

local path = GetParentPath(...)

local function initTutorialTips()
	-- tutorial tiips is optional. Skip quietly if its missing or fails to load
	local ok, tips = pcall(require, path .. "tutorialTips")
	if not ok or not tips then
		tutorialTips = nil
		LOG("[WP] Tutorial tips unavailable (require failed) - first time tip notifications disabled. " .. tostring(tips))
		return
	end

	local setupOk, setupErr = pcall(function()
		-- Initialize with a specific root ID so it can be shared/reset by other mods
		tips:Init("WeaponPreviewLib")

		tips:Add{
			id = "WeaponPreview_MultiIconNotification",
			title = "Multi-Icon Indicator",
			text = "This icon indicates multiple effects are active on this tile.",
		}

		tips:Add{
			id = "WeaponPreview_DescriptionNotification",
			title = "Extra Effects Preview Tips",
			text = "Hold " .. TOOLTIP_KEY_TEXT .. " while hovering a tile, or "
					.. SHOW_SELECTED_ICONS_KEY_TEXT .. " while attacking, to see detailed "
					.. "information (if available) about the effects.",
		}
	end)

	if setupOk then
		tutorialTips = tips
	else
		tutorialTips = nil
		LOG("[WP] Tutorial tips unavailable (setup failed) - first time tip notifications disabled. " .. tostring(setupErr))
	end
end

local function initMultiIcon()
	-- Multihit icon is optional. Only enable multi-icon consolidation when the asset is present
	local iconKey = "weaponPreview_icon_multihit"
	local iconImg = iconKey .. "_glow.png"
	local iconPath = path .. "/" .. iconImg

	if not modApi:fileExists(iconPath) then
		DEFAULT_MULTI_ICON = nil
		DEFAULT_MULTI_ICON_MARK_DATA = nil
		LOG("[WP] Multi-icon asset missing (" .. iconPath .. ") - grouped icons will show individually.")
		return
	end

	local ok, err = pcall(function()
		modApi:appendAsset("img/combat/icons/" .. iconImg, iconPath)
		ANIMS[iconKey] = ANIMS.Animation:new{
			Image = "combat/icons/" .. iconImg,
			NumFrames = 1,
			Time = 1,
			Loop = true,
		}
		createAnim(iconKey)
		DEFAULT_MULTI_ICON = iconKey
		DEFAULT_MULTI_ICON_MARK_DATA = {
			duration = sum(ANIMS[PREFIX_ANIM .. iconKey].__Lengths),
			delay = nil,
			loop = true
		}
	end)

	if not ok then
		DEFAULT_MULTI_ICON = nil
		DEFAULT_MULTI_ICON_MARK_DATA = nil
		LOG("[WP] Multi-icon failed to load - grouped icons will show individually. " .. tostring(err))
	end
end

local function initGlobals()
	clearMarks()
	queuedPreviewMarks = {}

	actingMarker = Marker()
	targetMarker = Marker()
	secondTargetMarker = Marker()
	effectMarker = Marker()
	finalEffectMarker = Marker()
	queuedMarker = Marker()
	queuedFinalEffectMarker = Marker()

	events.onTargetAreaShown = Event()
	events.onTargetAreaHidden = Event()
	events.onSecondTargetAreaShown = Event()
	events.onSecondTargetAreaHidden = Event()
	events.onSkillEffectShown = Event()
	events.onSkillEffectHidden = Event()
	events.onFinalEffectShown = Event()
	events.onFinalEffectHidden = Event()
	events.onQueuedSkillEffectShown = Event()
	events.onQueuedSkillEffectHidden = Event()
	events.onQueuedFinalEffectShown = Event()
	events.onQueuedFinalEffectHidden = Event()

	initMultiIcon()
end

local function onModsInitialized()
	if VERSION < WeaponPreview.version then
		return
	end

	if WeaponPreview.initialized then
		return
	end

	WeaponPreview:finalizeInit()
	WeaponPreview.initialized = true
end

modApi.events.onModsInitialized:subscribe(onModsInitialized)


local isNewestVersion = false
	or WeaponPreview == nil
	or modApi:isVersion(VERSION, WeaponPreview.version) == false

if isNewestVersion then
	WeaponPreview = WeaponPreview or {}
	WeaponPreview.version = VERSION

	function WeaponPreview:finalizeInit()
		overrideAllSkillMethods()
		initGlobals()
		initTutorialTips()

		WeaponPreview.AddAnimation = addAnimation
		WeaponPreview.AddColor = addColor
		WeaponPreview.AddDamage = addDamage
		WeaponPreview.AddDelay = addDelay
		WeaponPreview.AddDesc = addDesc
		WeaponPreview.AddEmitter = addEmitter
		WeaponPreview.AddFlashing = addFlashing
		WeaponPreview.AddImage = addImage
		WeaponPreview.AddSimpleColor = addSimpleColor
		WeaponPreview.AddFunction = addFunction
		WeaponPreview.ClearMarks = clearMarks
		WeaponPreview.RegisterGroup = registerGroup
		WeaponPreview.GetGroupData = getGroupData
		WeaponPreview.GetQueuedSkillEffectMarker = getQueuedMarker
		WeaponPreview.GetQueuedFinalEffectMarker = getQueuedFinalEffectMarker
		WeaponPreview.GetSkillEffectMarker = getEffectMarker
		WeaponPreview.GetFinalEffectMarker = getFinalEffectMarker
		WeaponPreview.GetTargetAreaMarker = getTargetMarker
		WeaponPreview.GetSecondTargetAreaMarker = getSecondTargetMarker
		WeaponPreview.IsQueuedSkillEffectMarker = isQueuedMarker
		WeaponPreview.IsQueuedFinalEffectMarker = isQueuedFinalEffectMarker
		WeaponPreview.IsSkillEffectMarker = isEffectMarker
		WeaponPreview.IsFinalEffectMarker = isFinalEffectMarker
		WeaponPreview.IsTargetAreaMarker = isTargetMarker
		WeaponPreview.IsSecondTargetAreaMarker = isSecondTargetMarker
		WeaponPreview.ResetQueuedSkillEffectTimer = resetQueuedTimer
		WeaponPreview.ResetQueuedFinalEffectTimer = resetQueuedFinalEffectTimer
		WeaponPreview.ResetSkillEffectTimer = resetEffectTimer
		WeaponPreview.ResetFinalEffectTimer = resetFinalEffectTimer
		WeaponPreview.ResetTargetAreaTimer = resetTargetTimer
		WeaponPreview.ResetSecondTargetAreaTimer = resetSecondTargetTimer
		WeaponPreview.SetLooping = setLooping
		WeaponPreview.ExecuteWithState = executeWithState
		WeaponPreview.STATE_NONE = STATE_NONE
		WeaponPreview.STATE_SKILL_EFFECT = STATE_SKILL_EFFECT
		WeaponPreview.STATE_TARGET_AREA = STATE_TARGET_AREA
		WeaponPreview.STATE_QUEUED_SKILL = STATE_QUEUED_SKILL
		WeaponPreview.STATE_SECOND_TARGET_AREA = STATE_SECOND_TARGET_AREA
		WeaponPreview.STATE_FINAL_EFFECT = STATE_FINAL_EFFECT
		WeaponPreview.STATE_QUEUED_FINAL_EFFECT = STATE_QUEUED_FINAL_EFFECT
		WeaponPreview.DEFAULT_MULTI_ICON = DEFAULT_MULTI_ICON

		WeaponPreview.events = events

		modApi.events.onMissionChanged:subscribe(onMissionChanged)
		modApi.events.onMissionUpdate:subscribe(onMissionUpdate)

		-- Clear queued marks when queued actions execute
		modapiext.events.onQueuedSkillEnd:subscribe(function(mission, pawn, weaponId) onQueuedSkillEnd(pawn, STATE_QUEUED_SKILL) end)
		modapiext.events.onQueuedFinalEffectEnd:subscribe(function(mission, pawn, weaponId) onQueuedSkillEnd(pawn, STATE_QUEUED_FINAL_EFFECT) end)

		-- Track the key state for tooltip display/selected pawn icon reveal
		modApi.events.onKeyPressed:subscribe(function(keycode)
			if keycode == TOOLTIP_KEY then
				isTooltipKeyHeld = true
			elseif keycode == SHOW_SELECTED_ICONS_KEY then
				isShowSelectedIconsKeyHeld = true
			end
		end)

		modApi.events.onKeyReleased:subscribe(function(keycode)
			if keycode == TOOLTIP_KEY then
				isTooltipKeyHeld = false
			elseif keycode == SHOW_SELECTED_ICONS_KEY then
				isShowSelectedIconsKeyHeld = false
			end
		end)
	end
end

return WeaponPreview

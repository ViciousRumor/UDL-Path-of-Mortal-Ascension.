local _, H = ...
-- Copy the game. Indexes are file-format data. Change them only with a format change.
local function names(text)
    local out = {}
    for name in text:gmatch("%S+") do out[#out + 1] = name end
    return out
end
H.fieldNames = names([[
name title text description label id type index x y z uiMapID mapID mapType parentMapID flags position
mapPosition worldPosition width height left top bottom right fileID atlasName icon iconID texture
textureID iconFileID textureWidth textureHeight color r g b a monthDay month weekday hour minute second
year day numDays firstWeekday startTime endTime calendarType sequenceType eventID isLocked inviteStatus
invitedBy clubID isHeader isCollapsed isHidden isComplete questID questId questTagID logIndex level
difficultyLevel suggestedGroup numObjectives frequency isOnQuest isActive isStory isCampaign campaignID
objectives objectiveType finished fulfilled required numFulfilled numRequired itemID itemId itemName
itemLink hyperlink stackCount quality hasLoot hasNoValue isBound isReadable isFiltered hasQuest
isQuestItem isBag itemCount maxStackSize spellID spellId castTime minRange maxRange duration
expirationTime sourceUnit applications isHelpful isHarmful auraInstanceID dispelName points factionID
reputationID standingID currentStanding currentReaction reactionThreshold nextReactionThreshold isWatched
isAccountWide quantity maxQuantity quantityEarnedThisWeek maxWeeklyQuantity isDiscovered
useTotalEarnedForMaxQty guid faction raceName className classToken honorLevel killingBlows deaths
honorableKills honorGained damageDone healingDone rank rating ratingChange stats skillLineID skillRank
skillMaxRank isExpanded nodeID state slotIndex lines args lineType leftText rightText dataInstanceID
unitToken dataType font size fileName fileDataIDs offsetX offsetY numTilesWide numTilesHigh tier
mapGroupID hideFromAdventureMap areaID difficultyID instanceID time start isCompleted isDaily isWeekly
]])
H.apiNames = names([[
CanViewOfficerNote GetBattlefieldWinner GetBuildInfo GetCorpseRecoveryDelay GetCurrentRegion
GetCursorPosition GetInstanceInfo GetMinimapShape GetMoney GetNormalizedRealmName GetNumBattlefieldScores
GetNumGroupMembers GetNumGuildMembers GetNumPartyMembers GetNumRaidMembers GetNumSavedInstances
GetNumSkillLines GetPVPLifetimeStats GetPVPSessionStats GetPlayerFacing GetRealZoneText GetRealmName
GetServerTime GetSubZoneText GetTime GetZonePVPInfo GetZoneText InChatMessagingLockdown InCombatLockdown
IsGuildLeader IsInGroup IsInGuild IsInInstance IsInRaid IsIndoors IsLoggedIn IsResting IsShiftKeyDown
IsTrialAccount IsVeteranTrialAccount date time C_ChatInfo.InChatMessagingLockdown
C_DateAndTime.GetCurrentCalendarTime C_DateAndTime.GetSecondsUntilDailyReset
C_DateAndTime.GetSecondsUntilWeeklyReset C_Map.GetFallbackWorldMapID C_Map.GetUserWaypoint
C_Map.HasUserWaypoint C_Minimap.GetViewRadius C_NamePlate.GetNamePlates C_PvP.GetActiveMatchState
C_PvP.GetZonePVPInfo C_QuestLog.GetNumQuestLogEntries C_Reputation.GetNumFactions
C_SkillInfo.GetNumSkillLines C_VoiceChat.GetTtsVoices GetGuildInfo UnitAffectingCombat UnitClass
UnitClassification UnitExists UnitFactionGroup UnitFullName UnitGUID UnitGroupRolesAssigned UnitHealth
UnitHealthMax UnitHonor UnitHonorMax UnitInRange UnitIsAFK UnitIsConnected UnitIsDead UnitIsDeadOrGhost
UnitIsFeignDeath UnitIsGhost UnitIsGroupAssistant UnitIsGroupLeader UnitIsPVP UnitIsPlayer UnitIsTapDenied
UnitIsTrivial UnitIsVisible UnitLevel UnitName UnitOnTaxi UnitPVPName UnitPVPRank UnitPosition
UnitPowerType UnitRace C_Map.GetBestMapForUnit C_NamePlate.GetNamePlateForUnit UnitIsEnemy UnitIsFriend
UnitIsUnit UnitBuff UnitResistance C_UnitAuras.GetAuraDataByIndex C_TooltipInfo.GetInventoryItem
GetBattlefieldScore GetGuildRosterInfo GetGuildRosterLastOnline GetInventoryItemDurability GetPVPRankInfo
GetSavedInstanceInfo GetSkillLineInfo C_CurrencyInfo.GetCurrencyInfo C_PvP.GetScoreInfo C_QuestLog.GetInfo
C_Reputation.GetFactionDataByIndex C_SkillInfo.GetSkillLineInfo C_Calendar.GetMonthInfo
C_Container.GetContainerNumSlots C_Container.GetContainerNumFreeSlots C_Container.GetContainerItemInfo
C_Container.GetContainerItemQuestInfo C_Calendar.GetNumDayEvents C_QuestLog.GetLogIndexForQuestID
C_QuestLog.GetTitleForQuestID C_QuestLog.IsQuestFlaggedCompleted C_QuestLog.GetQuestObjectives
C_QuestLog.GetQuestTagInfo C_QuestLog.GetSuggestedGroupSize C_QuestLog.IsComplete
C_QuestLog.IsPushableQuest C_QuestLog.ReadyForTurnIn GetSpellInfo GetSpellTexture C_Spell.GetSpellName
C_Spell.GetSpellTexture GetItemCount GetItemInfoInstant C_Item.GetItemCount C_Item.GetItemInfoInstant
C_Map.CanSetUserWaypointOnMap C_Map.GetAreaInfo C_Map.GetMapChildrenInfo C_Map.GetMapGroupID
C_Map.GetMapInfo C_Map.GetMapLevels C_Map.GetMapWorldSize C_MapExplorationInfo.GetExploredMapTextures
C_TaxiMap.GetAllTaxiNodes C_TaxiMap.GetTaxiNodesForMap C_DeathInfo.GetCorpseMapPosition GetAddOnMetadata
C_AddOns.GetAddOnMetadata GetAddOnMemoryUsage GetBindingKey GetChannelName GetCVar
C_Map.GetPlayerMapPosition CheckInteractDistance C_Texture.GetAtlasInfo ChatFrame_AddMessageEventFilter
ChatFrame_OpenChat ConvertToRaid CreateFrame CreateVector2D CreateFramePool CreateFromMixins
CreateUnsecuredRegionPoolInstance DoReadyCheck GetItemInfo GetItemSetInfo GetPlayerInfoByGUID GuildRoster
InterfaceOptions_AddCategory InviteUnit OpenAllBags PlaySound PlaySoundFile QuestLogPushQuest
RaidNotice_AddMessage RandomRoll RequestRaidInfo Screenshot SendChatMessage SetItemRef SetPortraitTexture
ToggleCharacter ToggleWorldMap UIFrameFadeOut UnitNameFromGUID UpdateAddOnMemoryUsage hooksecurefunc
issecretvalue atan2 tinsert bit.band Mixin Lerp C_Calendar.GetDayEvent C_Calendar.OpenCalendar
C_ChatInfo.RegisterAddonMessagePrefix C_ChatInfo.SendAddonMessage C_ChatInfo.SendChatMessage
C_DeathRecap.GetRecapEvents C_DeathRecap.GetRecapMaxHealth C_DeathRecap.HasRecapEvents
C_GuildInfo.GuildRoster C_Item.GetItemInfo C_Item.GetItemNameByID C_Item.GetItemSetInfo
C_Map.ClearUserWaypoint C_Map.GetMapGroupMembersInfo C_Map.GetMapPosFromWorldPos C_Map.GetMapRectOnMap
C_Map.GetWorldPosFromMapPos C_Map.SetUserWaypoint C_PartyInfo.ConvertToRaid C_PartyInfo.DoReadyCheck
C_PartyInfo.InviteUnit C_PartyInfo.RequestInviteFromUnit C_QuestLog.SetSelectedQuest
C_SuperTrack.SetSuperTrackedUserWaypoint C_Timer.After C_Timer.NewTicker C_VoiceChat.SpeakText
ChatFrameUtil.AddMessageEventFilter ChatFrameUtil.InsertLink ChatFrameUtil.OpenChat
RaidWarningUtil.AddMessage Settings.RegisterAddOnCategory Settings.RegisterCanvasLayoutCategory
TooltipDataProcessor.AddTooltipPostCall UiMapPoint.CreateFromCoordinates Widget.AddDoubleLine
Widget.AddLine Widget.AddMessage Widget.Alpha Widget.ClearAllPoints Widget.ClearFocus
Widget.CreateAnimation Widget.CreateAnimationGroup Widget.CreateFontString Widget.CreateTexture
Widget.EnableMouse Widget.GetBottom Widget.GetCanvas Widget.GetCenter Widget.GetChecked Widget.GetChildren
Widget.GetEffectiveScale Widget.GetFont Widget.GetFontString Widget.GetFrameLevel Widget.GetHeight
Widget.GetLeft Widget.GetMapID Widget.GetName Widget.GetNumPoints Widget.GetObjectType Widget.GetParent
Widget.GetPoint Widget.GetRegions Widget.GetRight Widget.GetScript Widget.GetStringHeight
Widget.GetStringWidth Widget.GetText Widget.GetTextWidth Widget.GetTexture Widget.GetTop
Widget.GetUnboundedStringWidth Widget.GetUnit Widget.GetVertexColor Widget.GetVerticalScroll
Widget.GetWidth Widget.GetXY Widget.GetZoom Widget.HasFocus Widget.HasScript Widget.Hide
Widget.HighlightText Widget.HookScript Widget.IsForbidden Widget.IsMouseOver Widget.IsPlaying
Widget.IsShown Widget.IsVisible Widget.Play Widget.RegisterEvent Widget.RegisterForClicks
Widget.RegisterForDrag Widget.SetAllPoints Widget.SetAlpha Widget.SetAtlas Widget.SetAutoFocus
Widget.SetBlendMode Widget.SetClampedToScreen Widget.SetColor Widget.SetColorTexture Widget.SetDesaturated
Widget.SetDisabledFontObject Widget.SetDuration Widget.SetEnabled Widget.SetFocus Widget.SetFont
Widget.SetFontObject Widget.SetFrameLevel Widget.SetFrameStrata Widget.SetFromAlpha Widget.SetHeight
Widget.SetHighlightFontObject Widget.SetHighlightTexture Widget.SetJustifyH Widget.SetJustifyV
Widget.SetLooping Widget.SetMaxLetters Widget.SetMaxLines Widget.SetMinMaxValues Widget.SetMovable
Widget.SetMultiLine Widget.SetNonSpaceWrap Widget.SetNormalFontObject Widget.SetNumeric
Widget.SetObeyStepOnDrag Widget.SetOffset Widget.SetOrder Widget.SetOrientation Widget.SetOwner
Widget.SetParent Widget.SetPoint Widget.SetRotation Widget.SetScale Widget.SetScript Widget.SetScrollChild
Widget.SetShown Widget.SetSize Widget.SetSmoothing Widget.SetTexCoord Widget.SetText Widget.SetTextColor
Widget.SetTexture Widget.SetThumbTexture Widget.SetToAlpha Widget.SetValue Widget.SetValueStep
Widget.SetVertexColor Widget.SetVerticalScroll Widget.SetWidth Widget.SetWordWrap Widget.Show
Widget.StartMoving Widget.Stop Widget.StopMovingOrSizing Widget.UnregisterEvent
Widget.UpdateScrollChildRect Widget.GetDisabledTexture Widget.GetHighlightTexture Widget.GetNormalTexture
Widget.GetPushedTexture Widget.AcquirePin Widget.AddDataProvider Widget.EnumeratePinsByTemplate
Widget.GetMap Widget.GetScale Widget.RemoveAllPinsByTemplate Widget.RemovePin Widget.SetPosition
Widget.SetScalingLimits Widget.SetZoom Widget.UnregisterAllEvents Widget.UseFrameLevelType
C_AddOns.IsAddOnLoaded IsAddOnLoaded
]])
-- Presence only by default. In particular, never try a command, a network or cache
-- request, a protected action or a widget setter just to see what happens.
local groups = names([[
none none none none none none none none none none none none none none none none none none none none none
none none none none none none none none none none none none none none none none none none none none none
none none none none none none none none none none none none none none none player player player player
player player player player player player player player player player player player player player player
player player player player player player player player player player player player player player player
player player player pair pair pair slot slot slot slot one one one one one one one one one one one one
zero zero zero bag bag bag quest quest quest quest quest quest quest quest quest spell spell spell spell
item item item item map map map map map map map map map map map meta meta addon binding channel cvar
position distance atlas skip skip skip skip skip skip skip skip skip skip skip skip skip skip skip skip
skip skip skip skip skip skip skip skip skip skip skip skip skip skip skip skip skip skip skip skip skip
skip skip skip skip skip skip skip skip skip skip skip skip skip skip skip skip skip skip skip skip skip
skip skip skip skip skip skip skip skip skip skip skip skip skip skip skip skip skip skip skip skip skip
skip skip skip skip skip skip skip skip skip skip skip skip skip skip skip skip skip skip skip skip skip
skip skip skip skip skip skip skip skip skip skip skip skip skip skip skip skip skip skip skip skip skip
skip skip skip skip skip skip skip skip skip skip skip skip skip skip skip skip skip skip skip skip skip
skip skip skip skip skip skip skip skip skip skip skip skip skip skip skip skip skip skip skip skip skip
skip skip skip skip skip skip skip skip skip skip skip skip skip skip skip skip skip skip skip skip skip
skip skip skip skip skip skip skip skip skip skip skip skip skip skip skip skip skip skip skip skip skip
skip skip skip skip skip skip addon addon
]])
local arguments = {
    none = {}, player = {"player"}, pair = {"player", "target"}, slot = {"player", 1},
    one = {1}, zero = {0}, bag = {0,1}, quest = {783}, spell = {6603}, item = {118},
    map = {1429}, meta = {"UDLBlackLedger", "Version"}, addon = {"UDLBlackLedger"},
    binding = {"UDLBLACKLEDGER_TOGGLE"}, channel = {1}, cvar = {"uiScale"},
    position = {1429, "player"}, distance = {"target", 3}, atlas = {"QuestNormal"}
}

function H.functionIndex(name)
    if type(name) ~= "string" or #name > 128 then return 0 end
    local clean = name:gsub("%(%)$", "")
    local method = clean:match("[:.]([%a_][%w_]*)$") or clean
    for i, key in ipairs(H.apiNames) do if key == clean then return i end end
    for i, key in ipairs(H.apiNames) do if key == "Widget." .. method then return i end end
    return 0
end

-- Never serialize a string, a dynamic key, an object identity or an error message.
-- Raw access to fixed fields avoids reading metatables, chat and keyed member lists.
local codes = {["nil"]="Z", boolean="F", ["function"]="C", userdata="U", thread="R"}
local function token(value, numbers)
    if issecretvalue and issecretvalue(value) then return "X" end
    local k = type(value)
    if k == "number" then
        if numbers and value >= -2147483648 and value <= 4294967295 then
            return "N" .. (value == math.floor(value) and ("%.0f"):format(value) or ("%.3f"):format(value))
        end
        return "N"
    elseif k == "string" then return "S" .. #value
    elseif k == "boolean" then return value and "T" or "F"
    elseif k == "table" then
        local fields = {"A"}
        for i, key in ipairs(H.fieldNames) do
            if rawget(value, key) ~= nil then fields[#fields + 1] = i end
        end
        return table.concat(fields, "/")
    end
    return codes[k] or "X"
end

local function shape(numbers, ...)
    if select("#", ...) == 0 then return "0" end
    local out = {}
    for i = 1, select("#", ...) do out[i] = token(select(i, ...), numbers) end
    return table.concat(out, ",")
end

function H.eventShape(...)
    local ok, out = pcall(shape, false, ...)
    return ok and out or "E"
end

-- Use existing objects only. A widget method may exist on a type we cannot inspect
-- here. M means absent on the samples, not proof of absence on all widget types.
local function widget(method)
    for _, obj in ipairs({UIParent or false, GameTooltip or false, Minimap or false,
        WorldMapFrame or false, GameFontNormal or false, GameTooltipTextLeft1 or false,
        UDLBlackLedgerFrame or false, UDLBlackLedgerEventDate or false, UDLBlackLedgerEventNotesScroll or false,
        TargetFrame or false, GameMenuButtonOptions or false, MinimapBackdrop or false}) do
        if obj and type(obj[method]) == "function" then return "P" end
    end
    return "M"
end

function H.privateNumber(key)
    return key=="GetMoney" or key:find("Position",1,true) or key:find("WorldPos",1,true)
        or key=="GetPlayerFacing" or key=="C_Map.GetUserWaypoint"
end
local function inspect(key, group)
    local owner, field = key:match("^([%w_]+)%.([%w_]+)$")
    if owner == "Widget" then return widget(field) end
    local f = _G[owner or key]
    if owner then f = type(f) == "table" and f[field] end
    if type(f) ~= "function" then return "M" end
    local args = arguments[group]
    if not args then return "P" end
    return shape(not H.privateNumber(key), f(unpack(args)))
end

-- One API per call so the caller can pause between frames and during combat.
function H.probes()
    local i = 0
    return function()
        i = i + 1
        local key = H.apiNames[i]
        if not key then return nil end
        local ok, value = pcall(inspect, key, groups[i])
        return i, ok and value or "E"
    end
end

-- Characters screens: Overview, Items (search every character's bags, bank, mail and gear), Professions
-- (skill, recipes and cooldowns) and Reputations (with raid and dungeon lockouts). The game is read as
-- you play each character; nothing here is shared with the guild.
local _, ns = ...
local G = ns.G
local U = G.ui
local C = U.C

local altsUI = {query = "", repFilter = "", forgetting = nil}
ns.altsUI = altsUI

local function store() return altsUI.store end
local function meKey()
    local realm = (GetNormalizedRealmName and GetNormalizedRealmName()) or (GetRealmName and GetRealmName()) or "?"
    return store().key(G.me(), realm)
end
altsUI.meKey = meKey

-- How many of an item your other characters hold.
function altsUI.others(itemID)
    if not store() then return 0, {} end
    return store().countOthers(itemID, meKey())
end

local function classColor(c)
    local cc = c.classFile and RAID_CLASS_COLORS and RAID_CLASS_COLORS[c.classFile]
    if cc and cc.colorStr then return "|c" .. cc.colorStr end
    if cc then return ("|cff%02x%02x%02x"):format(cc.r * 255, cc.g * 255, cc.b * 255) end
    return "|cffffffff"
end
altsUI.classColor = classColor

-- ---------------------------------------------------------------------------------------------
-- Reading the game.

local function linkName(link) return link and link:match("%[(.-)%]") end

function altsUI.captureBasics()
    local _, classFile = UnitClass("player")
    local className = UnitClass("player")
    local fields = {
        level = UnitLevel("player"), class = className, classFile = classFile, race = UnitRace and UnitRace("player"),
        faction = UnitFactionGroup and UnitFactionGroup("player"), gold = GetMoney and GetMoney() or 0,
        xp = UnitXP and UnitXP("player"), xpMax = UnitXPMax and UnitXPMax("player"),
        rest = GetXPExhaustion and GetXPExhaustion() or 0, zone = GetRealZoneText and GetRealZoneText(), lastSeen = G.now(),
        guild = GetGuildInfo and GetGuildInfo("player"),
    }
    for k, v in pairs(fields) do if not G.readable(v) then fields[k] = nil end end
    store().update(meKey(), fields)
end

local function scanContainers(bags)
    local list = {}
    if not (C_Container and C_Container.GetContainerNumSlots) then return list end
    for _, bag in ipairs(bags) do
        for slot = 1, C_Container.GetContainerNumSlots(bag) or 0 do
            local info = C_Container.GetContainerItemInfo(bag, slot)
            if info and info.itemID then
                list[#list + 1] = {id = info.itemID, count = info.stackCount or 1, name = linkName(info.hyperlink)}
            end
        end
    end
    return list
end

function altsUI.bagIDs()
    local ids = {0, 1, 2, 3, 4}
    if Enum and Enum.BagIndex and Enum.BagIndex.ReagentBag then ids[#ids + 1] = Enum.BagIndex.ReagentBag end
    return ids
end

function altsUI.bankIDs()
    local ids, seen = {}, {}
    if Enum and Enum.BagIndex then
        for name, index in pairs(Enum.BagIndex) do
            if type(name) == "string" and name:find("Bank") and not name:find("Account") and not name:find("Warband") and not seen[index] then
                seen[index] = true
                ids[#ids + 1] = index
            end
        end
    end
    if #ids == 0 then
        ids = {-1}
        local first = (NUM_BAG_SLOTS or 4) + 1
        for i = first, first + (NUM_BANKBAGSLOTS or 7) - 1 do ids[#ids + 1] = i end
    end
    table.sort(ids)
    return ids
end

function altsUI.captureBags() store().setItems(meKey(), "bags", scanContainers(altsUI.bagIDs())) end
function altsUI.captureBank() store().setItems(meKey(), "bank", scanContainers(altsUI.bankIDs())) end

function altsUI.captureEquipped()
    local list = {}
    for slot = 1, 19 do
        local id = GetInventoryItemID("player", slot)
        if id then list[#list + 1] = {id = id, count = 1, name = linkName(GetInventoryItemLink and GetInventoryItemLink("player", slot))} end
    end
    store().setItems(meKey(), "equipped", list)
end

function altsUI.captureMail()
    if not (GetInboxNumItems and GetInboxItem) then return end
    local list, soonest = {}, nil
    for i = 1, GetInboxNumItems() or 0 do
        local daysLeft = select(7, GetInboxHeaderInfo(i))
        local hasItem = false
        for a = 1, ATTACHMENTS_MAX_RECEIVE or 12 do
            local name, itemID, _, count = GetInboxItem(i, a)
            if itemID then list[#list + 1] = {id = itemID, count = count or 1, name = name}; hasItem = true end
        end
        if hasItem and daysLeft then
            local at = G.now() + daysLeft * 86400
            if not soonest or at < soonest then soonest = at end
        end
    end
    store().setItems(meKey(), "mail", list)
    store().char(meKey()).mailExpires = soonest
end

function altsUI.captureProfessions()
    local profs = {}
    local snaps = G.db().profs and G.db().profs[G.me()] or {}
    if GetProfessions and GetProfessionInfo then
        for _, index in pairs({GetProfessions()}) do
            if index then
                local name, _, skill, max = GetProfessionInfo(index)
                if name then
                    local snap = snaps[name]
                    profs[#profs + 1] = {name = name, skill = skill, max = max, recipes = snap and #snap.recipes or nil}
                end
            end
        end
    end
    -- Cooldowns from the profession windows read so far.
    local cds = {}
    for _, snap in pairs(snaps) do
        for _, r in ipairs(snap.recipes or {}) do
            if r.cooldown and r.cooldown > 0 and snap.at then cds[r.name] = snap.at + r.cooldown end
        end
    end
    local c = store().char(meKey())
    if #profs > 0 then c.professions = profs end
    for name, at in pairs(cds) do c.cooldowns[name] = at end
end

function altsUI.captureReputations()
    local reps = {}
    if C_Reputation and C_Reputation.GetNumFactions and C_Reputation.GetFactionDataByIndex then
        for i = 1, C_Reputation.GetNumFactions() or 0 do
            local f = C_Reputation.GetFactionDataByIndex(i)
            if f and f.name and (not f.isHeader or f.isHeaderWithRep) and f.reaction then
                reps[f.name] = {reaction = f.reaction, value = (f.currentStanding or 0) - (f.currentReactionThreshold or 0),
                    max = (f.nextReactionThreshold or 0) - (f.currentReactionThreshold or 0)}
            end
        end
    elseif GetNumFactions and GetFactionInfo then
        for i = 1, GetNumFactions() or 0 do
            local name, _, standing, barMin, barMax, barValue, _, _, isHeader, _, hasRep = GetFactionInfo(i)
            if name and (not isHeader or hasRep) and standing then
                reps[name] = {reaction = standing, value = (barValue or 0) - (barMin or 0), max = (barMax or 0) - (barMin or 0)}
            end
        end
    end
    if next(reps) then store().char(meKey()).reps = reps end
end

function altsUI.captureLockouts()
    if not (GetNumSavedInstances and GetSavedInstanceInfo) then return end
    local list = {}
    for i = 1, GetNumSavedInstances() or 0 do
        local name, _, reset, _, locked, _, _, isRaid, _, difficultyName, numEncounters, progress = GetSavedInstanceInfo(i)
        if name and locked and reset and reset > 0 then
            list[#list + 1] = {name = name, difficulty = difficultyName, resetAt = G.now() + reset, raid = isRaid,
                progress = progress, encounters = numEncounters}
        end
    end
    store().char(meKey()).lockouts = list
end

-- Played time: asked for once at login, without the game printing it to chat.
local suppressPlayed = false
function altsUI.askPlayed()
    if not RequestTimePlayed then return end
    if type(ChatFrame_DisplayTimePlayed) == "function" and not altsUI.playedHooked then
        local original = ChatFrame_DisplayTimePlayed
        ChatFrame_DisplayTimePlayed = function(...)
            if suppressPlayed then suppressPlayed = false; return end
            return original(...)
        end
        altsUI.playedHooked = true
    end
    if altsUI.playedHooked then
        suppressPlayed = true
        RequestTimePlayed()
    end
end

function altsUI.captureAll()
    altsUI.captureBasics()
    altsUI.captureBags()
    altsUI.captureEquipped()
    altsUI.captureProfessions()
    altsUI.captureReputations()
end

-- ---------------------------------------------------------------------------------------------
-- Screens.

local function scrollText(box, top)
    local scroll = CreateFrame("ScrollFrame", nil, box, "UIPanelScrollFrameTemplate")
    scroll:SetPoint("TOPLEFT", 10, top)
    scroll:SetPoint("BOTTOMRIGHT", -30, 10)
    local content = CreateFrame("Frame", nil, scroll)
    content:SetSize(660, 10)
    scroll:SetScrollChild(content)
    local body = U.text(content, "", "GameFontHighlightSmall", 0, 0)
    body:SetWidth(660)
    body:SetSpacing(3)
    return function(text)
        body:SetText(text)
        content:SetHeight(math.max(10, body:GetStringHeight() + 10))
    end, body
end

local function ago(seconds)
    if seconds < 120 then return "now" end
    return ns.formatDuration(seconds) .. " ago"
end

local function overviewPage(page)
    local box = CreateFrame("Frame", nil, page, "BackdropTemplate")
    box:SetAllPoints()
    U.skin(box)
    local head = U.text(box, "", "GameFontNormal", 10, -10)
    head:SetWidth(690)
    U.text(box, "Character                Level   Gold                     Played       Rested   Where                         Seen",
        "GameFontDisableSmall", 10, -32)
    local rows = {}
    for i = 1, 16 do
        local r = CreateFrame("Frame", nil, box, "BackdropTemplate")
        r:SetSize(696, 22)
        r:SetPoint("TOPLEFT", 6, -48 - (i - 1) * 24)
        U.skin(r, C.bg)
        r.text = U.text(r, "", "GameFontHighlightSmall", 6, -5)
        r.text:SetWidth(600)
        r.forget = U.button(r, "Forget", 70, 624, 0, function(self)
            local key = self:GetParent().key
            if altsUI.forgetting ~= key then
                altsUI.forgetting = key
                G.say("press Forget again to remove " .. key .. " from your characters.")
            else
                store().forget(key)
                altsUI.forgetting = nil
                G.say("forgot " .. key .. ".")
            end
            G.refreshAll()
        end)
        rows[i] = r
    end
    G.setRefresher("chars", function()
        local gold, played, n = store().totals()
        head:SetText(("%d characters  ·  %s in all  ·  %s played in all"):format(n, ns.formatMoney(gold), ns.formatDuration(played)))
        local list = store().list()
        local now, mine = G.now(), meKey()
        for i, r in ipairs(rows) do
            local c = list[i]
            if c then
                r.key = c.key
                local rested = ns.restPercent(c.rest, c.xpMax)
                local line = ("%s%-18s|r  %3s   %-20s  %-10s  %4s   %-26s  %s"):format(classColor(c), c.name, tostring(c.level or "?"),
                    ns.formatMoney(c.gold), c.played and ns.formatDuration(c.played) or "?", (c.level or 0) < 60 and (rested .. "%") or "",
                    tostring(c.zone or "?"):sub(1, 26), c.key == mine and "now" or ago(now - (c.lastSeen or 0)))
                r.text:SetText(line)
                r.forget:SetShown(c.key ~= mine)
                r.forget:SetText(altsUI.forgetting == c.key and "Sure?" or "Forget")
                r:Show()
            else r:Hide() end
        end
    end)
end

local function itemsPage(page)
    local box = CreateFrame("Frame", nil, page, "BackdropTemplate")
    box:SetAllPoints()
    U.skin(box)
    U.text(box, "Find an item on any character", "GameFontNormalSmall", 10, -12)
    local search = U.edit(box, 260, 200, -8, function(v) altsUI.query = tostring(v or "") end)
    search:SetScript("OnTextChanged", function(self, user) if user then altsUI.query = self:GetText(); G.refreshAll() end end)
    local set = scrollText(box, -40)
    G.setRefresher("chars-items", function()
        if not search:HasFocus() then search:SetText(altsUI.query) end
        local lines = {}
        for _, w in ipairs(store().mailWarnings(G.now(), 3 * 86400)) do
            lines[#lines + 1] = ("|cffd04040Mail on %s %s.|r"):format(w.name, w.inSeconds > 0 and ("returns or is lost in " .. ns.formatDuration(w.inSeconds)) or "has run out")
        end
        if altsUI.query:gsub("%s", "") == "" then
            if #lines > 0 then lines[#lines + 1] = " " end
            lines[#lines + 1] = "Type part of an item's name to see which of your characters has it, and where: bags, bank, mail or worn."
            lines[#lines + 1] = "Each character's bank and mail are read when you open them on that character."
            set(table.concat(lines, "\n"))
            return
        end
        local results, total = store().search(altsUI.query, 60)
        for _, r in ipairs(results) do
            local parts = {}
            for _, h in ipairs(r.holders) do
                local where = {}
                for _, place in ipairs(ns.ITEM_PLACES) do if h.places[place] then where[#where + 1] = place .. " " .. h.places[place] end end
                parts[#parts + 1] = ("%s %d (%s)"):format(h.name, h.total, table.concat(where, ", "))
            end
            lines[#lines + 1] = ("|cffffd100%s|r  x%d:  %s"):format(r.name, r.total, table.concat(parts, ";  "))
        end
        if total == 0 then lines[#lines + 1] = "None of your characters has an item by that name." end
        if total > #results then lines[#lines + 1] = ("... and %d more. Type more of the name."):format(total - #results) end
        set(table.concat(lines, "\n"))
    end)
end

local function professionsPage(page)
    local box = CreateFrame("Frame", nil, page, "BackdropTemplate")
    box:SetAllPoints()
    U.skin(box)
    U.text(box, "Professions and crafting cooldowns on every character", "GameFontNormal", 10, -10)
    local set = scrollText(box, -34)
    G.setRefresher("chars-profs", function()
        local lines, now = {}, G.now()
        for _, c in ipairs(store().list()) do
            local profs = {}
            for _, p in ipairs(c.professions or {}) do
                profs[#profs + 1] = ("%s %d/%d%s"):format(p.name, p.skill or 0, p.max or 0, p.recipes and (" (" .. p.recipes .. " recipes)") or "")
            end
            local cds = {}
            for _, cd in ipairs(store().cooldowns(c, now)) do
                cds[#cds + 1] = cd.ready and ("|cff6fd66f%s ready|r"):format(cd.name) or ("%s in %s"):format(cd.name, ns.formatDuration(cd.readyAt - now))
            end
            lines[#lines + 1] = ("%s%s|r  %s"):format(classColor(c), c.name, #profs > 0 and table.concat(profs, ",  ") or "|cff8f8a80no professions read yet|r")
            if #cds > 0 then lines[#lines + 1] = "     Cooldowns: " .. table.concat(cds, ",  ") end
        end
        lines[#lines + 1] = " "
        lines[#lines + 1] = "|cff8f8a80Recipe counts and cooldowns come from each character's profession windows, opened with the Companion loaded.|r"
        set(table.concat(lines, "\n"))
    end)
end

local function reputationsPage(page)
    local box = CreateFrame("Frame", nil, page, "BackdropTemplate")
    box:SetAllPoints()
    U.skin(box)
    U.text(box, "Faction", "GameFontNormalSmall", 10, -12)
    local filter = U.edit(box, 200, 60, -8, function(v) altsUI.repFilter = tostring(v or "") end)
    filter:SetScript("OnTextChanged", function(self, user) if user then altsUI.repFilter = self:GetText(); G.refreshAll() end end)
    local set = scrollText(box, -40)
    G.setRefresher("chars-reps", function()
        local lines, now = {"|cffffd100Raid and dungeon lockouts|r"}, G.now()
        local any = false
        for _, c in ipairs(store().list()) do
            local locks = {}
            for _, l in ipairs(store().lockouts(c, now)) do
                locks[#locks + 1] = ("%s%s%s, resets in %s"):format(l.name, l.difficulty and (" (" .. l.difficulty .. ")") or "",
                    l.encounters and l.encounters > 0 and (" " .. (l.progress or 0) .. "/" .. l.encounters) or "", ns.formatDuration(l.resetAt - now))
            end
            if #locks > 0 then any = true; lines[#lines + 1] = ("%s%s|r: %s"):format(classColor(c), c.name, table.concat(locks, ";  ")) end
        end
        if not any then lines[#lines + 1] = "|cff8f8a80No lockouts.|r" end
        lines[#lines + 1] = " "
        lines[#lines + 1] = "|cffffd100Reputation|r"
        local chars = store().list()
        for _, f in ipairs(store().repMatrix(altsUI.repFilter)) do
            local parts = {}
            for _, c in ipairs(chars) do
                local rep = f.byChar[c.key]
                if rep then
                    parts[#parts + 1] = ("%s %s%s"):format(c.name, ns.STANDING[rep.reaction] or "?",
                        (rep.max or 0) > 0 and (" " .. rep.value .. "/" .. rep.max) or "")
                end
            end
            lines[#lines + 1] = ("%s:  %s"):format(f.name, table.concat(parts, ",  "))
        end
        set(table.concat(lines, "\n"))
    end)
end

G.addModule("characters", "Characters")
G.addPage("characters", "chars", "Overview", overviewPage)
G.addPage("characters", "chars-items", "Items", itemsPage)
G.addPage("characters", "chars-profs", "Professions", professionsPage)
G.addPage("characters", "chars-reps", "Reputations", reputationsPage)
G.addSettings("Characters", {{"Ask the game for played time at login", "askPlayed"}})

-- ---------------------------------------------------------------------------------------------
-- Events.

G.onStart(function()
    altsUI.store = ns.newAltStore(G.db(), {now = G.now})
    G.safe(altsUI.captureAll)
    if RequestRaidInfo then RequestRaidInfo() end
    C_Timer.After(3, function() if G.db().settings.askPlayed then G.safe(altsUI.askPlayed) end end)
end)

local function quiet(fn) return function(...) if altsUI.store then G.safe(fn, ...) end end end
local bankOpen = false
G.listen("PLAYER_MONEY", quiet(altsUI.captureBasics))
G.listen("PLAYER_XP_UPDATE", quiet(altsUI.captureBasics))
G.listen("PLAYER_LEVEL_UP", quiet(altsUI.captureBasics))
G.listen("UPDATE_EXHAUSTION", quiet(altsUI.captureBasics))
G.listen("ZONE_CHANGED_NEW_AREA", quiet(altsUI.captureBasics))
G.listen("PLAYER_LOGOUT", quiet(altsUI.captureBasics))
G.listen("BAG_UPDATE_DELAYED", quiet(function() altsUI.captureBags(); if bankOpen then altsUI.captureBank() end end))
G.listen("PLAYER_EQUIPMENT_CHANGED", quiet(altsUI.captureEquipped))
G.listen("BANKFRAME_OPENED", quiet(function() bankOpen = true; altsUI.captureBank() end))
G.listen("BANKFRAME_CLOSED", function() bankOpen = false end)
G.listen("PLAYERBANKSLOTS_CHANGED", quiet(function() if bankOpen then altsUI.captureBank() end end))
G.listen("MAIL_INBOX_UPDATE", quiet(altsUI.captureMail))
G.listen("UPDATE_FACTION", quiet(altsUI.captureReputations))
G.listen("UPDATE_INSTANCE_INFO", quiet(altsUI.captureLockouts))
G.listen("SKILL_LINES_CHANGED", quiet(altsUI.captureProfessions))
G.listen("TRADE_SKILL_LIST_UPDATE", quiet(function() C_Timer.After(2, function() G.safe(altsUI.captureProfessions) end) end))
G.listen("TIME_PLAYED_MSG", quiet(function(total, level)
    if G.readable(total) and total then store().update(meKey(), {played = total, playedLevel = level}) end
end))

-- Gear screens: My gear (each slot against the BiS list this character follows), BiS lists (the
-- guild's lists: follow one, copy it, publish your own), Edit list, and Guild needs (who still needs
-- what, and who can craft it). Also loot alerts and sharing this character's needs.
local _, ns = ...
local G = ns.G
local U = G.ui
local C = U.C

local CLASS_FILE = {WARRIOR = "Warrior", PALADIN = "Paladin", HUNTER = "Hunter", ROGUE = "Rogue", PRIEST = "Priest",
    SHAMAN = "Shaman", MAGE = "Mage", WARLOCK = "Warlock", DRUID = "Druid"}
local STATUS_COLOR = {bis = "|cff6fd66f", alt = "|cffd9b25a", missing = "|cffd04040", none = "|cff8f8a80"}

local gear = {stats = {}, editing = nil, selected = nil, allClasses = false}
ns.gearUI = gear

-- ---------------------------------------------------------------------------------------------
-- The game, for this module.

function gear.myClass()
    local _, file = UnitClass("player")
    return CLASS_FILE[file] or "Warrior"
end

function gear.itemName(id)
    if not id then return "" end
    local name = C_Item and C_Item.GetItemInfo and C_Item.GetItemInfo(id)
    if not name and C_Item and C_Item.RequestLoadItemDataByID then C_Item.RequestLoadItemDataByID(id) end
    return name or ("item " .. id)
end

function gear.statsOf(id)
    if gear.stats[id] then return gear.stats[id] end
    local _, link = C_Item.GetItemInfo(id)
    if not link then return nil end
    local stats = C_Item.GetItemStats and C_Item.GetItemStats(link)
    if stats then gear.stats[id] = stats end
    return stats
end

function gear.equipped()
    local out = {}
    for _, s in ipairs(ns.GEAR_SLOTS) do
        local id = GetInventoryItemID("player", s[1])
        if id then out[s[1]] = id end
    end
    return out
end

function gear.bags()
    local out = {}
    if not (C_Container and C_Container.GetContainerNumSlots) then return out end
    for bag = 0, 4 do
        for slot = 1, C_Container.GetContainerNumSlots(bag) or 0 do
            local info = C_Container.GetContainerItemInfo(bag, slot)
            if info and info.itemID then
                local _, _, _, equipLoc = C_Item.GetItemInfoInstant(info.itemID)
                if equipLoc and ns.EQUIP_SLOTS[equipLoc] then out[#out + 1] = {id = info.itemID, equipLoc = equipLoc} end
            end
        end
    end
    return out
end

function gear.following()
    local db = G.db()
    local id = db.follow[G.me()]
    return id and db.lists[id] or nil
end

-- The game's Encounter Journal, when this client has one.
local function ejApi()
    if not (EJ_GetNumTiers and EJ_SelectTier and EJ_GetInstanceByIndex and EJ_SelectInstance and EJ_GetEncounterInfoByIndex
        and EJ_SelectEncounter and EJ_GetNumLoot and C_EncounterJournal and C_EncounterJournal.GetLootInfoByIndex) then return nil end
    return {
        tiers = function() return EJ_GetNumTiers() or 0 end,
        instances = function(tier, raid)
            EJ_SelectTier(tier)
            local out, i = {}, 1
            while true do
                local id, name = EJ_GetInstanceByIndex(i, raid)
                if not id then break end
                out[#out + 1] = {id = id, name = name}
                i = i + 1
            end
            return out
        end,
        encounters = function(instanceID)
            EJ_SelectInstance(instanceID)
            local out, i = {}, 1
            while true do
                local name, _, encounterID = EJ_GetEncounterInfoByIndex(i, instanceID)
                if not name then break end
                out[#out + 1] = {id = encounterID, name = name}
                i = i + 1
            end
            return out
        end,
        loot = function(encounterID)
            EJ_SelectEncounter(encounterID)
            if EJ_SetLootFilter then EJ_SetLootFilter(0, 0) end
            local out = {}
            for i = 1, EJ_GetNumLoot() or 0 do
                local info = C_EncounterJournal.GetLootInfoByIndex(i)
                if info and info.itemID then out[#out + 1] = info.itemID end
            end
            return out
        end,
    }
end

-- Item sources from the game's Encounter Journal: index, count (empty where the client has none).
function gear.encounterJournal()
    local ej = ejApi()
    if not ej then return {}, 0 end
    local ok, index, count = pcall(ns.buildEJIndex, ej)
    if not ok then return {}, 0 end
    G.db().ejIndex = index
    return index, count
end

-- Find sources: AtlasLoot's loot tables and the Encounter Journal (see IntegrationsUI.lua).
function gear.lookUpSources()
    if ns.integrations then return ns.integrations.lookUpSources(false) end
    local _, count = gear.encounterJournal()
    G.say(count > 0 and ("found the sources of %d items in the Encounter Journal."):format(count)
        or "this client has no Encounter Journal; item sources come from the BiS list's notes and guild crafters.")
    G.refreshAll()
    return count
end

-- Share this character's needs when they change.
function gear.shareNeeds(force)
    local db = G.db()
    local list = gear.following()
    if not list then return end
    local needs = ns.gearNeeds(list, gear.equipped(), gear.bags())
    local text = G.lib.needsText(list.class, list.spec, list.id, needs)
    if not force and db.lastNeeds == text then return end
    db.lastNeeds = text
    G.lib.receive(text, G.me())
    if db.settings.shareNeeds and G.sync then pcall(G.sync.shareBlob, text) end
end

-- Loot seen by this character (or announced in chat): tell who in the guild needs it.
local alerted = {}
function gear.lootSeen(itemIDs)
    if not G.db().settings.lootAlerts then return end
    for _, a in ipairs(ns.lootAlerts(itemIDs, G.lib, G.me())) do
        local now = G.now()
        if not alerted[a.itemID] or now - alerted[a.itemID] > 60 then
            alerted[a.itemID] = now
            G.say(("%s is on the BiS list of %s."):format(gear.itemName(a.itemID), table.concat(a.names, ", ")))
        end
    end
end

-- ---------------------------------------------------------------------------------------------
-- Screens.

local function rowFrame(parent, i, y0, height)
    local r = CreateFrame("Button", nil, parent, "BackdropTemplate")
    r:SetSize(696, height)
    r:SetPoint("TOPLEFT", 6, y0 - (i - 1) * (height + 2))
    U.skin(r, C.bg)
    r:SetScript("OnEnter", function(self)
        if self.itemID then
            GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
            GameTooltip:SetItemByID(self.itemID)
            GameTooltip:Show()
        end
    end)
    r:SetScript("OnLeave", function() GameTooltip:Hide() end)
    return r
end

local function myGearPage(page)
    local box = CreateFrame("Frame", nil, page, "BackdropTemplate")
    box:SetAllPoints()
    U.skin(box)
    local head = U.text(box, "", "GameFontNormal", 10, -10)
    head:SetWidth(470)
    U.button(box, "Share my needs", 110, 480, -6, function() gear.shareNeeds(true); G.say("your needs are shared with the guild.") end)
    U.button(box, "Find sources", 100, 594, -6, function() gear.lookUpSources() end)
    local rows = {}
    for i, s in ipairs(ns.GEAR_SLOTS) do
        local r = rowFrame(box, i, -34, 21)
        r.slot = U.text(r, s[2], "GameFontNormalSmall", 6, -4)
        r.item = U.text(r, "", "GameFontHighlightSmall", 80, -4)
        r.item:SetWidth(200)
        r.status = U.text(r, "", "GameFontHighlightSmall", 286, -4)
        r.status:SetWidth(410)
        rows[i] = r
    end
    G.setRefresher("gear", function()
        local list = gear.following()
        head:SetText(list and ("Following: %s (%s %s), by %s"):format(list.name, list.class, list.spec, list.author or "?")
            or "Not following a BiS list yet: choose one under BiS lists, or make your own.")
        local report = ns.gearReport(list, gear.equipped(), gear.bags(), gear.statsOf)
        local ej = G.db().sourceIndex or G.db().ejIndex
        for i, row in ipairs(report) do
            local r = rows[i]
            r.itemID = row.current
            r.item:SetText(row.current and (STATUS_COLOR[row.status] .. gear.itemName(row.current) .. "|r") or "|cff8f8a80(empty)|r")
            local parts = {}
            if row.status == "bis" then parts[#parts + 1] = "BiS"
            elseif row.status == "alt" then parts[#parts + 1] = "Choice " .. row.rank .. " on the list" end
            if row.target then
                local src = ns.itemSources(row.target, list, ej, G.lib)
                local onAlts, holders = 0, {}
                if not row.owned and ns.altsUI then onAlts, holders = ns.altsUI.others(row.target) end
                parts[#parts + 1] = (row.owned and "In your bags: " or "Aim for: ") .. gear.itemName(row.target)
                    .. (#src > 0 and (" (" .. src[1] .. ")") or "")
                    .. (onAlts > 0 and ("  |cff6fa8ff(on %s)|r"):format(holders[1].name) or "")
            end
            if row.bagUpgrade then parts[#parts + 1] = ("|cff6fa8ffBetter in bags: %s (+%.1f)|r"):format(gear.itemName(row.bagUpgrade), row.gain) end
            if row.status == "none" and #parts == 0 then parts[#parts + 1] = "|cff8f8a80Not on the list|r" end
            r.status:SetText(table.concat(parts, "  ·  "))
        end
    end)
end

local function listsPage(page)
    local left = CreateFrame("Frame", nil, page, "BackdropTemplate")
    left:SetPoint("TOPLEFT")
    left:SetSize(250, 474)
    U.skin(left)
    local classCheck = U.check(left, "All classes", 6, -6, function() return gear.allClasses end, function(v) gear.allClasses = v end)
    U.button(left, "New list", 110, 132, -6, function()
        local db = G.db()
        local list = ns.newList(gear.myClass() .. " list", gear.myClass(), "", G.me(), G.now())
        list.id = G.lib.newID()
        db.lists[list.id] = list
        gear.selected, gear.editing = list.id, list.id
        G.showPage("bis-edit")
    end)
    local rows = {}
    for i = 1, 17 do
        local r = CreateFrame("Button", nil, left, "BackdropTemplate")
        r:SetSize(238, 22)
        r:SetPoint("TOPLEFT", 6, -34 - (i - 1) * 24)
        U.skin(r, C.bg)
        r.text = U.text(r, "", "GameFontHighlightSmall", 6, -5)
        r.text:SetWidth(228)
        r:SetScript("OnClick", function(self) gear.selected = self.id; G.refreshAll() end)
        rows[i] = r
    end
    local right = CreateFrame("Frame", nil, page, "BackdropTemplate")
    right:SetPoint("TOPLEFT", 256, 0)
    right:SetSize(452, 474)
    U.skin(right)
    local info = U.text(right, "", "GameFontHighlightSmall", 10, -10)
    info:SetWidth(432)
    info:SetSpacing(2)
    local follow = U.button(right, "Follow this list", 130, 10, -440, function()
        local db = G.db()
        db.follow[G.me()] = gear.selected
        gear.shareNeeds(true)
        G.refreshAll()
    end)
    local copy = U.button(right, "Edit a copy", 100, 146, -440, function()
        local db = G.db()
        local src = db.lists[gear.selected]
        if not src then return end
        local list = ns.decodeList(select(2, ns.unpack(ns.encodeList(src))))
        list.id, list.author, list.at, list.name = G.lib.newID(), G.me(), G.now(), (src.name .. " (copy)"):sub(1, 48)
        db.lists[list.id] = list
        gear.selected, gear.editing = list.id, list.id
        G.showPage("bis-edit")
    end)
    local edit = U.button(right, "Edit", 60, 252, -440, function() gear.editing = gear.selected; G.showPage("bis-edit") end)
    local remove = U.button(right, "Withdraw", 90, 318, -440, function()
        local db = G.db()
        local list = db.lists[gear.selected]
        if not list then return end
        local text = G.lib.removal("bis", list.id)
        db.lists[list.id], db.removed[list.id] = nil, G.now()
        if G.sync then pcall(G.sync.shareBlob, text) end
        G.say("removed " .. list.name .. " from the guild's lists.")
        gear.selected = nil
        G.refreshAll()
    end)
    U.button(right, "Export list", 90, 10, -414, function()
        local list = G.db().lists[gear.selected]
        if list then G.textPopup("Copy this BiS list (Ctrl+C)", ns.encodeList(list)) end
    end)
    U.button(right, "Import list", 90, 106, -414, function()
        G.textPopup("Paste a BiS list", "", function(t)
            local kind, list = G.lib.receive(t, G.me())
            if kind == "bis" then gear.selected = list.id; G.say("imported " .. list.name .. ".") else G.say("that is not a BiS list.") end
            G.refreshAll()
        end)
    end)
    G.setRefresher("bis-lists", function()
        classCheck:SetChecked(gear.allClasses)
        local lists = G.lib.sortedLists(not gear.allClasses and gear.myClass() or nil)
        local followed = G.db().follow[G.me()]
        for i, r in ipairs(rows) do
            local l = lists[i]
            if l then
                r.id = l.id
                r.text:SetText((l.id == followed and "|cff6fd66f> |r" or "") .. l.name .. "  |cff8f8a80" .. l.class .. " " .. l.spec .. "|r")
                local on = l.id == gear.selected
                r:SetBackdropColor(on and C.blood[1] or C.bg[1], on and C.blood[2] or C.bg[2], on and C.blood[3] or C.bg[3], 1)
                r:Show()
            else r:Hide() end
        end
        local list = gear.selected and G.db().lists[gear.selected]
        for _, b in ipairs({follow, copy, edit, remove}) do b:SetShown(list ~= nil) end
        if not list then info:SetText(#lists == 0 and "No BiS lists for this class yet. Make one with New list, or tick All classes." or "Choose a list."); return end
        local mine = ns.sameName(list.author, G.me())
        edit:SetShown(mine)
        remove:SetShown(mine or G.isCouncilMe())
        remove:SetText(mine and "Withdraw" or "Remove")
        local lines = {("|cffffd100%s|r  %s %s, by %s"):format(list.name, list.class, list.spec, list.author or "?")}
        if list.note ~= "" then lines[#lines + 1] = list.note end
        local w = {}
        for _, st in ipairs(ns.STATS) do if list.weights[st[1]] then w[#w + 1] = st[2] .. " " .. list.weights[st[1]] end end
        lines[#lines + 1] = "Weights: " .. (#w > 0 and table.concat(w, ", ") or "none")
        for _, s in ipairs(ns.GEAR_SLOTS) do
            local items = list.slots[s[1]]
            if items and #items > 0 then
                local names = {}
                for k, id in ipairs(items) do if k <= 3 then names[#names + 1] = gear.itemName(id) end end
                lines[#lines + 1] = ("|cffd9b25a%s|r: %s"):format(s[2], table.concat(names, ", ") .. (#items > 3 and " ..." or ""))
            end
        end
        info:SetText(table.concat(lines, "\n"))
    end)
end

local function editPage(page)
    local box = CreateFrame("Frame", nil, page, "BackdropTemplate")
    box:SetAllPoints()
    U.skin(box)
    local none = U.text(box, "Choose one of your lists under BiS lists and press Edit, or make a New list.", "GameFontNormal", 10, -10)
    local body = CreateFrame("Frame", nil, box)
    body:SetAllPoints()
    local function list() return gear.editing and G.db().lists[gear.editing] end
    U.text(body, "Name", "GameFontNormalSmall", 10, -10)
    local name = U.edit(body, 170, 50, -6, function(v) local l = list(); if l then l.name = ns.cleanName(v) or l.name end end)
    local classBtn = U.button(body, "", 90, 236, -6, function()
        local l = list(); if not l then return end
        for i, c in ipairs(ns.CLASSES) do if c == l.class then l.class = ns.CLASSES[i % #ns.CLASSES + 1]; break end end
        G.refreshAll()
    end)
    U.text(body, "Spec", "GameFontNormalSmall", 336, -10)
    local spec = U.edit(body, 110, 368, -6, function(v) local l = list(); if l then l.spec = ns.cleanName(v) or "" end end)
    U.text(body, "Note", "GameFontNormalSmall", 10, -34)
    local note = U.edit(body, 600, 50, -30, function(v) local l = list(); if l then l.note = tostring(v):sub(1, 300) end end)
    -- Slots: paste item links (shift-click items) or item numbers, best first.
    U.text(body, "Items per slot, best first (shift-click items in, or type item numbers):", "GameFontNormalSmall", 10, -58)
    local slotBoxes = {}
    for i, s in ipairs(ns.GEAR_SLOTS) do
        local col, rowN = (i - 1) % 2, math.floor((i - 1) / 2)
        local x, y = 10 + col * 350, -76 - rowN * 24
        U.text(body, s[2], "GameFontHighlightSmall", x, y - 4)
        slotBoxes[s[1]] = U.edit(body, 250, x + 70, y, function(v)
            local l = list(); if not l then return end
            local ids = ns.itemIDsFrom(v)
            l.slots[s[1]] = #ids > 0 and ids or nil
        end)
        slotBoxes[s[1]].udlLinks = true   -- shift-clicked item links land here
        slotBoxes[s[1]]:SetMaxLetters(0)
    end
    -- Stat weights.
    U.text(body, "Stat weights (how much each point is worth; blank for none):", "GameFontNormalSmall", 10, -300)
    local weightBoxes = {}
    for i, st in ipairs(ns.STATS) do
        local col, rowN = (i - 1) % 6, math.floor((i - 1) / 6)
        local x, y = 10 + col * 116, -318 - rowN * 24
        U.text(body, st[1], "GameFontHighlightSmall", x, y - 4)
        weightBoxes[st[1]] = U.edit(body, 50, x + 44, y, function(v)
            local l = list(); if not l then return end
            l.weights[st[1]] = tonumber(v)
        end)
    end
    U.button(body, "Save and publish", 140, 10, -440, function()
        local l = list(); if not l then return end
        -- Apply whatever is typed, even without Enter.
        l.name = ns.cleanName(name:GetText()) or l.name
        l.spec = ns.cleanName(spec:GetText()) or ""
        l.note = tostring(note:GetText()):sub(1, 300)
        for slot, b in pairs(slotBoxes) do local ids = ns.itemIDsFrom(b:GetText()); l.slots[slot] = #ids > 0 and ids or nil end
        for code, b in pairs(weightBoxes) do l.weights[code] = tonumber(b:GetText()) end
        l.at, l.author = G.now(), G.me()
        local text = ns.encodeList(l)
        local ok, err = true, nil
        if G.sync then ok, err = pcall(G.sync.shareBlob, text) end
        G.say(ok and (l.name .. " is published to the guild.") or tostring(err))
        gear.shareNeeds(true)
        G.refreshAll()
    end)
    U.button(body, "Back to lists", 110, 156, -440, function() G.showPage("bis-lists") end)
    G.setRefresher("bis-edit", function()
        local l = list()
        local mine = l and ns.sameName(l.author, G.me())
        body:SetShown(mine and true or false)
        none:SetShown(not mine)
        if not mine then return end
        if not name:HasFocus() then name:SetText(l.name) end
        classBtn:SetText(l.class)
        if not spec:HasFocus() then spec:SetText(l.spec) end
        if not note:HasFocus() then note:SetText(l.note or "") end
        for slot, b in pairs(slotBoxes) do
            if not b:HasFocus() then
                local ids = {}
                for k, id in ipairs(l.slots[slot] or {}) do ids[k] = tostring(id) end
                b:SetText(table.concat(ids, ", "))
            end
        end
        for code, b in pairs(weightBoxes) do if not b:HasFocus() then b:SetText(l.weights[code] and tostring(l.weights[code]) or "") end end
    end)
end

local function needsPage(page)
    local box = CreateFrame("Frame", nil, page, "BackdropTemplate")
    box:SetAllPoints()
    U.skin(box)
    U.text(box, "What guild members still need from their BiS lists, and who can make it.", "GameFontNormal", 10, -10)
    local scroll = CreateFrame("ScrollFrame", nil, box, "UIPanelScrollFrameTemplate")
    scroll:SetPoint("TOPLEFT", 10, -34)
    scroll:SetPoint("BOTTOMRIGHT", -30, 10)
    local content = CreateFrame("Frame", nil, scroll)
    content:SetSize(660, 10)
    scroll:SetScrollChild(content)
    local body = U.text(content, "", "GameFontHighlightSmall", 0, 0)
    body:SetWidth(660)
    body:SetSpacing(2)
    G.setRefresher("needs", function()
        local db = G.db()
        local members = {}
        for name in pairs(db.needs) do members[#members + 1] = name end
        table.sort(members)
        local myCrafts = db.crafters[G.me()] or {}
        local lines = {}
        for _, member in ipairs(members) do
            local n = db.needs[member]
            local items = {}
            for id in pairs(n.items) do
                local craft = ""
                for _, p in pairs(myCrafts) do if p.items[id] then craft = " |cff6fd66f(you can make this)|r" end end
                local others = G.lib.craftersOf(id)
                if craft == "" and #others > 0 then craft = " |cff8f8a80(crafted by " .. others[1].name .. ")|r" end
                items[#items + 1] = gear.itemName(id) .. craft
            end
            table.sort(items)
            if #items > 0 then
                lines[#lines + 1] = ("|cffffd100%s|r |cff8f8a80%s %s|r: %s"):format(member, n.class or "", n.spec or "", table.concat(items, ", "))
            end
        end
        body:SetText(#lines > 0 and table.concat(lines, "\n") or "No needs shared yet. Members share theirs by following a BiS list.")
        content:SetHeight(math.max(10, body:GetStringHeight() + 10))
    end)
end

G.addModule("gear", "Gear")
G.addPage("gear", "gear", "My gear", myGearPage)
G.addPage("gear", "bis-lists", "BiS lists", listsPage)
G.addPage("gear", "bis-edit", "Edit list", editPage)
G.addPage("gear", "needs", "Guild needs", needsPage)
G.addSettings("Gear", {{"Tell me when loot others need drops", "lootAlerts"}, {"Share my gear needs with the guild", "shareNeeds"}})

-- Events.
local pending = false
local function soon()
    if pending then return end
    pending = true
    C_Timer.After(10, function() pending = false; gear.shareNeeds(false); G.refreshAll() end)
end
G.listen("PLAYER_EQUIPMENT_CHANGED", soon)
G.listen("BAG_UPDATE_DELAYED", soon)
-- Item details arrive from the server in bursts; refresh the open screen at most twice a second.
local refreshQueued = false
G.listen("GET_ITEM_INFO_RECEIVED", function()
    if refreshQueued or not (G.module == "gear" or G.module == "professions" or G.module == "macros") then return end
    refreshQueued = true
    C_Timer.After(0.5, function() refreshQueued = false; G.refreshAll() end)
end)
G.listen("LOOT_READY", function()
    local ids = {}
    for slot = 1, GetNumLootItems() or 0 do
        local link = GetLootSlotLink(slot)
        local id = G.readable(link) and link and tonumber(link:match("item:(%d+)"))
        if id then ids[#ids + 1] = id end
    end
    gear.lootSeen(ids)
end)
G.listen("CHAT_MSG_LOOT", function(msg)
    if not G.readable(msg) or not msg then return end
    local ids = {}
    for id in msg:gmatch("item:(%d+)") do ids[#ids + 1] = tonumber(id) end
    gear.lootSeen(ids)
end)
G.onLibrary(function(kind, entry, sender)
    if kind == "bis" and not ns.sameName(sender, G.me()) then
        G.say(("%s published a BiS list: %s (%s %s)."):format(sender, entry.name, entry.class, entry.spec))
    end
end)
G.onStart(function() C_Timer.After(15, function() gear.shareNeeds(false) end) end)

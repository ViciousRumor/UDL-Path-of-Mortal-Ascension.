-- Other addons in game: AtlasLoot's loot tables for item sources, TomTom's arrow to the next route
-- stop, the guild's information in item tooltips, and shift-clicked item links into Companion boxes.
local _, ns = ...
local G = ns.G

local integ = {}
ns.integrations = integ

-- ---------------------------------------------------------------------------------------------
-- AtlasLoot.

local function addonNames()
    local out = {}
    local n = C_AddOns and C_AddOns.GetNumAddOns and C_AddOns.GetNumAddOns() or 0
    for i = 1, n do
        local name = C_AddOns.GetAddOnInfo(i)
        if name then out[#out + 1] = name end
    end
    return out
end

function integ.atlasLootVersion()
    if not (AtlasLoot and AtlasLoot.ItemDB and AtlasLoot.ItemDB.Storage) then return nil end
    local version = "?"
    for _, name in ipairs(addonNames()) do
        if name:find("^AtlasLoot") and C_AddOns.IsAddOnLoaded(name) and not name:find("_") then
            version = name .. " " .. tostring(C_AddOns.GetAddOnMetadata(name, "Version") or "?")
        end
    end
    return version
end

-- Load AtlasLoot's data modules and index every item in them.
function integ.readAtlasLoot()
    if not (AtlasLoot and AtlasLoot.ItemDB and AtlasLoot.ItemDB.Storage) then return {}, 0 end
    for _, name in ipairs(ns.atlasLootModules(addonNames())) do
        local enabled = not C_AddOns.GetAddOnEnableState or C_AddOns.GetAddOnEnableState(name, UnitName("player")) ~= 0
        if enabled and not C_AddOns.IsAddOnLoaded(name) then pcall(C_AddOns.LoadAddOn, name) end
    end
    return ns.atlasLootIndex(AtlasLoot.ItemDB.Storage)
end

-- Item sources from AtlasLoot first, then the game's Encounter Journal.
function integ.lookUpSources(quiet)
    local db = G.db()
    local al, alCount = integ.readAtlasLoot()
    local ej, ejCount = {}, 0
    local gear = ns.gearUI
    if gear and gear.encounterJournal then ej, ejCount = gear.encounterJournal() end
    local merged, total = ns.mergeSources(al, ej, db.ejIndex)
    db.sourceIndex = merged
    db.sourceVersion = integ.atlasLootVersion()
    if not quiet then
        if alCount == 0 and ejCount == 0 then
            G.say("no AtlasLoot loot tables and no Encounter Journal here; sources come from BiS list notes and guild crafters.")
        else
            G.say(("item sources: %d from AtlasLoot, %d from the Encounter Journal (%d items in all)."):format(alCount, ejCount, total))
        end
    end
    G.refreshAll()
    return total, alCount, ejCount
end

-- ---------------------------------------------------------------------------------------------
-- TomTom.

local waypoints
function integ.waypoints()
    if not waypoints or not waypoints.available() then waypoints = ns.newWaypoints(TomTom) end
    return waypoints
end

function integ.tomtomFollowing()
    return G.db() and G.db().settings.tomtomRoute and integ.waypoints().available() or false
end
G.tomtomFollowing = integ.tomtomFollowing

-- Keep TomTom's arrow on the next stop of the route shown in this zone.
function integ.followRoute()
    local wp = integ.waypoints()
    if not integ.tomtomFollowing() then if wp.current.route then wp.clear("route") end return end
    local mapID, px, py = G.playerPosition()
    local route = mapID and G.activeRoute(mapID)
    if not route or #route.points < 2 then wp.clear("route"); return end
    local i = ns.nextPoint(G.store, route, px, py)
    local p = route.points[i]
    wp.set("route", route.map, p.x, p.y, ("%s, stop %d of %d"):format(route.name, i, #route.points))
end

function G.tomtomAllStops(route)
    local wp = integ.waypoints()
    if not wp.available() then G.say("TomTom is not loaded."); return end
    if #route.points == 0 then G.say("build the route first."); return end
    local n = wp.setAll("stops", route.map, route.points, route.name)
    G.say(("%d waypoints in TomTom for %s. /udlc way clear removes them."):format(n, route.name))
end

-- ---------------------------------------------------------------------------------------------
-- Item tooltips.

function integ.tooltipLines(itemID, itemName)
    local db = G.db()
    if not (db and G.lib and db.settings.tooltips) then return {} end
    local s = db.settings
    return ns.tooltipLines(itemID, itemName, {
        list = ns.gearUI and ns.gearUI.following(), lib = G.lib, sources = db.sourceIndex or db.ejIndex,
        nodes = db.nodes, me = G.me(), zoneName = G.mapName, maxNames = 3,
        alts = ns.altsUI and ns.altsUI.store and function(id) return ns.altsUI.store.counts(id) end,
        show = {bis = true, needs = true, crafters = true, sources = s.tooltipSources, gathered = s.tooltipGathered, alts = s.tooltipAlts},
    })
end

local function decorate(tooltip, itemID)
    if not itemID or not G.readable(itemID) then return end
    local name = C_Item and C_Item.GetItemInfo and C_Item.GetItemInfo(itemID)
    local ok, lines = pcall(integ.tooltipLines, itemID, name)
    if not ok then return end
    for _, l in ipairs(lines) do tooltip:AddLine(l[1], l[2], l[3], l[4], true) end
    if #lines > 0 and tooltip.Show then tooltip:Show() end
end
integ.decorate = decorate

function integ.hookTooltips()
    if TooltipDataProcessor and TooltipDataProcessor.AddTooltipPostCall and Enum and Enum.TooltipDataType then
        TooltipDataProcessor.AddTooltipPostCall(Enum.TooltipDataType.Item, function(tooltip, data)
            if data and G.readable(data.id) then decorate(tooltip, data.id) end
        end)
        return "post-call"
    elseif GameTooltip and GameTooltip.HookScript then
        local function onItem(tooltip)
            local _, link = tooltip:GetItem()
            local id = G.readable(link) and link and tonumber(link:match("item:(%d+)"))
            decorate(tooltip, id)
        end
        GameTooltip:HookScript("OnTooltipSetItem", onItem)
        if ItemRefTooltip then ItemRefTooltip:HookScript("OnTooltipSetItem", onItem) end
        return "script"
    end
end

-- ---------------------------------------------------------------------------------------------
-- Shift-clicked item links go into the Companion box being typed in (the game only fills chat boxes).

function integ.insertLink(link)
    local focus = GetCurrentKeyBoardFocus and GetCurrentKeyBoardFocus()
    if focus and focus.udlLinks and link and G.readable(link) then
        focus:Insert(link)
        return true
    end
end

function integ.hookLinks()
    if ChatEdit_InsertLink then hooksecurefunc("ChatEdit_InsertLink", integ.insertLink) end
    if ChatFrameUtil and ChatFrameUtil.InsertLink then hooksecurefunc(ChatFrameUtil, "InsertLink", integ.insertLink) end
end

-- ---------------------------------------------------------------------------------------------

G.addSettings("Other addons", {
    {"Guild information in item tooltips", "tooltips"},
    {"Drop sources in item tooltips", "tooltipSources"},
    {"Gathering zones in item tooltips", "tooltipGathered"},
    {"Your characters' counts in item tooltips", "tooltipAlts"},
    {"TomTom's arrow to the next route stop", "tomtomRoute"},
    {"Read AtlasLoot's loot tables when it updates", "readAtlasLoot"},
})

G.checkHooks = G.checkHooks or {}
table.insert(G.checkHooks, function()
    local al = integ.atlasLootVersion()
    local n = 0
    for _ in pairs(G.db().sourceIndex or {}) do n = n + 1 end
    return ("AtlasLoot: %s; item sources known: %d. TomTom: %s. Tooltips: %s."):format(al or "not loaded", n,
        integ.waypoints().available() and (G.db().settings.tomtomRoute and "following routes" or "loaded, not following") or "not loaded",
        integ.tooltipMode or "not hooked")
end)

G.onStart(function()
    integ.tooltipMode = integ.hookTooltips()
    integ.hookLinks()
    C_Timer.NewTicker(1, function() G.safe(integ.followRoute) end)
    -- Read AtlasLoot's tables a little after login when its version changed (they load on demand).
    C_Timer.After(30, function()
        local db = G.db()
        local version = integ.atlasLootVersion()
        if db.settings.readAtlasLoot and version and db.sourceVersion ~= version then integ.lookUpSources(true) end
    end)
end)

-- Slash: /udlc way [clear]
G.slash = G.slash or {}
G.slash.way = function(arg)
    local wp = integ.waypoints()
    if not wp.available() then G.say("TomTom is not loaded."); return end
    if arg == "clear" then wp.clear("route"); wp.clearGroup("stops"); G.say("Companion waypoints removed from TomTom."); return end
    local mapID = G.playerPosition()
    local route = mapID and G.activeRoute(mapID)
    if route then G.tomtomAllStops(route) else G.say("no route shown in this zone.") end
end

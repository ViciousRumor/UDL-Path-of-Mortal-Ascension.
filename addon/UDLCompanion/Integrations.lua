-- Working with other addons: AtlasLoot (where items drop), TomTom (an arrow to the next route stop),
-- and the guild's information in every item tooltip. Nothing here needs those addons; each part
-- is used only when the addon is loaded.
local _, ns = ...

-- ---------------------------------------------------------------------------------------------
-- AtlasLoot. AtlasLootClassic and its forks keep their loot tables in AtlasLoot.ItemDB.Storage:
-- module -> content (an instance, a faction, a PvP vendor) -> items = list of entries (a boss, a
-- vendor), each with a name and, per difficulty, rows {position, itemID}. Returns
-- index[itemID] = "Entry, Content" and how many items were found.
function ns.atlasLootIndex(storage)
    local index, count = {}, 0
    if type(storage) ~= "table" then return index, 0 end
    for moduleName, module in pairs(storage) do
        if type(module) == "table" and type(moduleName) == "string" then
            for key, content in pairs(module) do
                if type(key) == "string" and key:sub(1, 2) ~= "__" and type(content) == "table" and type(content.items) == "table" then
                    local contentName = key
                    if type(content.GetName) == "function" then
                        local ok, name = pcall(content.GetName, content, true)
                        if ok and type(name) == "string" and name ~= "" then contentName = name end
                    elseif type(content.name) == "string" then
                        contentName = content.name
                    end
                    contentName = contentName:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")
                    for _, entry in ipairs(content.items) do
                        if type(entry) == "table" then
                            local entryName = type(entry.name) == "string" and entry.name or nil
                            for diff, rows in pairs(entry) do
                                if type(diff) == "number" and type(rows) == "table" then
                                    for _, row in ipairs(rows) do
                                        local itemID = type(row) == "table" and row[2]
                                        if type(itemID) == "number" and itemID > 0 and not index[itemID] then
                                            local where = entryName and (entryName .. ", " .. contentName) or contentName
                                            index[itemID] = where:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")
                                            count = count + 1
                                        end
                                    end
                                end
                            end
                        end
                    end
                end
            end
        end
    end
    return index, count
end

-- Merge source indexes; earlier ones win.
function ns.mergeSources(...)
    local out, count = {}, 0
    for i = 1, select("#", ...) do
        local t = select(i, ...)
        for id, where in pairs(t or {}) do
            if not out[id] then out[id] = where; count = count + 1 end
        end
    end
    return out, count
end

-- AtlasLoot's data modules, loaded on demand: names of installed addons that hold loot tables.
ns.ATLASLOOT_DATA = {"DungeonsAndRaids", "Factions", "PvP", "Collections", "Crafting"}
function ns.atlasLootModules(addonNames)
    local out = {}
    for _, name in ipairs(addonNames) do
        if name:find("^AtlasLoot") then
            for _, part in ipairs(ns.ATLASLOOT_DATA) do
                if name:find(part, 1, true) then out[#out + 1] = name; break end
            end
        end
    end
    table.sort(out)
    return out
end

-- ---------------------------------------------------------------------------------------------
-- TomTom. One waypoint per purpose ("route", say): setting a new one removes the old.
-- api: the TomTom addon object (AddWaypoint, RemoveWaypoint, SetCrazyArrow).
function ns.newWaypoints(api)
    local wp = {current = {}}
    function wp.available() return api and type(api.AddWaypoint) == "function" end
    function wp.set(purpose, mapID, x, y, title)
        if not wp.available() then return nil end
        local cur = wp.current[purpose]
        if cur and cur.mapID == mapID and math.abs(cur.x - x) < 1e-6 and math.abs(cur.y - y) < 1e-6 then return cur.uid end
        wp.clear(purpose)
        local uid = api:AddWaypoint(mapID, x, y, {title = title, persistent = false, minimap = true, world = true, crazy = true, from = "UDL Companion"})
        if uid and api.SetCrazyArrow then pcall(api.SetCrazyArrow, api, uid, 5, title) end
        wp.current[purpose] = {uid = uid, mapID = mapID, x = x, y = y, title = title}
        return uid
    end
    function wp.clear(purpose)
        local cur = wp.current[purpose]
        if cur and cur.uid and api and api.RemoveWaypoint then pcall(api.RemoveWaypoint, api, cur.uid) end
        wp.current[purpose] = nil
    end
    -- Every stop of a route as waypoints (purpose "stops"), replacing any set before.
    function wp.setAll(purpose, mapID, points, title)
        if not wp.available() then return 0 end
        for _, cur in pairs(wp.current) do
            if cur.group == purpose and cur.uid and api.RemoveWaypoint then pcall(api.RemoveWaypoint, api, cur.uid) end
        end
        for key, cur in pairs(wp.current) do if cur.group == purpose then wp.current[key] = nil end end
        for i, p in ipairs(points) do
            local uid = api:AddWaypoint(mapID, p.x, p.y, {title = ("%s, stop %d"):format(title, i), persistent = false, minimap = true, world = true, crazy = false, from = "UDL Companion"})
            wp.current[purpose .. i] = {uid = uid, mapID = mapID, x = p.x, y = p.y, group = purpose}
        end
        return #points
    end
    function wp.clearGroup(purpose)
        for key, cur in pairs(wp.current) do
            if cur.group == purpose then
                if cur.uid and api and api.RemoveWaypoint then pcall(api.RemoveWaypoint, api, cur.uid) end
                wp.current[key] = nil
            end
        end
    end
    return wp
end

-- ---------------------------------------------------------------------------------------------
-- Item tooltips: what the guild knows about an item.
-- ctx: {list = the BiS list followed, lib, sources = index, nodes = db.nodes, me, zoneName(mapID), maxNames,
-- show = {bis, needs, crafters, sources, gathered}}
-- Returns lines {text, r, g, b}.
local BONE, GREEN, GOLD, BLUE, GREY = {0.91, 0.86, 0.76}, {0.45, 0.85, 0.45}, {0.95, 0.75, 0.3}, {0.45, 0.7, 1}, {0.62, 0.58, 0.5}

local function names(list, max)
    max = max or 3
    if #list <= max then return table.concat(list, ", ") end
    local shown = {}
    for i = 1, max do shown[i] = list[i] end
    return table.concat(shown, ", ") .. (" and %d more"):format(#list - max)
end

-- Which node names give an item (herbs by the same name; ore through its vein).
function ns.nodesForItem(itemName)
    local out = {itemName}
    for node, ore in pairs(ns.ORE_FROM_NODE or {}) do if ore == itemName then out[#out + 1] = node end end
    return out
end

function ns.tooltipLines(itemID, itemName, ctx)
    local lines = {}
    local function add(text, c) lines[#lines + 1] = {text, c[1], c[2], c[3]} end
    if not itemID then return lines end
    local max = ctx.maxNames or 3
    -- The list this character follows.
    local list = ctx.list
    if list and ctx.show.bis then
        local found
        for _, s in ipairs(ns.GEAR_SLOTS) do
            for rank, id in ipairs(list.slots[s[1]] or {}) do
                if id == itemID then found = {slot = s[2], rank = rank}; break end
            end
            if found then break end
        end
        if found then
            add(("UDL: BiS for you, %s%s (%s)"):format(found.slot, found.rank > 1 and (", choice " .. found.rank) or "", list.name), GREEN)
        end
    end
    -- Guild members who need it.
    if ctx.lib and ctx.show.needs then
        local who = {}
        for _, n in ipairs(ctx.lib.whoNeeds(itemID)) do if not ns.sameName(n, ctx.me) then who[#who + 1] = n end end
        if #who > 0 then add("UDL: Needed by " .. names(who, max), GOLD) end
    end
    -- Guild members who make it.
    if ctx.lib and ctx.show.crafters then
        local makers = {}
        for _, c in ipairs(ctx.lib.craftersOf(itemID)) do makers[#makers + 1] = ns.sameName(c.name, ctx.me) and "you" or c.name end
        if #makers > 0 then add("UDL: Crafted by " .. names(makers, max), BLUE) end
    end
    -- Your characters (this account only).
    if ctx.alts and ctx.show.alts then
        local holders = ctx.alts(itemID)
        if #holders > 0 then
            local parts, total = {}, 0
            for i, h in ipairs(holders) do
                total = total + h.total
                if i <= max + 1 then
                    local where = {}
                    for _, place in ipairs(ns.ITEM_PLACES or {}) do if h.places[place] then where[#where + 1] = place end end
                    parts[#parts + 1] = ("%s %d (%s)"):format(h.name, h.total, table.concat(where, ", "))
                end
            end
            add(("UDL: Your characters: %s%s"):format(table.concat(parts, ", "), #holders > max + 1 and " ..." or "")
                .. (#holders > 1 and ("  [%d]"):format(total) or ""), BLUE)
        end
    end
    -- Where it drops.
    if ctx.sources and ctx.show.sources and ctx.sources[itemID] then add("UDL: Drops from " .. ctx.sources[itemID], BONE) end
    -- Where the guild gathers it.
    if ctx.nodes and ctx.show.gathered and itemName then
        local byZone, wanted = {}, {}
        for _, node in ipairs(ns.nodesForItem(itemName)) do wanted[node] = true end
        for _, kind in ipairs({"herb", "ore"}) do
            for mapID, zone in pairs(ctx.nodes[kind] or {}) do
                for _, rec in pairs(zone) do
                    if rec.src == "seen" and rec.n and wanted[rec.n] then byZone[mapID] = (byZone[mapID] or 0) + 1 end
                end
            end
        end
        local zones = {}
        for mapID, n in pairs(byZone) do zones[#zones + 1] = {mapID = mapID, n = n} end
        table.sort(zones, function(a, b) if a.n ~= b.n then return a.n > b.n end return a.mapID < b.mapID end)
        if #zones > 0 then
            local parts = {}
            for i, z in ipairs(zones) do
                if i <= max then parts[#parts + 1] = ("%s (%d)"):format(ctx.zoneName and ctx.zoneName(z.mapID) or ("Map " .. z.mapID), z.n) end
            end
            add("UDL: Gathered by the guild in " .. table.concat(parts, ", ") .. (#zones > max and " ..." or ""), GREY)
        end
    end
    return lines
end

-- ---------------------------------------------------------------------------------------------
-- Black Ledger evidence. The Companion adds entries to the member's Black Ledger game log; the
-- member may attach them to deed evidence, and Inner Council judges. A delivery is logged with the
-- same words by both sides of the trade, so either side's addon can answer Inner Council's witness question.

-- A survey find: only while the zone and kind is not yet confirmed (the fifth find confirms it).
function ns.surveyLog(kind, zoneName, nodeName, seenAfter)
    if not seenAfter or seenAfter > ns.CONFIRMED_AT then return nil end
    local label = ns.KIND_LABEL[kind] or kind
    if seenAfter == ns.CONFIRMED_AT then
        return ("Survey: %s confirmed in %s (%d guild finds)"):format(label, zoneName, seenAfter)
    end
    return ("Survey: found %s in %s (%s %d of %d)"):format(nodeName or label, zoneName, label:lower(), seenAfter, ns.CONFIRMED_AT)
end

function ns.deliveryLog(itemName, giver, receiver)
    return ("Delivered [%s] from %s to %s"):format(itemName, ns.shortName(giver), ns.shortName(receiver))
end

function ns.craftLog(itemName, needers)
    return ("Crafted [%s], needed by %s"):format(itemName, names(needers, 3))
end

-- A finished trade: which items count. given/received: lists of {id, name}; whoNeeds(itemID) -> names;
-- myNeeds = {itemID = true}. Returns log entries {detail, witness}.
function ns.tradeLogs(given, received, partner, me, whoNeeds, myNeeds)
    local out = {}
    for _, item in ipairs(given or {}) do
        for _, n in ipairs(whoNeeds(item.id)) do
            if ns.sameName(n, partner) then out[#out + 1] = {detail = ns.deliveryLog(item.name, me, partner), witness = partner}; break end
        end
    end
    for _, item in ipairs(received or {}) do
        if myNeeds and myNeeds[item.id] then out[#out + 1] = {detail = ns.deliveryLog(item.name, partner, me), witness = partner} end
    end
    return out
end

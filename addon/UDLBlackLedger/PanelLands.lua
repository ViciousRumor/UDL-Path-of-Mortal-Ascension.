local addonName, ns = ...
setfenv(1, ns.panelEnv)

-- The Black Ledger panel: World and leveling (0.189.0, Lands.lua). Function definitions only. See PanelStart.lua.

function G.ldOn(key) return db ~= nil and db.ui ~= nil and G.featureOn(key) end
function G.ldLevel() return G.practice and G.practice.ldLevel or G.intelLevel("player") or 1 end
function G.ldLevelOf(name)   -- a guild member's level, as the roster has it
    if G.practice and G.practice.ldLevels and G.practice.ldLevels[ns.lowName(name)] then return G.practice.ldLevels[ns.lowName(name)] end
    if ns.sameName(name, me) then return G.ldLevel() end
    local m = roster[ns.shortName(name)]
    return m and tonumber(m.level)
end
function G.ldSide()
    local ok, side = pcall(UnitFactionGroup, "player")
    return ok and G.readable(side) and side or nil
end
function G.ldBusy() return G.inCombat or (InCombatLockdown and InCombatLockdown()) or G.inInstance() or false end
-- Lines a screen puts above what it already says. go[text] = {fn, words of the click, tip, a second small button}.
function G.ldDraw(details, rows, go, text, link)
    if text and text ~= "" then rows[#rows+1] = text end
    return details(table.concat(rows, "\n"), function(t, seg)
        local g = go[t]
        if g then return g[1], g[2], g[3], g[4] end
        if link then return link(t, seg) end
    end)
end
-- Draw a screen's older part without showing it yet: its text and its clicks come back.
function G.ldCatch(name, fn)
    local real, text, link = G[name], nil, nil
    G[name] = function(t, l) text, link = t, l end
    local ok, err = pcall(fn)
    G[name] = real
    if not ok then error(err, 0) end
    return text, link
end
function G.ldRow(rows, go, text, click)
    text = safeText(text)
    rows[#rows+1] = "\226\128\162 " .. text
    go[text] = click
end

-- The world's zones, as the game lists them: {map, name, lo, hi}, the levels only where the game gives them. --------------
function G.ldZones()
    if G.practice then return ns.LAND_SAMPLE end
    if G.ldZoneList then return G.ldZoneList end
    if not (C_Map and C_Map.GetMapChildrenInfo) then return {} end
    local root = 947
    if C_Map.GetFallbackWorldMapID then
        local ok, id = pcall(C_Map.GetFallbackWorldMapID)
        if ok and G.readable(id) and tonumber(id) then root = id end
    end
    local ok, list = pcall(C_Map.GetMapChildrenInfo, root, Enum and Enum.UIMapType and Enum.UIMapType.Zone or 3, true)
    if not (ok and type(list) == "table") then return {} end
    local out, have, levels = {}, {}, 0
    table.sort(list, function(a, b) return (tonumber(a.mapID) or 0) < (tonumber(b.mapID) or 0) end)
    for _, m in ipairs(list) do
        if tonumber(m.mapID) and type(m.name) == "string" and m.name ~= "" and not have[m.name] then
            have[m.name] = true
            local z = {map = m.mapID, name = m.name}
            local fine, lo, hi = pcall(C_Map.GetMapLevels or function() end, m.mapID)
            if fine and G.readable(lo) and G.readable(hi) and tonumber(lo) and tonumber(hi) and hi > 0 then z.lo, z.hi, levels = lo, hi, levels + 1 end
            out[#out+1] = z
        end
    end
    if #out == 0 then return out end
    G.ldZoneList, G.can.worldZones, G.can.worldLevels = out, #out, levels
    return out
end
function G.ldZoneNamed(map)
    for _, z in ipairs(G.ldZones()) do if tostring(z.map) == tostring(map) then return z.name end end
    local ok, info = pcall(C_Map and C_Map.GetMapInfo or function() end, tonumber(map))
    return ok and type(info) == "table" and info.name or "Map " .. tostring(map)
end
function G.ldCheckLine()
    local zones = G.ldZones()
    if G.practice or #zones == 0 then return "  World chart: the game gave no list of zones. Chart the world and the addon's own zone picks stay empty" end
    return ("  World chart: %d zones, levels for %d, uncovered pieces read in %d"):format(#zones, G.can.worldLevels or 0, G.can.worldPieces or 0)
end

-- Chart the world: a few zones each second, half a minute after login and after the map uncovers more. ------------------
function G.ldScan()
    if G.practice or not G.ldOn("chartworld") or not (C_MapExplorationInfo and C_MapExplorationInfo.GetExploredMapTextures) then G.ldScanning = nil return end
    local now = time()
    G.ldStart = G.ldStart or now
    local s = G.ldScanning
    if not s then
        if G.ldBusy() or now - G.ldStart < 30 or not (G.ldDirty or not G.ldScanned) then return end
        if G.ldScanned and now - G.ldScanned < 60 then return end
        s = {i = 0, z = {}, list = G.ldZones()}
        if #s.list == 0 then G.ldScanned = now return end
        G.ldScanning, G.ldDirty = s, nil
    end
    for _ = 1, 5 do
        s.i = s.i + 1
        local z = s.list[s.i]
        if not z then
            G.ldScanning, G.ldScanned = nil, now
            return G.ldKeep(s.z)
        end
        local ok, t = pcall(C_MapExplorationInfo.GetExploredMapTextures, z.map)
        local text = ok and G.readable(t) and type(t) == "table" and ns.chartText(t) or nil
        if text then s.z[tostring(z.map)] = text end
    end
end
function G.ldKeep(z)   -- what you have uncovered now. true when it is more than before
    local all, key, n, more = ns.pvePart(db, "charts"), ns.lowName(me), 0, false
    local c = all[key]
    for map, text in pairs(z) do n = n + 1; if not c or c.z[map] ~= text then more = true end end
    G.can.worldPieces = n
    if n == 0 then return false end
    if not c then c = {name = ns.shortName(me), at = 0, z = {}, done = {}}; all[key] = c end
    if more then
        c.z = z
        ns.chartTouch()
        G.ldUnsent = true
        if frame and frame:IsShown() and G.nav and G.nav.view == "guildmap" then refresh() end
    end
    return more
end
-- The guild hears it at login once in six hours, and half an hour after the last time while you uncover more.
function G.ldChartTell()
    if G.practice or not G.ldOn("chartworld") or not G.ldScanned or G.ldScanning or G.ldBusy() then return end
    local c, now = ns.chartOf(db, me), G.serverNow()
    if not c or now - c.at < 1800 or not (G.ldUnsent or not G.ldTold and now - c.at >= 6 * 3600) then return end
    G.pvePost("udl.chart", {z = c.z, done = c.done})
    G.ldTold, G.ldUnsent = true, nil
    return true
end
function G.ldChartHeard(info)
    for map in tostring(info.what):gmatch("%d+") do
        local z = ns.chartAll(db)[map]
        if z and z.first and ns.sameName(z.first, info.who) then
            G.alert("chartfirst", (info.own and "You are" or info.who .. " is") .. " first to finish " .. G.ldZoneNamed(map), {subject = map .. info.who})
        end
    end
end
function G.ldFinishAsk(map)
    local name = G.ldZoneNamed(map)
    return G.pveBox({key = "zonedone", title = name, line = "Is its whole map uncovered? Nothing may be hidden there.", rows = function()
        return {{buttons = {{"Yes, all of it", function() return G.ldFinish(map) end, true}, {"Not yet", function() return "Come back when the whole map is clear" end, true}}}}
    end})
end
function G.ldFinish(map)
    assert(G.ldOn("chartworld"), G.pveOffLine("chartworld"))
    map = tostring(map)
    local c, z = ns.chartOf(db, me), ns.chartZone(db, map, me)
    assert(c and z.can, "The guild knows pieces of this zone that you have not uncovered")
    local done, now = {[map] = G.serverNow()}, G.serverNow()
    for k, at in pairs(c.done) do done[k] = at end
    G.pvePost("udl.chart", {z = c.z, done = done, at = math.max(now, c.at + 1)})
    G.ldUnsent = nil
    local first = ns.chartAll(db)[map]
    return first and ns.sameName(first.first or "", me) and "You finished " .. G.ldZoneNamed(map) .. " first" or "You finished " .. G.ldZoneNamed(map)
end

-- Zone of the week ------------------------------------------------------------------------------------------------------------
function G.ldWeek(range) return ns.zoneOfWeek(db, G.ldZones(), range, G.serverNow(), G.ldSide()) end
function G.ldMyWeek()
    local range = ns.rangeOf(G.ldLevel())
    return G.ldWeek(range), range
end
function G.ldGoZone(w) return G.waypointTo({mapID = w.map, x = .5, y = .5, name = w.name}) and "The middle of " .. w.name .. " is marked" or "No mark could be set" end
function G.ldPaidLine()
    if not G.soulsOn() then return nil end
    local souls = ns.pveNum(db, "zoneSouls")
    if souls <= 0 then return nil end
    return ("%d of %d quests paid today, %s each"):format(ns.pvePaid(db, ns.ZONE_PAY, G.serverNow()), ns.pveNum(db, "zoneQuests"), ns.plural(souls, "Soul"))
end
function G.ldWeekRows(rows, go, only)
    if not G.ldOn("zoneweek") then return end
    local _, mine = G.ldMyWeek()
    rows[#rows+1] = "Zone of the week:"
    for i = 1, #ns.LEVEL_RANGES do
        if not only or i == mine then
            local w = G.ldWeek(i)
            local paid = w and i == mine and G.ldPaidLine()
            local text = "Levels " .. ns.rangeText(i) .. (i == mine and " (yours)" or "") .. ": " .. (w and w.name .. (w.by and ", picked by " .. w.by or "") or "none yet. Inner Council picks one") .. (paid and ". " .. paid or "")
            local see = w and w.map and {function() G.pveDo(G.ldGoZone, w) end, "Go there", "Marks the middle of the zone on your map"} or nil
            if G.pveIC() and not only then
                see = see or {function() G.pveDo(function() return "The map has no place for it yet" end) end, "Go there", "Marks the middle of the zone on your map"}
                see[4] = {text = "Change", run = function() G.ldPickBox(i) end, tip = "Pick another zone for these levels this week"}
            end
            local map = w and G.ldOn("chartworld") and (w.map or G.ztMap(nil, w.name))
            local t = map and ns.trophyOf(db, map)
            local left = t and not t.done and t.of > t.n and ns.plural(t.of - t.n, "rare") .. " left"
            if left and see and not see[4] then
                see[4] = G.ztClick(map)
                see[4].text = left
                left = nil
            end
            G.ldRow(rows, go, text, see)
            -- Go there and Change can already fill both spaces on the Council row.
            if left then G.ldRow(rows, go, w.name .. ": " .. left, G.ztRow(map)) end
        end
    end
    rows[#rows+1] = ""
end
function G.ldPick(range, zone)
    assert(G.pveIC(), "Inner Council picks the Zone of the week")
    local all, now = ns.pvePart(db, "zoneweek")[tostring(range)], G.serverNow()
    G.pvePost("udl.zone-week", {week = ns.resetWeekStart(now), range = range, map = zone and zone.map or 0, zone = zone and zone.name or "", at = math.max(now, all and all.at + 1 or 0)})
    G.boxHide("zonepick")
    return zone and ("Levels %s: %s this week"):format(ns.rangeText(range), zone.name) or "Levels " .. ns.rangeText(range) .. ": the addon picks again"
end
function G.ldPickBox(range)
    return G.pveBox({key = "zonepick", title = "Zone of the week", line = "For levels " .. ns.rangeText(range) .. ". Quests pay a few Souls. " .. ns.weekReset("zone"), rows = function()
        local out = {}
        for _, z in ipairs(ns.zonesFor(G.ldZones(), range)) do
            out[#out+1] = {text = ("%s, levels %d to %d"):format(z.name, z.lo, z.hi), buttons = {{"Pick", function() return G.ldPick(range, z) end}}}
        end
        out[#out+1] = {input = "Zone", hint = "Another zone", value = "", stay = true, ok = "Pick", fn = function()
            local typed = G.boxText("Zone"):gsub("^%s+", ""):gsub("%s+$", "")
            assert(#typed >= 3, "Type the zone's name")
            for _, z in ipairs(G.ldZones()) do if z.name:lower() == typed:lower() then return G.ldPick(range, z) end end
            assert(#G.ldZones() == 0, "The map has no zone named " .. typed)
            return G.ldPick(range, {map = 0, name = typed:sub(1, 50)})
        end}
        out[#out+1] = {stay = true, buttons = {{"Let the addon pick", function() return G.ldPick(range, nil) end}}}
        return out
    end})
end
function G.ldZoneHeard(info)
    if info.what ~= "new" or info.own then return end
    local w, range = G.ldMyWeek()
    if G.ldOn("zoneweek") and w and w.by and tostring(range) == info.key then G.notice("guild", ("Black Ledger: %s picked %s as Zone of the week for levels %s."):format(info.who, w.name, ns.rangeText(range))) end
end
-- A quest was handed in: does it count here? Returns the Souls it paid.
function G.ldQuest(id, map, zone)
    if not (G.ldOn("zoneweek") and G.soulsOn()) or G.inInstance() then return 0 end
    local w = G.ldMyWeek()
    if not (w and (w.map and map == w.map or tostring(zone):lower() == w.name:lower())) then return 0 end
    local now = G.serverNow()
    local want = ns.pvePay(db, ns.ZONE_PAY, now, "q" .. tostring(id))
    local n = 0
    if want > 0 then
        n = G.addSouls(want) or 0
        local waits = G.soulsWait("zoneq|" .. tostring(id), want, n, "Zone of the week", "all")
        if n > 0 or waits ~= "" then
            G.alert("zonequest", ("%s for a quest in %s, the Zone of the week. %d of %d today%s"):format(n > 0 and ns.plural(n, "Soul") or "Quest", w.name, ns.pvePaid(db, ns.ZONE_PAY, now), ns.pveNum(db, "zoneQuests"), waits), {subject = "q" .. tostring(id)})
        end
    end
    return n
end
function G.ldQuestDone(id)
    if G.practice or not G.readable(id) then return end
    return G.ldQuest(id, (G.myMapSpot()), G.zoneName())
end

-- Guild camp --------------------------------------------------------------------------------------------------------------------
function G.ldCamps() return G.ldOn("guildcamp") and ns.campsNow(db, G.serverNow()) or {} end
function G.ldMyCamp() for _, c in ipairs(G.ldCamps()) do if ns.sameName(c.name, me) then return c end end end
function G.ldCampSpot()
    if G.practice then return 1421, .45, .42, "Silverpine Forest" end
    local map, x, y = G.myMapSpot()
    return map, x, y, G.zoneName()
end
function G.ldCampMark()
    assert(G.ldOn("guildcamp"), G.pveOffLine("guildcamp"))
    assert(not G.inInstance(), "A campfire is marked out in the world")
    local map, x, y, zone = G.ldCampSpot()
    assert(map and x, "The game does not say where you stand here")
    local old = ns.pvePart(db, "camps")[ns.lowName(me)]
    G.pvePost("udl.camp", {map = map, x = x, y = y, zone = zone, at = math.max(G.serverNow(), old and old.at + 1 or 0)})
    return "Campfire marked in " .. zone .. ". It stands on every member's map for an hour"
end
function G.ldCampOut(c)
    G.pvePost("udl.camp", {out = true, of = c.name, at = math.max(G.serverNow(), c.at)})
    return (ns.sameName(c.name, me) and "Your" or c.name .. "'s") .. " campfire is off the map"
end
function G.ldCampToggle()
    local mine = G.ldMyCamp()
    if mine then return G.ldCampOut(mine) end
    return G.ldCampMark()
end
function G.ldCampGo(c) return G.waypointTo({mapID = c.map, x = c.x, y = c.y, name = c.name .. "'s campfire"}) and "The campfire is marked on your map" or "No mark could be set" end
-- true while the game shows the buff of a campfire beside you. nil where auras cannot be read.
function G.ldCampBuff()
    if #ns.CAMP_BUFFS == 0 or G.ldBusy() or not (C_UnitAuras and C_UnitAuras.GetAuraDataByIndex) then return nil end
    for i = 1, 40 do
        local ok, aura = pcall(C_UnitAuras.GetAuraDataByIndex, "player", i, "HELPFUL")
        if not ok then return nil end
        if not aura then return false end
        if not G.readable(aura.name) then return nil end
        for _, n in ipairs(ns.CAMP_BUFFS) do if aura.name == n then G.can.campBuff = true return true end end
    end
    return false
end
-- The marked campfire you are at: the game's buff within 60 yards of the mark, or 20 yards from it without the buff.
function G.ldCampHere()
    local camps = G.ldCamps()
    if #camps == 0 or G.ldBusy() then return nil end
    local buff = G.ldCampBuff()
    local map, x, y, zone = G.ldCampSpot()
    for _, c in ipairs(camps) do
        local yards = map and G.spotYards({mapID = map, x = x, y = y}, {mapID = c.map, x = c.x, y = c.y})
        if yards and yards <= (buff and ns.CAMP_BUFF_NEAR or ns.CAMP_NEAR) or not yards and buff and zone == c.zone then return c end
    end
end
function G.ldCampTick()
    if (G.ldCampAt or 0) > time() - 5 then return end
    G.ldCampAt = time()
    local c = not G.practice and G.ldCampHere() or nil
    if not c then G.ldSit = nil return end
    if db.shareLocation == false and not ns.sameName(c.name, me) then G.ldSit = nil return end
    local s, now = G.ldSit, G.serverNow()
    if not s or s.key ~= c.key then s = {key = c.key, told = 0}; G.ldSit = s end
    if now - s.told >= ns.CAMP_TELL then s.told = now; G.pvePost("udl.camp-sit", {of = c.name}) end
    local with
    for _, n in ipairs(ns.campSitters(db, c, now)) do if not ns.sameName(n, me) then with = n end end
    s.since = with and (s.since or now) or nil
    if s.since and now - s.since >= ns.CAMP_SIT then return G.ldCampPay(with) end
end
function G.ldCampPay(with)
    if not G.soulsOn() then return 0 end
    local now = G.serverNow()
    local want = ns.pvePay(db, ns.CAMP_PAY, now, "day")
    local n = 0
    if want > 0 then
        n = G.addSouls(want) or 0
        local waits = G.soulsWait("camp|" .. ns.dayKey(now), want, n, "Guild campfire", "all")
        local pay = n > 0 and ": " .. ns.plural(n, "Soul") .. ". " .. ns.backAt(now) or ""
        G.alert("guildcamp", "You sat at a campfire with " .. with .. pay .. waits, {subject = "paid"})
        G.ldCampDraw()
    end
    return n
end
function G.ldCampDraw() if G.drawTracker then pcall(G.drawTracker, "guildcamp") end end
function G.ldCampHeard(info)
    local c = ns.pvePart(db, "camps")[info.key]
    if info.what == "new" and not info.own and c then
        G.alert("guildcamp", ("%s marked a campfire in %s. Sit there with a guildmate for a few Souls"):format(c.name, c.zone), {subject = info.key .. c.at})
    end
    G.ldCampDraw()
end
-- Reorder only the displayed list. Nearby camp detection still uses the original order.
function G.ldCampList(now)
    local camps, sitting = G.ldCamps(), {}
    if not G.ldOccupied or #camps < 2 then return camps, sitting end
    local busy, empty = {}, {}
    for _, c in ipairs(camps) do
        local names = ns.campSitters(db, c, now)
        sitting[c] = names
        local list = #names > 0 and busy or empty
        list[#list + 1] = c
    end
    for _, c in ipairs(empty) do busy[#busy + 1] = c end
    return busy, sitting
end
function G.ldCampRows(rows, go)
    local now = G.serverNow()
    local camps, sitting = G.ldCampList(now)
    if #camps == 0 then return end
    rows[#rows+1] = "Guild camp:"
    if #camps > 1 then
        local function switch()
            G.ldOccupied = not G.ldOccupied
            G.ldCampDraw()
            refresh()
        end
        G.ldRow(rows, go, G.ldOccupied and "Occupied fires first" or "Newest fires first",
            {switch, G.ldOccupied and "Newest first" or "Occupied first", "Change the order on the map and Guild camp tracker"})
    end
    for _, c in ipairs(camps) do
        local sit = sitting[c] or ns.campSitters(db, c, now)
        local text = ("%s's campfire in %s, marked %s ago. %s"):format(c.name, c.zone, G.spanText(now - c.at), #sit > 0 and "There now: " .. table.concat(sit, ", ") or "Nobody sits there yet")
        local out = (ns.sameName(c.name, me) or G.pveIC()) and {text = "Put out", run = function() G.pveDo(G.ldCampOut, c) end, tip = "Takes the campfire off every member's map"} or nil
        G.ldRow(rows, go, text, {function() G.pveDo(G.ldCampGo, c) end, "Go there", "Marks the campfire on your map", out})
    end
    if #rows > 0 then
        local souls = G.soulsOn() and ns.pveNum(db, "campSouls") or 0
        if souls > 0 then rows[#rows+1] = ns.pvePaid(db, ns.CAMP_PAY, now) > 0 and "  You had today's Souls for sitting with a guildmate" .. ". " .. ns.backAt(G.serverNow()) or ("  Sit there with a guildmate for a minute: %s, once a day"):format(ns.plural(souls, "Soul")) .. ". " .. ns.backAt(G.serverNow()) end
        rows[#rows+1] = ""
    end
end
function G.ldCampLines()   -- the Guild camp tracker
    local out, now = {}, G.serverNow()
    local camps, sitting = G.ldCampList(now)
    for _, c in ipairs(camps) do
        local map, x, y = G.ldCampSpot()
        local yards = map and G.spotYards({mapID = map, x = x, y = y}, {mapID = c.map, x = c.x, y = c.y})
        out[#out+1] = {c.name .. ", " .. (yards and yards < 5000 and ns.plural(math.floor(yards + .5), "yard") .. " away" or c.zone), "gold", c.key, "Go"}
        local sit = sitting[c] or ns.campSitters(db, c, now)
        if #sit > 0 then out[#out+1] = {"There now: " .. table.concat(sit, ", ")} end
        if #out >= 6 then break end
    end
    if #out > 0 and G.soulsOn() and ns.pveNum(db, "campSouls") > 0 then
        out[#out+1] = {ns.pvePaid(db, ns.CAMP_PAY, now) > 0 and "Today's Souls are yours" .. ". " .. ns.backAt(G.serverNow()) or "Sit there with a guildmate: " .. ns.plural(ns.pveNum(db, "campSouls"), "Soul")}
    end
    return out
end
function G.ldCampLine(what) for _, c in ipairs(G.ldCamps()) do if c.key == what then return G.pveDo(G.ldCampGo, c) end end end
function G.ldCampMarks(out)
    for _, c in ipairs(G.ldCamps()) do out[#out+1] = {mapID = c.map, x = c.x, y = c.y, color = {1, .62, .22}, label = c.name .. "'s campfire"} end
    return out
end

-- Guild Map: who is out there, or the zones. ----------------------------------------------------------------------------------
function G.ldZonesOn() return G.ldOn("chartworld") or G.ldOn("zoneweek") end
function G.ldToggleZones()
    G.ldZonesOpen = not G.ldZonesOpen
    refresh()
    return G.ldZonesOpen and "The zones of the world" or "Members on the map"
end
function G.ldChartRows(rows, go)
    if not G.ldOn("chartworld") then return 0, 0 end
    local all, zones, have, finished = ns.chartAll(db), G.ldZones(), {}, 0
    rows[#rows+1] = "Chart the world:"
    local names = {}
    for _, z in ipairs(zones) do have[tostring(z.map)] = true; if all[tostring(z.map)] or ns.trophyOf(db, z.map) or G.pveIC() and #ns.rareWaiting(db, z.map) > 0 then names[#names+1] = z end end
    for map in pairs(all) do if not have[map] then names[#names+1] = {map = map, name = G.ldZoneNamed(map)} end end
    table.sort(names, function(a, b) return a.name < b.name end)
    for _, z in ipairs(names) do
        local c = ns.chartZone(db, z.map, me)
        if c.first then finished = finished + 1 end
        local text = ("%s: you have %d of %s. %s"):format(z.name, c.mine, ns.plural(c.all, "piece"), c.first and ("First to finish: %s, %s"):format(c.first, ns.displayDate(c.at)) .. (c.done and not ns.sameName(c.first, me) and ". You finished it too" or "") or "Nobody has finished it yet") .. G.ztText(z.map)
        if c.all == 0 then text = z.name .. ": nothing charted yet" .. G.ztText(z.map) end
        G.ldRow(rows, go, text, G.ztRow(z.map, c.can and {function() G.ldFinishAsk(z.map) end, "Finished", "For when the whole map of this zone is clear"} or nil))
    end
    if #names == 0 then rows[#rows+1] = #zones == 0 and "  The game gave no list of zones here" or "  Nothing is charted yet. Your own map is read half a minute after login" end
    rows[#rows+1] = ""
    if #zones > #names then rows[#rows+1] = ("%s with nothing charted yet, cities among them."):format(ns.plural(#zones - #names, "place")) end
    rows[#rows+1] = "A piece is one area your map has uncovered. The guild's pieces are everyone's together. Select Finished when the whole map of a zone is clear."
    return #names, finished
end
function G.ldGuildMap(text, link)
    local zones, camp, playing = G.ldZonesOn(), G.ldOn("guildcamp"), G.featureOn("replay") and G.rpNow() ~= nil
    if not zones then G.ldZonesOpen = nil end
    G.ldZoneButton:SetShown(zones)
    G.ldZoneButton:SetText(G.ldZonesOpen and "Show members" or "Show zones")
    G.ldCampButton:SetShown(camp)
    G.ldCampButton:SetText(G.ldMyCamp() and "Put out fire" or "Mark campfire")
    local rows, go = {}, {}
    if playing then return G.ldDraw(G.mapDetails, rows, go, text, link) end
    if not G.ldZonesOpen then
        G.ldCampRows(rows, go)
        G.ldWeekRows(rows, go, true)
        return G.ldDraw(G.mapDetails, rows, go, text, link)
    end
    G.ldWeekRows(rows, go)
    local n, finished = G.ldChartRows(rows, go)
    G.mapHeading:SetText(G.ldOn("chartworld") and ("Guild Map: %s charted, %d finished"):format(ns.plural(n, "zone"), finished) or "Guild Map: Zone of the week")
    return G.ldDraw(G.mapDetails, rows, go)
end

-- Bound five ----------------------------------------------------------------------------------------------------------------------
function G.ldBound()   -- {{name, level, online}} or nil when you are in none
    local list = G.ldOn("boundfive") and ns.boundOf(db, me)
    if not list then return nil end
    local out = {}
    for _, b in ipairs(list) do
        local m = roster[b.name]
        out[#out+1] = {name = b.name, level = G.ldLevelOf(b.name), online = m ~= nil and m.online or ns.sameName(b.name, me)}
    end
    return out
end
function G.ldBoundPost(group, on)
    local b, now = ns.pvePart(db, "bound")[ns.lowName(me)], G.serverNow()
    return G.pvePost("udl.bound", {group = group, on = on, since = now, at = math.max(now, b and b.at + 1 or 0)})
end
function G.ldInvite(name)
    assert(G.ldOn("boundfive"), G.pveOffLine("boundfive"))
    local mine = G.ldBound()
    assert(not mine or #mine < ns.BOUND_MOST, "Your Bound five is full")
    assert(not ns.sameName(name, me), "Pick someone else")
    for _, b in ipairs(mine or {}) do assert(not ns.sameName(b.name, name), name .. " is already in") end
    local m = roster[ns.shortName(name)]
    assert(m, name .. " is not in the guild")
    assert(m.online, name .. " is offline")
    if not mine then G.ldBoundPost(ns.shortName(me) .. "-" .. G.serverNow(), true) end
    local group = ns.pvePart(db, "bound")[ns.lowName(me)].group
    if not G.practice then G.pvePost("udl.bound-ask", {group = group}, {[ns.shortName(name)] = true}) end
    return "You asked " .. ns.shortName(name)
end
function G.ldAskNow()
    local a = G.ldOn("boundfive") and ns.pve(db).boundask
    return type(a) == "table" and G.serverNow() - a.at < 86400 and a or nil
end
function G.ldAskHeard()
    local a = G.ldAskNow()
    if not a then return end
    -- The box comes with its alert. Without it, or in combat, the question waits on the Battlegrounds screen.
    if not G.alert("boundask", a.name .. " asks you to level together, in their Bound five", {subject = a.name .. a.at}) or G.ldBusy() then return end
    return G.ldAskBox()
end
function G.ldAskBox()
    local a = assert(G.ldAskNow(), "Nobody asks you right now")
    local names = {}
    for _, b in ipairs(ns.boundIn(db, a.group)) do names[#names+1] = b.name .. (G.ldLevelOf(b.name) and ", level " .. G.ldLevelOf(b.name) or "") end
    return G.pveBox({key = "boundask", title = "Bound five", line = a.name .. " asks you to level together.", rows = function()
        return {{text = #names > 0 and "In it now: " .. table.concat(names, ". ") or "You would be the first two"}, {text = "Everyone is warned when someone gets 2 levels ahead"}, {text = "You can leave at any time"},
            {buttons = {{"Join", function() return G.ldJoin() end, true}, {"No thanks", function() ns.pve(db).boundask = nil; return "Nobody is told" end, true}}}}
    end})
end
function G.ldJoin()
    local a = assert(G.ldAskNow(), "That invitation is over")
    assert(#(ns.boundIn(db, a.group)) < ns.BOUND_MOST, "Their Bound five is full")
    local mine = ns.pvePart(db, "bound")[ns.lowName(me)]
    if mine and mine.on and mine.group ~= a.group then G.ldBoundPost(mine.group, false) end
    ns.pve(db).boundask = nil
    G.ldBoundPost(a.group, true)
    return "You level together with " .. a.name
end
function G.ldLeave()
    local b = ns.pvePart(db, "bound")[ns.lowName(me)]
    assert(b and b.on, "You are in no Bound five")
    G.ldBoundPost(b.group, false)
    return "You left. The others go on"
end
function G.ldBoundHeard(info)
    local b, mine = ns.pvePart(db, "bound")[info.key], ns.pvePart(db, "bound")[ns.lowName(me)]
    if b and mine and mine.on and b.group == mine.group and not G.practice and G.serverNow() - (mine.at or 0) <= 60 then
        -- Two may join at the same moment. Whoever came sixth steps out.
        local _, late = ns.boundIn(db, mine.group)
        for _, x in ipairs(late) do
            if ns.sameName(x.name, me) then G.ldLeave(); print("|cffbb9a6eBlack Ledger:|r That Bound five was full, so you are not in it.") return end
        end
    end
    if b and mine and mine.on and not info.own and b.group == mine.group and info.what == "new" and G.ldOn("boundfive") then
        G.notice("guild", ("Black Ledger: %s %s your Bound five."):format(info.who, b.on and "joined" or "left"))
    end
    if G.drawTracker then pcall(G.drawTracker, "boundfive") end
end
function G.ldBoundTick(force)
    if not force and (G.ldBoundAt or 0) > time() - 10 then return end
    G.ldBoundAt = time()
    local list = G.ldBound()
    if not list then return end
    local hi, lo, gap = ns.boundGap(list)
    if not hi then return end
    local said, key = ns.pve(db).boundsaid, hi.name .. hi.level .. lo.name
    if said == key then return end
    ns.pve(db).boundsaid = key
    if G.drawTracker then pcall(G.drawTracker, "boundfive") end
    local mine = ns.sameName(hi.name, me)
    G.alert("boundahead", ("%s %d levels ahead of %s, who is level %d"):format(mine and "You are" or hi.name .. " is", gap, ns.sameName(lo.name, me) and "you" or lo.name, lo.level):gsub("ahead of you, who is level", "ahead of you. You are level"), {subject = key})
    return key
end
function G.ldInviteBox()
    return G.pveBox({key = "boundpick", title = "Invite to your Bound five", line = "Up to five who level together. Closest to your level first.", rows = function()
        local mine, level, list, out = {}, G.ldLevel(), {}, {}
        for _, b in ipairs(G.ldBound() or {}) do mine[ns.lowName(b.name)] = true end
        for name, m in pairs(roster) do
            local l = G.ldLevelOf(name)
            if m.online and l and not mine[ns.lowName(name)] and not ns.sameName(name, me) then list[#list+1] = {name = ns.shortName(name), level = l, far = math.abs(l - level)} end
        end
        table.sort(list, function(a, b) if a.far ~= b.far then return a.far < b.far end return a.name < b.name end)
        for _, c in ipairs(list) do out[#out+1] = {text = c.name .. ", level " .. c.level, buttons = {{"Ask", function() return G.ldInvite(c.name) end}}} end
        if #out == 0 then out[1] = {text = "No guildmate is online right now"} end
        return out
    end})
end
function G.ldBoundRows(rows, go)
    if not G.ldOn("boundfive") then return end
    local list, a = G.ldBound(), G.ldAskNow()
    rows[#rows+1] = "Bound five:"
    if a then G.ldRow(rows, go, a.name .. " asks you to level together", {function() G.pveDo(G.ldAskBox) end, "Answer", "Join them or say no"}) end
    for _, b in ipairs(list or {}) do G.ldRow(rows, go, ("%s, level %s%s"):format(b.name, b.level or "not known", b.online and "" or ", offline")) end
    if list then
        local hi, lo, gap = ns.boundGap(list)
        if hi then rows[#rows+1] = ("  %s is %d levels ahead of %s"):format(hi.name, gap, lo.name) end
        if #list < ns.BOUND_MOST then G.ldRow(rows, go, ("%s free"):format(ns.plural(ns.BOUND_MOST - #list, "place")), {function() G.ldInviteBox() end, "Invite", "Ask a guildmate who is online"}) end
        G.ldRow(rows, go, "Stop leveling together", {function() G.pveDo(G.ldLeave) end, "Leave", "Only you leave. The others go on"})
    else
        G.ldRow(rows, go, "Link up to five characters that level together", {function() G.ldInviteBox() end, "Invite", "Ask a guildmate who is online"})
    end
    rows[#rows+1] = ""
end
function G.ldBoundLines()   -- the Bound five tracker
    local out, list = {}, G.ldBound() or {}
    local hi = ns.boundGap(list)
    for _, b in ipairs(list) do
        out[#out+1] = {("%s, level %s%s%s"):format(b.name, b.level or "not known", hi and b.level == hi.level and ", ahead" or "", b.online and "" or ", offline"), hi and b.level == hi.level and "gold" or nil}
    end
    return out
end
-- Match my level: which of your linked characters is closest to this member.
function G.ldMatch(row)
    local level = tonumber(row and row.level)
    if not (level and me and G.ldOn("boundfive")) then return nil end
    local main = ns.mainOf(db, me)
    local names, list, own = {main, unpack(ns.altsOf(db, main))}, {}, false
    for _, n in ipairs(names) do own = own or ns.sameName(n, me) end
    if not own then names[#names+1] = me end
    for _, n in ipairs(names) do
        if ns.sameName(n, row.name) then return nil end
        list[#list+1] = {name = ns.shortName(n), level = G.ldLevelOf(n)}
    end
    local best = ns.closestLevel(list, level)
    if not best then return nil end
    local far = best.far == 0 and "the same level" or ns.plural(best.far, "level") .. " " .. (best.level > level and "above" or "below")
    return ("Match my level: %s, %d, %s%s"):format(ns.sameName(best.name, me) and "you" or "your " .. best.name, best.level, far, #list == 1 and ". Link your alts in Settings to compare them" or "")
end

-- Quiet night ----------------------------------------------------------------------------------------------------------------------
function G.ldUnder() local n = db and db.ui and tonumber(db.ui.quietUnder); return n or 5 end
function G.ldOnline()
    if G.practice then return G.practice.ldOnline or 99 end
    local n = 0
    for name, m in pairs(roster) do if m.online or ns.sameName(name, me) then n = n + 1 end end
    return n
end
function G.ldQuiet()   -- how many are online when it is a quiet night, or nil
    if not (G.ldOn("quietnight") and me and (G.practice or roster[me])) then return nil end
    local n = G.ldOnline()
    return n < G.ldUnder() and n or nil
end
-- What you can do alone tonight: {text, view, open, plain}.
function G.ldAlone()
    local out = {}
    local function add(text, view, open, plain) out[#out+1] = {text = text, view = view, open = open, plain = plain} end
    if G.ldOn("whispers") then
        for _, w in ipairs(ns.whispers(db).list) do if not w.done and (w.on == "kill" or w.on == "seen") then add("Whisper: " .. w.text, "whispers") break end end
    end
    local function zones() G.ldZonesOpen = true; G.openView("guildmap") end
    if G.ldOn("zoneweek") then
        local w = G.ldMyWeek()
        if w and ns.pvePaid(db, ns.ZONE_PAY, G.serverNow()) < ns.pveNum(db, "zoneQuests") then add("Do quests in " .. w.name .. ", the Zone of the week", "guildmap", zones) end
    end
    if G.ldOn("chartworld") then
        local best, near
        for map in pairs(ns.chartAll(db)) do
            local c = ns.chartZone(db, map, me)
            local left = c.all - c.mine
            if left > 0 and c.mine > 0 and (not near or left < near or left == near and map < best) then best, near = map, left end
        end
        if best then add(("Uncover the last %s of %s"):format(ns.plural(near, "piece"), G.ldZoneNamed(best)), "guildmap", zones) end
    end
    if G.ldOn("daily") then
        for _, t in ipairs(ns.dailyStatus(db, time()).tasks or {}) do if not t.done and (t.id == "grow" or t.id == "kills") then add("Daily task: " .. t.text, "daily") break end end
    end
    if db.path then add("Take the next step of an Oath on your Path", "quests", nil, true) end
    add("Gain a level or a profession skill point", "home", nil, true)
    add("Fish, gather or craft for the guild bank", "home", nil, true)
    add("Fly to a zone you never saw and look around", "guildmap", nil, true)
    return ns.quietThree(out, math.floor(G.serverNow() / 86400))
end
function G.ldOpen(x) if x.open then x.open() elseif x.view and x.view ~= "home" and G.spView(x.view) then G.openView(x.view) else G.openView("home") end end
function G.ldQuietRows(rows, go)
    local n = G.ldQuiet()
    if not n then return end
    rows[#rows+1] = "Quiet night:"
    for _, x in ipairs(G.ldAlone()) do G.ldRow(rows, go, x.text, {function() G.ldOpen(x) end, "Open", "Opens the screen for it"}) end
    rows[#rows+1] = ("  %s online. This shows under %d. Settings, Login splash changes the number"):format(ns.plural(n, "member"), G.ldUnder())
    rows[#rows+1] = ""
end

-- Every second: the chart, the campfire and the levels. -------------------------------------------------------------------------
function G.ldTick()
    if not (db and me) then return end
    pcall(G.ldScan)
    pcall(G.ldCampTick)
    pcall(G.ldBoundTick)
    if (G.ldTellAt or 0) <= time() - 20 then G.ldTellAt = time(); pcall(G.ldChartTell) end
end
function G.ldCmd(word, rest)
    if word == "campfire" and rest == "off" then assert(G.ldMyCamp(), "You marked no campfire") end
    if word == "campfire" and rest == "on" then assert(not G.ldMyCamp(), "Your campfire is marked already") end
    if word == "campfire" then return G.ldCampToggle() end
    if word == "zones" then
        assert(G.ldZonesOn(), "Chart the world and Zone of the week are off in Settings, " .. ns.FEATURE_BY.zoneweek.head)
        G.ldZonesOpen = true
        G.openView("guildmap")
        return "The zones of the world"
    end
    if word == "bound" then
        assert(G.ldOn("boundfive"), G.pveOffLine("boundfive"))
        G.openView("battlegrounds")
        return "Bound five opened"
    end
    assert(G.ldOn("quietnight"), G.pveOffLine("quietnight"))
    local n = tonumber(rest)
    if n then
        assert(n >= 2 and n <= 40, "Type a number from 2 to 40")
        db.ui.quietUnder = math.floor(n)
        return "Quiet night: when fewer than " .. db.ui.quietUnder .. " members are online"
    end
    local out = {}
    for i, x in ipairs(G.ldAlone()) do out[i] = i .. ". " .. x.text:gsub("%.$", "") end
    return "Alone you could: " .. table.concat(out, ". ")
end

-- Practice -------------------------------------------------------------------------------------------------------------------------
function G.practiceChart()
    local P, step, n = G.practiceStep("chart", ns.PRACTICE_CHART, G.ldOn("chartworld"), "Chart the world")
    if not P then return false, step end
    local mate, now, line = ns.practiceMate(me), G.serverNow(), nil
    local mateZ = {["1411"] = "AaBbCcDd", ["1421"] = "AaBb"}
    if step == "start" then
        ns.pve(db).charts = {}
        G.practiceHear(mate, "udl.chart", {z = mateZ, done = {}, at = now - 60})
        G.practiceHear("Mournel", "udl.chart", {z = {["1421"] = "CcDd", ["1424"] = "AaBbCc"}, done = {}, at = now - 60})
        G.ldKeep({["1411"] = "AaBbCcDd", ["1421"] = "AaBbCcDd", ["1424"] = "Aa"})
        line = "what you and two members have uncovered, laid together. Two zones are waiting for someone to finish them"
    elseif step == "first" then
        G.practiceHear(mate, "udl.chart", {z = mateZ, done = {["1411"] = now}, at = now})
        line = mate .. " called Durotar finished, and is the first"
    else
        G.practiceHear(mate, "udl.chart", {z = {["1411"] = "AaBbCcDd", ["1421"] = "AaBb", ["1424"] = "AaBbCcDd"}, done = {["1411"] = now - 1}, at = now + 1})
        line = "you hold every piece of Silverpine Forest. Select Finished beside it, then Yes"
    end
    G.ldZonesOpen = true
    G.openView("guildmap")
    refresh()
    return G.practiceTold("chart", n, #ns.PRACTICE_CHART, line)
end
function G.practiceCampfire()
    local P, step, n = G.practiceStep("campfire", ns.PRACTICE_CAMPFIRE, G.ldOn("guildcamp"), "Guild camp")
    if not P then return false, step end
    local mate, now, line = ns.practiceMate(me), G.serverNow(), nil
    G.ldZonesOpen = nil
    local function there() G.practiceHear(mate, "udl.camp", {map = 1421, x = .46, y = .43, zone = "Silverpine Forest", at = now}) end
    if step == "heard" then
        ns.pve(db).camps, ns.pve(db).campsit = {}, {}
        there()
        line = mate .. " marked a campfire. It stands on the Guild Map, the Guild camp tracker and your map"
    elseif step == "sit" then
        if #G.ldCamps() == 0 then there() end
        for _, who in ipairs({mate, me}) do G.practiceHear(who, "udl.camp-sit", {of = mate}) end
        local souls = G.ldCampPay(mate)
        line = souls > 0 and ("you and %s sat there for a minute. That pays %s, once a day"):format(mate, ns.plural(souls, "Soul")) .. ". " .. ns.backAt(G.serverNow()) or "you sit there again. Today's Souls were paid already" .. ". " .. ns.backAt(G.serverNow())
    else line = "select Mark campfire on the Guild Map where you made a fire. The same button puts it out" end
    G.ldCampDraw()
    G.openView("guildmap")
    refresh()
    return G.practiceTold("campfire", n, #ns.PRACTICE_CAMPFIRE, line)
end
function G.practiceZoneWeek()
    local P, step, n = G.practiceStep("zoneweek", ns.PRACTICE_ZONE, G.ldOn("zoneweek"), "Zone of the week")
    if not P then return false, step end
    P.ldLevel = 24
    local w, line = G.ldMyWeek(), nil
    if step == "week" then line = G.pveIC() and "one zone for each level range. Select Change to pick another" or "one zone for each level range. Yours says yours, as if you were level 24"
    else
        P.ldQuests = (P.ldQuests or 0) + 1
        local souls = w and G.ldQuest("practice" .. P.ldQuests, w.map, w.name) or 0
        line = souls > 0 and ("you handed in a quest in %s. It paid %s"):format(w.name, ns.plural(souls, "Soul")) or "today's quests are all paid. It pays again at " .. ns.dayTurn(G.serverNow())
    end
    G.ldZonesOpen = true
    G.openView("guildmap")
    refresh()
    return G.practiceTold("zoneweek", n, #ns.PRACTICE_ZONE, line)
end
function G.practiceBound()
    local P, step, n = G.practiceStep("bound", ns.PRACTICE_BOUND, G.ldOn("boundfive"), "Bound five")
    if not P then return false, step end
    local mate, now, line = ns.practiceMate(me), G.serverNow(), nil
    local group = mate .. "-practice"
    local function level(name, l) P.ldLevels = P.ldLevels or {}; P.ldLevels[ns.lowName(name)] = l end
    if step == "ask" then
        ns.pve(db).bound, ns.pve(db).boundsaid = {}, nil
        P.ldLevel = 22
        level(mate, 22); level("Ashgrave", 23)
        G.practiceHear(mate, "udl.bound", {group = group, on = true, since = now - 60, at = now - 60})
        G.practiceHear(mate, "udl.bound-ask", {group = group})
        line = mate .. " asks you to level together. Join or No thanks"
    elseif step == "joined" then
        G.boxHide("boundask")
        ns.pve(db).boundask = nil
        G.practiceHear(mate, "udl.bound", {group = group, on = true, since = now - 60, at = now})
        G.practiceHear(ns.sameName(me, "Ashgrave") and "Mournel" or "Ashgrave", "udl.bound", {group = group, on = true, since = now - 30, at = now})
        if not G.ldBound() then G.ldBoundPost(group, true) end
        G.openView("battlegrounds")
        line = "three of you are in. Each level stands on the Battlegrounds screen and on the Bound five tracker"
    else
        if not G.ldBound() then P.steps.bound.n = 0; return false, "You are in no Bound five. Type /bl practice bound to start again." end
        level(mate, 24)
        ns.pve(db).boundsaid = nil
        G.ldBoundTick(true)
        line = mate .. " is two levels ahead, so all of you are warned once"
    end
    if G.drawTracker then pcall(G.drawTracker, "boundfive") end
    if frame and frame:IsShown() then refresh() end
    return G.practiceTold("bound", n, #ns.PRACTICE_BOUND, line)
end
function G.practiceQuiet()
    local P, step, n = G.practiceStep("quiet", ns.PRACTICE_QUIET, G.ldOn("quietnight"), "Quiet night")
    if not P then return false, step end
    P.ldOnline = step == "few" and math.max(1, G.ldUnder() - 2) or G.ldUnder()
    G.openView("whispers")
    refresh()
    if step == "few" then
        pcall(G.spShow)
        return G.practiceTold("quiet", n, #ns.PRACTICE_QUIET, ("%s online. The splash and the Whispers screen show three things to do alone"):format(ns.plural(P.ldOnline, "member")))
    end
    pcall(G.spHide)
    return G.practiceTold("quiet", n, #ns.PRACTICE_QUIET, ("%s online, so Quiet night says nothing"):format(ns.plural(P.ldOnline, "member")))
end

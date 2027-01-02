-- The Black Ledger: the War Room hub, zone pressure and private K/D (0.82.0).
-- Nothing here reads anything new from the game. Pressure comes from what the addon already sees and shares:
-- your own sightings of enemy players, and the guild's kill and death reports.
local _, ns = ...

-- War Room panels ---------------------------------------------------------------------------------------------------
-- Each module adds its own panel. lines(ctx, compact) returns short one-line facts; open names the screen it links to.
ns.WAR_PANELS, ns.WAR_PANEL_BY = ns.WAR_PANELS or {}, ns.WAR_PANEL_BY or {}
function ns.addWarPanel(p)
    assert(type(p) == "table" and type(p.key) == "string" and type(p.lines) == "function", "a panel needs a key and lines")
    if not ns.WAR_PANEL_BY[p.key] then ns.WAR_PANELS[#ns.WAR_PANELS+1] = p end
    ns.WAR_PANEL_BY[p.key] = p
    return p
end
-- The member's layout: their own order, hidden panels and compact or full size.
function ns.warLayout(ui)
    local l = type(ui.warroom) == "table" and ui.warroom or {}
    ui.warroom = l
    l.order = type(l.order) == "table" and l.order or {}
    l.hidden = type(l.hidden) == "table" and l.hidden or {}
    local seen, order = {}, {}
    for _, k in ipairs(l.order) do if ns.WAR_PANEL_BY[k] and not seen[k] then seen[k] = true; order[#order+1] = k end end
    for _, p in ipairs(ns.WAR_PANELS) do if not seen[p.key] then seen[p.key] = true; order[#order+1] = p.key end end
    -- 0.160.0: once, the panels the mockup leads with come first. After that the order is the member's own.
    if l.led ~= true then
        l.led = true
        for i, k in ipairs({"hunted", "crown", "bounties"}) do
            for j, have in ipairs(order) do if have == k then table.remove(order, j); table.insert(order, math.min(i, #order + 1), k); break end end
        end
    end
    -- 0.193.0: once, the panels with something to do today lead. The rest keep their order.
    if l.daily ~= true and ns.WAR_PANEL_BY.trespass then
        l.daily = true
        for i, k in ipairs({"warmissions", "trespass"}) do
            for j, have in ipairs(order) do if have == k then table.remove(order, j); table.insert(order, i, k); break end end
        end
    end
    l.order = order
    return l
end
function ns.warPanelsShown(ui)
    local l, out = ns.warLayout(ui), {}
    for _, k in ipairs(l.order) do
        local p = ns.WAR_PANEL_BY[k]
        if not l.hidden[k] and (not p.feature or ns.featureOn(ui, p.feature)) then out[#out+1] = p end
    end
    return out
end
function ns.moveWarPanel(ui, key, step)
    local l = ns.warLayout(ui)
    for i, k in ipairs(l.order) do
        if k == key then
            local j = math.max(1, math.min(#l.order, i + step))
            l.order[i], l.order[j] = l.order[j], l.order[i]
            return j
        end
    end
    return nil
end
-- The War Room's text: a header per panel, its lines, and a line that opens its screen.
function ns.warRoomText(ui, ctx)
    local l, rows = ns.warLayout(ui), {}
    for _, p in ipairs(ns.warPanelsShown(ui)) do if not p.cardOnly then
        local ok, lines = pcall(p.lines, ctx, l.compact)
        if not ok then lines = {"Could not read this panel."} end
        if #rows > 0 then rows[#rows+1] = "" end
        rows[#rows+1] = p.title .. ":"
        local limit = l.compact and 2 or 6
        for i, line in ipairs(lines or {}) do
            if i > limit then rows[#rows+1] = ("  %d more on its screen."):format(#lines - limit); break end
            rows[#rows+1] = "  " .. line
        end
        if p.open and p.openText then rows[#rows+1] = "  " .. p.openText end
    end end
    if #rows == 0 then rows[1] = "Every War Room panel is hidden. Show them in Settings, War Room." end
    return table.concat(rows, "\n")
end

-- Zone pressure -----------------------------------------------------------------------------------------------------
ns.PRESSURE_KEEP, ns.PRESSURE_MAX = 7 * 86400, 3000
function ns.pressure(db)
    db.pressure = type(db.pressure) == "table" and db.pressure or {}
    db.pressure.e = type(db.pressure.e) == "table" and db.pressure.e or {}
    return db.pressure
end
-- kind: seen (an enemy player sighted), kill (a guild kill), death (a guild death to an enemy player).
function ns.notePressure(db, zone, kind, now)
    zone = tostring(zone or "")
    if zone == "" or (kind ~= "seen" and kind ~= "kill" and kind ~= "death") then return nil end
    local p = ns.pressure(db)
    table.insert(p.e, 1, {t = math.floor(tonumber(now) or 0), z = zone, k = kind})
    while #p.e > ns.PRESSURE_MAX do table.remove(p.e) end
    -- Forget what is older than a week, from the oldest end.
    while #p.e > 0 and p.e[#p.e].t < now - ns.PRESSURE_KEEP do table.remove(p.e) end
    return #p.e
end
-- Zones ranked by pressure within the window: a kill or death weighs twice a sighting.
function ns.pressureRank(db, now, seconds, limit)
    local by, out = {}, {}
    for _, e in ipairs(ns.pressure(db).e) do
        if e.t >= now - seconds then
            local z = by[e.z] or {zone = e.z, seen = 0, kill = 0, death = 0}
            z[e.k] = (z[e.k] or 0) + 1
            by[e.z] = z
        end
    end
    for _, z in pairs(by) do z.score = z.seen + 2 * (z.kill + z.death); out[#out+1] = z end
    table.sort(out, function(a, b) if a.score ~= b.score then return a.score > b.score end return a.zone < b.zone end)
    while limit and #out > limit do table.remove(out) end
    return out
end
-- Pressure by hour of the day in local time, over the last 7 days: 24 numbers, hour 0 first.
function ns.pressureHours(db, zone, now, dateFn)
    dateFn = dateFn or date
    local hours = {}
    for h = 1, 24 do hours[h] = 0 end
    for _, e in ipairs(ns.pressure(db).e) do
        if (not zone or e.z == zone) and e.t >= now - ns.PRESSURE_KEEP then
            local h = tonumber(dateFn("%H", e.t)) or 0
            hours[h + 1] = hours[h + 1] + (e.k == "seen" and 1 or 2)
        end
    end
    return hours
end
-- A 24-character bar: one letter per hour, dot-free so it reads in any font.
ns.BAR_MARKS = {" ", "_", "=", "#"}
function ns.pressureBar(hours)
    local top = 0
    for _, n in ipairs(hours) do if n > top then top = n end end
    local out = {}
    for _, n in ipairs(hours) do
        local level = (top == 0 or n == 0) and 1 or math.min(4, 1 + math.ceil(n * 3 / top))
        out[#out+1] = ns.BAR_MARKS[level]
    end
    return "[" .. table.concat(out) .. "]"
end
function ns.busiestHours(hours, n)
    local idx = {}
    for h = 1, 24 do if hours[h] > 0 then idx[#idx+1] = h end end
    table.sort(idx, function(a, b) if hours[a] ~= hours[b] then return hours[a] > hours[b] end return a < b end)
    local out = {}
    for i = 1, math.min(n or 3, #idx) do out[i] = ("%02d:00"):format(idx[i] - 1) end
    return out
end
function ns.pressureLine(z)
    return ("%s: %d seen, %s, %s"):format(z.zone, z.seen, ns.plural(z.kill, "kill"), ns.plural(z.death, "death"))
end

-- Private K/D -------------------------------------------------------------------------------------------------------
-- Yours alone: built from your own war record, never sent, never shown on another member's screen.
local function ratio(k, d)
    if d == 0 then return k == 0 and "0.00" or ("%d.00"):format(k) end
    return ("%.2f"):format(k / d)
end
ns.kdRatio = ratio
function ns.kdStats(db, now)
    local w = ns.warRecord(db)
    local out = {weeks = {}, zones = {}, classes = {}, kills = 0, deaths = 0}
    local weekIdx, zoneBy, classBy = {}, {}, {}
    local function bucket(list, idx, key, label)
        if not key or key == "" then return nil end
        local b = idx[key]
        if not b then b = {name = label or key, k = 0, d = 0}; idx[key] = b; list[#list+1] = b end
        return b
    end
    local function count(at, zone, class, field)
        local wk = bucket(out.weeks, weekIdx, ns.weekKey(at))
        if wk then wk[field] = wk[field] + 1 end
        local z = bucket(out.zones, zoneBy, zone)
        if z then z[field] = z[field] + 1 end
        local c = bucket(out.classes, classBy, class)
        if c then c[field] = c[field] + 1 end
    end
    for _, k in ipairs(w.kills) do out.kills = out.kills + 1; count(k.at, k.zone, k.class, "k") end
    for _, d in ipairs(w.deaths) do
        -- Deaths during a Blooding are kept apart from the Recruit's record.
        if d.pvp and not d.blooding then out.deaths = out.deaths + 1; count(d.at, d.zone, d.class, "d") end
    end
    if type(w.totals) == "table" then
        out.kills = math.max(out.kills, w.totals.kills or 0)
        out.deaths = math.max(out.deaths, w.totals.pvpDeaths or 0)
    end
    table.sort(out.weeks, function(a, b) return a.name > b.name end)
    local function busy(a, b) if a.k + a.d ~= b.k + b.d then return a.k + a.d > b.k + b.d end return a.name < b.name end
    table.sort(out.zones, busy)
    table.sort(out.classes, busy)
    return out
end
function ns.kdLine(b) return ("%s: %s (%s, %s)"):format(b.name, ratio(b.k, b.d), ns.plural(b.k, "kill"), ns.plural(b.d, "death")) end

-- 0.160.0: the numbers on top of the War Room. Each can be turned off in Settings, War Room.
ns.WAR_TILES = {
    {key = "pot", name = "Souls held", short = "Souls", feature = "souls", value = function(c) return ns.souls(c.db).held end},
    {key = "banked", name = "Souls earned", short = "Earned", feature = "souls", value = function(c) return ns.souls(c.db).earned end},
    {key = "kills", name = "Kills today", short = "Kills", value = function(c)
        local now = tonumber(c.now)
        local d = now and now >= 86400 and date("*t", now) or nil
        if type(d) ~= "table" then return 0 end
        local start = now - d.hour * 3600 - d.min * 60 - d.sec
        local s = start >= 86400 and date("*t", start) or nil
        if type(s) == "table" then
            local past = s.hour * 3600 + s.min * 60 + s.sec
            if past > 43200 then start = start + 86400 - past elseif past > 0 then start = start - past end
        end
        return ns.warTotals(c.db, start).kills
    end},
    {key = "calls", name = "Calls answered", short = "Calls", value = function(c) return ns.bonds(c.db).answered.total end},
}
function ns.warTilesShown(ui)
    local off, out = ns.warLayout(ui).tilesOff or {}, {}
    for _, t in ipairs(ns.WAR_TILES) do
        if not off[t.key] and (not t.feature or ns.featureOn(ui, t.feature)) and not (t.feature == "souls" and ui.soulsOff == true) then out[#out+1] = t end
    end
    return out
end
function ns.warTileFlip(ui, key)
    local l = ns.warLayout(ui)
    l.tilesOff = type(l.tilesOff) == "table" and l.tilesOff or {}
    l.tilesOff[key] = not l.tilesOff[key] or nil
    return not l.tilesOff[key]
end

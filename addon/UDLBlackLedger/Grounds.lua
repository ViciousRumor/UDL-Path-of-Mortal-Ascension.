-- The Black Ledger: Claimed Grounds (0.84.0).
-- Each game week, three open-world zones are UDL's to hold. Our kills there count up, our deaths count down,
-- and members' time there adds presence. Held at week's end: 10 net kills and 3 different members.
-- Nothing new is read from the game: kills and deaths are the guild's existing reports, presence is each
-- member's own zone, PvP flag and activity, shared with the guild.
local _, ns = ...

ns.GROUND_ZONES = {"Hillsbrad Foothills", "Alterac Mountains", "Arathi Highlands", "Stranglethorn Vale", "Ashenvale",
    "Searing Gorge", "Burning Steppes", "Felwood", "Winterspring", "Eastern Plaguelands", "Silithus"}
-- The zone's map and a point near its middle, for the banner and the heat tint.
ns.GROUND_MAPS = {["Hillsbrad Foothills"] = {1424, .5, .5}, ["Alterac Mountains"] = {1416, .45, .45}, ["Arathi Highlands"] = {1417, .5, .5},
    ["Stranglethorn Vale"] = {1434, .4, .5}, ["Ashenvale"] = {1440, .5, .5}, ["Searing Gorge"] = {1427, .5, .5}, ["Burning Steppes"] = {1428, .5, .45},
    ["Felwood"] = {1448, .5, .5}, ["Winterspring"] = {1452, .55, .45}, ["Eastern Plaguelands"] = {1423, .55, .5}, ["Silithus"] = {1451, .45, .5}}
ns.GROUND_HOLD = {kills = 10, members = 3}
ns.GROUND_COUNT, ns.TITHE = 3, 0.25
ns.PRESENCE_CAP, ns.PRESENCE_IDLE = 60, 300   -- minutes per member per day; seconds without moving or fighting
ns.SLIP_WINDOW, ns.SLIP_DROP = 1800, 3       -- a net drop of 3 in half an hour is Slipping

local function short(name) return ns.shortName(tostring(name or "")) end
function ns.isGround(zone)
    for _, z in ipairs(ns.GROUND_ZONES) do if z == zone then return true end end
    return false
end
-- A typed zone name, matched to the list by its first letters.
function ns.groundNamed(text)
    text = tostring(text or ""):lower():gsub("^%s+", ""):gsub("%s+$", "")
    if text == "" then return nil end
    for _, z in ipairs(ns.GROUND_ZONES) do if z:lower() == text then return z end end
    for _, z in ipairs(ns.GROUND_ZONES) do if z:lower():sub(1, #text) == text then return z end end
    return nil
end

function ns.grounds(db)
    db.grounds = type(db.grounds) == "table" and db.grounds or {}
    local g = db.grounds
    g.weeks = type(g.weeks) == "table" and g.weeks or {}
    g.picks = type(g.picks) == "table" and g.picks or {}
    g.held = type(g.held) == "table" and g.held or {}
    g.days = type(g.days) == "table" and g.days or {}
    return g
end
function ns.groundWeek(db, week)
    local g = ns.grounds(db)
    local key = tostring(week)
    g.weeks[key] = type(g.weeks[key]) == "table" and g.weeks[key] or {zones = {}}
    return g.weeks[key]
end
function ns.groundZone(db, week, zone)
    local w = ns.groundWeek(db, week)
    w.zones[zone] = w.zones[zone] or {kills = 0, deaths = 0, fighters = {}, presence = {}, log = {}}
    return w.zones[zone]
end

-- This week's grounds: Inner Council's pick, or the three busiest zones of the week before, frozen at first look.
function ns.autoGrounds(db, week)
    local by = {}
    for _, e in ipairs(ns.pressure and ns.pressure(db).e or {}) do
        if e.t >= week - ns.WEEK and e.t < week and ns.isGround(e.z) then by[e.z] = (by[e.z] or 0) + (e.k == "seen" and 1 or 2) end
    end
    local list = {}
    for _, z in ipairs(ns.GROUND_ZONES) do list[#list+1] = {zone = z, n = by[z] or 0} end
    -- Ties go by a rotation through the list, so a quiet week still moves the grounds around.
    local turn = math.floor(week / ns.WEEK) % #ns.GROUND_ZONES
    for i, z in ipairs(list) do z.order = (i - 1 - turn) % #ns.GROUND_ZONES end
    table.sort(list, function(a, b) if a.n ~= b.n then return a.n > b.n end return a.order < b.order end)
    return {list[1].zone, list[2].zone, list[3].zone}
end
function ns.groundsFor(db, now)
    local week = ns.resetWeekStart(now)
    local g = ns.grounds(db)
    local p = g.picks[tostring(week)]
    if not p then p = {zones = ns.autoGrounds(db, week), auto = true, at = now}; g.picks[tostring(week)] = p end
    return p.zones, week, p
end
function ns.buildGroundsPick(by, zones, now, auto)
    assert(type(zones) == "table" and #zones == ns.GROUND_COUNT, "Pick 3 grounds")
    local seen = {}
    for i, z in ipairs(zones) do
        local named = ns.groundNamed(z)
        assert(named, "The guild cannot claim " .. tostring(z) .. ". Pick a zone from the list")
        assert(not seen[named], named .. " is picked twice")
        seen[named] = true
        zones[i] = named
    end
    local q = {}
    for _, z in ipairs(zones) do q[#q+1] = ns.quote(z) end
    return '{"schema":"udl.grounds-pick","version":1,"by":' .. ns.quote(by) .. ',"week":' .. ns.resetWeekStart(now)
        .. ',"zones":[' .. table.concat(q, ",") .. ']' .. (auto and ',"auto":true' or "") .. ',"at":' .. math.floor(now) .. "}"
end
-- One seal: the Arch Lich or an Officer. A later pick for the same week replaces an earlier one.
function ns.receiveGroundsPick(db, record, sender, roster, now)
    local seat = roster[sender] and roster[sender].rank == "Inner Council" and roster[sender].seat
    if seat ~= "Arch Lich" and seat ~= "Officer" then return nil, "only the Arch Lich or an Officer picks the grounds" end
    if not ns.sameName(record.by, sender) then return nil, "a seat picks only for themselves" end
    if tonumber(record.week) ~= ns.resetWeekStart(now) then return nil, "not this week" end
    if type(record.zones) ~= "table" or #record.zones ~= ns.GROUND_COUNT then return nil, "pick 3 grounds" end
    local seen = {}
    for _, z in ipairs(record.zones) do
        if not ns.isGround(z) then return nil, "not a ground: " .. tostring(z) end
        if seen[z] then return nil, tostring(z) .. " is picked twice" end
        seen[z] = true
    end
    local g = ns.grounds(db)
    local old = g.picks[tostring(record.week)]
    if record.auto == true and old and not old.auto then return nil, "a picked ground stands" end
    -- Two seats' addons: the first of the week stands, so what was counted stays.
    if record.auto == true and old and old.by and (old.at or 0) <= (tonumber(record.at) or 0) then return nil, "the week's grounds stand" end
    if old and not old.auto and (old.at or 0) > (tonumber(record.at) or 0) then return nil, "a later pick stands" end
    g.picks[tostring(record.week)] = {zones = {record.zones[1], record.zones[2], record.zones[3]}, by = short(sender), at = tonumber(record.at) or now,
        auto = record.auto == true or nil, sent = record.auto == true or nil}
    return "grounds-pick", record.week
end

-- Kills and deaths on a ground, from the guild's reports (called once per report by noteWarEvent).
function ns.groundNoteEvent(db, record, sender, now)
    if tonumber(record.duel) == 1 or tonumber(record.bg) == 1 or tonumber(record.inst) == 1 then return nil end
    local zone = tostring(record.zone or "")
    local zones, week = ns.groundsFor(db, now)
    local on = false
    for _, z in ipairs(zones) do if z == zone then on = true end end
    if not on then return nil end
    local z = ns.groundZone(db, week, zone)
    local before = ns.groundStatus(z, now)
    if record.kind == "kill" then
        z.fighters[short(sender)] = true
        -- 0.255.0 (owner, Decide 217): a group is credited together, and each member's addon tells of the same death. It moves
        -- the ground by one kill, in whatever order the reports come, and everyone who told of it fought there.
        z.slain = type(z.slain) == "table" and z.slain or {}
        local enemy, who = short(record.enemy):lower(), short(sender):lower()
        local last = z.slain[enemy]
        if last and ns.oneDeath(last.at, last.by, who, now) then
            last.by[who] = true
            local with = ns.groundStatus(z, now)
            return {zone = zone, before = before.status, after = with.status, net = with.net}
        end
        for name, s in pairs(z.slain) do if now < s.at or now - s.at > ns.HUNTED_ONE_DEATH then z.slain[name] = nil end end
        z.slain[enemy] = {at = now, by = {[who] = true}}
        z.kills = z.kills + 1
    elseif record.kind == "death" then z.deaths = z.deaths + 1 else return nil end
    table.insert(z.log, 1, {t = now, d = record.kind == "kill" and 1 or -1})
    while #z.log > 50 do table.remove(z.log) end
    local after = ns.groundStatus(z, now)
    return {zone = zone, before = before.status, after = after.status, net = after.net}
end

-- Presence: minutes a member spent on a ground this week, as their own addon counted them.
function ns.buildPresence(me, week, zone, minutes)
    return '{"schema":"udl.presence","version":1,"by":' .. ns.quote(me) .. ',"week":' .. math.floor(week)
        .. ',"zone":' .. ns.quote(zone) .. ',"minutes":' .. math.floor(minutes) .. "}"
end
function ns.receivePresence(db, record, sender, roster, now)
    if not roster[sender] then return nil, "not a guild member" end
    if not ns.sameName(record.by, sender) then return nil, "a member reports only their own presence" end
    if tonumber(record.week) ~= ns.resetWeekStart(now) or not ns.isGround(record.zone) then return nil, "not this week's ground" end
    local m = math.max(0, math.min(ns.PRESENCE_CAP * 7, math.floor(tonumber(record.minutes) or 0)))
    local z = ns.groundZone(db, record.week, record.zone)
    z.presence[short(sender)] = math.max(z.presence[short(sender)] or 0, m)
    return "presence", record.zone
end
-- One minute of the member's own presence, within the daily cap. Returns the week's total, or nil.
function ns.addPresence(db, me, zone, now, dayKey)
    local g = ns.grounds(db)
    for k in pairs(g.days) do if k ~= dayKey then g.days[k] = nil end end
    if (g.days[dayKey] or 0) >= ns.PRESENCE_CAP then return nil, "capped" end
    g.days[dayKey] = (g.days[dayKey] or 0) + 1
    local z = ns.groundZone(db, ns.resetWeekStart(now), zone)
    z.presence[short(me)] = (z.presence[short(me)] or 0) + 1
    return z.presence[short(me)]
end

-- Holding, Contested or Slipping, with the score.
function ns.groundStatus(z, now)
    local kills, deaths = tonumber(z.kills) or 0, tonumber(z.deaths) or 0
    local net = kills - deaths
    local members = {}
    for name in pairs(type(z.fighters) == "table" and z.fighters or {}) do members[name] = true end
    for name, m in pairs(type(z.presence) == "table" and z.presence or {}) do if (tonumber(m) or 0) > 0 then members[name] = true end end
    local n = 0
    for _ in pairs(members) do n = n + 1 end
    local drop = 0
    for _, l in ipairs(type(z.log) == "table" and z.log or {}) do if l.t >= now - ns.SLIP_WINDOW then drop = drop + l.d end end
    local status = "Contested"
    if net < 0 or drop <= -ns.SLIP_DROP then status = "Slipping"
    elseif net >= ns.GROUND_HOLD.kills and n >= ns.GROUND_HOLD.members then status = "Holding" end
    return {net = net, members = n, status = status, kills = kills, deaths = deaths}
end
function ns.groundsNow(db, now)
    local zones, week = ns.groundsFor(db, now)
    local out = {}
    for _, zone in ipairs(zones) do
        local z = ns.groundZone(db, week, zone)
        local st = ns.groundStatus(z, now)
        st.zone, st.z = zone, z
        out[#out+1] = st
    end
    return out, week
end
function ns.groundLine(st)
    local net = tonumber(st.net) or 0
    local score = net == 0 and "even" or ns.plural(math.abs(net), "kill") .. (net > 0 and " ahead" or " behind")
    return ("%s: %s, %s, %s"):format(st.zone, st.status, score, ns.plural(st.members, "member"))
end

-- At the weekly reset: last week's grounds are held or lost, for good.
function ns.groundsClose(db, me, now)
    local g = ns.grounds(db)
    local thisWeek = ns.resetWeekStart(now)
    local results = {}
    for key, w in pairs(g.weeks) do
        local week = tonumber(key)
        if week and week < thisWeek and not w.closed then
            w.closed = true
            local p = g.picks[key]
            local held, mine = {}, {}
            for _, zone in ipairs(p and p.zones or {}) do
                local z = w.zones[zone]
                if z and ns.groundStatus(z, week + ns.WEEK).net >= ns.GROUND_HOLD.kills and ns.groundStatus(z, week + ns.WEEK).members >= ns.GROUND_HOLD.members then
                    held[#held+1] = zone
                    if z.fighters[short(me)] or (z.presence[short(me)] or 0) > 0 then mine[#mine+1] = zone end
                end
            end
            g.held[key] = held
            results[#results+1] = {week = week, held = held, mine = mine}
        end
    end
    -- Keep 26 weeks.
    for key in pairs(g.weeks) do if (tonumber(key) or 0) < thisWeek - 26 * ns.WEEK then g.weeks[key], g.picks[key] = nil, nil end end
    table.sort(results, function(a, b) return a.week < b.week end)
    return results
end
-- Held last week: the banner on the map and Myrkul's Tithe this week.
function ns.heldLastWeek(db, now)
    local list = ns.grounds(db).held[tostring(ns.resetWeekStart(now) - ns.WEEK)]
    return type(list) == "table" and list or {}
end
function ns.titheOn(db, zone, now)
    for _, z in ipairs(ns.heldLastWeek(db, now)) do if z == zone then return true end end
    return false
end
function ns.heldInRange(db, from, to)
    local n = 0
    for key, list in pairs(ns.grounds(db).held) do
        local week = tonumber(key) or 0
        if week >= from and week < to then n = n + #list end
    end
    return n
end
-- Banners for the maps: gold for each ground held last week.
function ns.groundBanners(db, now)
    local out = {}
    for _, zone in ipairs(ns.heldLastWeek(db, now)) do
        local m = ns.GROUND_MAPS[zone]
        if m then out[#out+1] = {mapID = m[1], x = m[2], y = m[3], color = {1, .82, .2}, label = "UDL holds " .. zone} end
    end
    return out
end
-- Heat: a red tint for each ground zone with pressure in the last 24 hours, stronger as it rises.
function ns.groundHeat(db, now)
    local out = {}
    for _, z in ipairs(ns.pressureRank and ns.pressureRank(db, now, 86400) or {}) do
        local m = ns.GROUND_MAPS[z.zone]
        if m and z.score > 0 then
            local r = math.min(1, .35 + z.score / 20)
            out[#out+1] = {mapID = m[1], x = m[2] + .04, y = m[3] + .04, color = {r, .12, .08}, label = ns.pressureLine(z)}
        end
    end
    return out
end

-- Prizes you can lose (0.88.0): the Crown of Bones, the Phylactery and the Wraith Walk.
-- The Crown moves only on the guild's war events (WarRecord.lua), so every member's addon works out the same holder.
-- The Phylactery is your pot carried for a multiplier. The Wraith Walk turns a death into scouting.
-- Nothing reads the combat log. Rewards are Souls and prestige marks, never Favor.
local _, ns = ...

ns.CROWN_LOST = 48 * 3600       -- a Crown-thief who keeps the Crown this long takes it for good
ns.CROWN_CLIMB = 2              -- and climbs this many tiers on the Hierarchy
ns.CROWN_MARK = 24 * 60         -- minutes of reign for Crownbearer
ns.CROWN_SOULS = 1              -- Souls for each minute of Crown glory
ns.CROWN_ENEMY = 300            -- glory needs an enemy player seen within this many seconds
ns.CROWN_PRESSURE = 3600        -- or zone pressure in the zone within this many seconds
ns.CROWN_STATUS = 300           -- seconds between the holder's status reports
ns.PHYL_GRADES = {{at = 0, mult = 1}, {at = 50, mult = 1.1}, {at = 150, mult = 1.25}, {at = 300, mult = 1.5}, {at = 600, mult = 2}}
ns.PHYL_AVENGE = 600            -- seconds guildmates have to avenge a shattered Phylactery
ns.PHYL_WRAITH_AVENGE = 900     -- or this long when the fallen reported the killer as a Wraith
ns.RALLY_RANGE = 40             -- yards from the guild rally point
ns.WRAITH_SHARE = 300           -- seconds: a guildmate's kill this soon after your Wraith sighting is shared
ns.WRAITH_SOULS = 3             -- Souls for a Wraith-assisted kill
ns.WRAITH_DEBT = 3              -- deaths to one enemy in a night for Wraith's Debt
ns.RESTLESS = 100               -- Wraith sightings that led to kills for Restless Dead

local function short(n) return ns.shortName and ns.shortName(tostring(n or "")) or tostring(n or "") end
local function same(a, b) return a ~= nil and b ~= nil and short(a):lower() == short(b):lower() end

-- The Crown of Bones ---------------------------------------------------------------------------------------------

function ns.crown(db)
    db.crown = type(db.crown) == "table" and db.crown or {}
    local c = db.crown
    c.reigns = type(c.reigns) == "table" and c.reigns or {}     -- {name, from, to, how}, newest first
    c.thefts = type(c.thefts) == "table" and c.thefts or {}     -- {thief, from, to, how}, newest first
    c.reclaims = type(c.reclaims) == "table" and c.reclaims or {} -- [week] = {[name] = n}
    c.glory = type(c.glory) == "table" and c.glory or {}        -- [week] = {[name] = minutes}
    c.avenge = type(c.avenge) == "table" and c.avenge or {}     -- [enemy] = {victim, shards, at, wraith}
    c.mine = type(c.mine) == "table" and c.mine or {reign = 0, glory = 0}
    return c
end
local function keep(list, n) while #list > n do table.remove(list) end end
local function bump(t, week, name, n)
    t[week] = type(t[week]) == "table" and t[week] or {}
    t[week][name] = (t[week][name] or 0) + (n or 1)
end
local function endReign(c, now, how)
    if not c.holder then return end
    table.insert(c.reigns, 1, {name = c.holder, from = c.since or now, to = now, how = how})
    keep(c.reigns, 40)
    c.holder, c.since, c.status = nil, nil, nil
end
local function endTheft(c, now, how)
    if not c.thief then return end
    table.insert(c.thefts, 1, {thief = c.thief, from = c.stolen or now, to = now, how = how})
    keep(c.thefts, 40)
    c.thief, c.stolen = nil, nil
end

-- A Crown-thief who kept it 48 hours: the Crown is lost and they climb two tiers on the Hierarchy.
function ns.crownTick(db, now)
    local c = ns.crown(db)
    if not (c.thief and c.stolen and now - c.stolen >= ns.CROWN_LOST) then return nil end
    local thief = c.thief
    endTheft(c, c.stolen + ns.CROWN_LOST, "lost")
    c.lost = {thief = thief, at = now}
    local from, to = 0, 0
    if ns.huntedFoe then
        local f = ns.huntedFoe(db, thief, now)
        from = f.might > 0 and f.tier or 0
        to = math.min(#ns.HUNTED_TIERS, from + ns.CROWN_CLIMB)
        f.might = math.max(f.might, ns.HUNTED_TIERS[to].at)
        ns.huntedRelevel(db)
        to = f.tier
    end
    return {kind = "lost", thief = thief, from = from, to = to}
end

-- A war event from a member. Returns what changed: {kind = "claim"|"stolen"|"reclaim"|"lost"|"avenged"|"assist", ...}
function ns.crownNoteEvent(db, record, sender, now, me)
    local out = {}
    if tonumber(record.bg) == 1 then return out end
    local c = ns.crown(db)
    local enemy = short(record.enemy)
    if enemy == "" then return out end
    local by = short(sender)
    local lost = ns.crownTick(db, now)
    if lost then out[#out+1] = lost end
    local week = type(record.week) == "string" and record.week or ns.weekKey(now)
    if record.kind == "kill" then
        if c.thief and same(c.thief, enemy) then
            endTheft(c, now, "reclaimed")
            c.holder, c.since = by, now
            bump(c.reclaims, week, by)
            out[#out+1] = {kind = "reclaim", name = by, thief = enemy}
        elseif not c.holder and not c.thief then
            c.holder, c.since, c.lost = by, now, nil
            out[#out+1] = {kind = "claim", name = by, enemy = enemy}
        end
        -- A shattered Phylactery avenged: half the shards back to the fallen, a share to the avenger.
        local a = c.avenge[enemy]
        if a then
            local window = a.wraith and ns.PHYL_WRAITH_AVENGE or ns.PHYL_AVENGE
            if now - a.at <= window and not same(a.victim, by) then
                out[#out+1] = {kind = "avenged", victim = a.victim, by = by, enemy = enemy, back = math.floor(a.shards / 2),
                    share = math.max(1, math.floor(a.shards / 4))}
            end
            if now - a.at > window or not same(a.victim, by) then c.avenge[enemy] = nil end
        end
        -- Your Wraith sighting led to a guildmate's kill.
        local w = me and ns.wraith(db).reported[enemy]
        if w and not same(by, me) and now - w <= ns.WRAITH_SHARE then
            ns.wraith(db).reported[enemy] = nil
            out[#out+1] = {kind = "assist", by = by, enemy = enemy}
        end
    elseif record.kind == "death" then
        if c.holder and same(c.holder, by) then
            endReign(c, now, "stolen")
            c.thief, c.stolen = enemy, now
            out[#out+1] = {kind = "stolen", name = by, thief = enemy}
        end
        local shards = tonumber(record.shards)
        if shards and shards > 0 then
            c.avenge[enemy] = {victim = by, shards = math.floor(shards), at = now}
        end
    elseif record.kind == "seen" and tonumber(record.wraith) == 1 then
        -- The fallen scouted their killer: the avenging window is longer.
        local a = c.avenge[enemy]
        if a and same(a.victim, by) then a.wraith = true end
    end
    for k, a in pairs(c.avenge) do if now - a.at > ns.PHYL_WRAITH_AVENGE then c.avenge[k] = nil end end
    return out
end

function ns.crownText(x)
    if x.kind == "claim" then return ("%s claims the Crown of Bones"):format(x.name) end
    if x.kind == "stolen" then return ("%s stole the Crown of Bones from %s. Kill the Crown-thief to reclaim it"):format(x.thief, x.name) end
    if x.kind == "reclaim" then return ("%s reclaims the Crown of Bones from %s"):format(x.name, x.thief) end
    if x.kind == "lost" then return ("The Crown of Bones is lost to %s, who rises to %s"):format(x.thief, ns.tierName(x.to)) end
    if x.kind == "avenged" then return ("%s avenged %s's Phylactery against %s"):format(x.by, x.victim, x.enemy) end
    if x.kind == "assist" then return ("%s killed %s, whom you saw as a Wraith"):format(x.by, x.enemy) end
    return tostring(x.kind)
end
local function span(secs)
    secs = math.max(0, math.floor(tonumber(secs) or 0))
    local h, m = math.floor(secs / 3600), math.floor(secs % 3600 / 60)
    if h >= 24 then return ("%dd %dh"):format(math.floor(h / 24), h % 24) end
    if h > 0 then return ("%dh %dm"):format(h, m) end
    return ("%dm"):format(m)
end
ns.crownSpan = span
-- One line: who has the Crown now.
function ns.crownLine(db, now)
    local c = ns.crown(db)
    if c.holder then return ("Held by %s for %s"):format(c.holder, span(now - (c.since or now))) end
    if c.thief then return ("Stolen by %s. %s left to reclaim it"):format(c.thief, span(ns.CROWN_LOST - (now - (c.stolen or now)))) end
    if c.lost then return ("Lost to %s. The next kill by a member claims it"):format(c.lost.thief) end
    return "Unclaimed. The next kill by a member claims it"
end
-- The week's record: longest reign, most reclaims, the thief who kept it longest, most glory.
function ns.crownWeek(db, now)
    local c, week = ns.crown(db), ns.weekKey(now)
    local function inWeek(at) return ns.weekKey(at) == week end
    local reign, theft = nil, nil
    local list = {}
    for _, r in ipairs(c.reigns) do list[#list+1] = r end
    if c.holder then list[#list+1] = {name = c.holder, from = c.since or now, to = now} end
    for _, r in ipairs(list) do
        if inWeek(r.to) and (not reign or r.to - r.from > reign.len) then reign = {name = r.name, len = r.to - r.from} end
    end
    local tl = {}
    for _, t in ipairs(c.thefts) do tl[#tl+1] = t end
    if c.thief then tl[#tl+1] = {thief = c.thief, from = c.stolen or now, to = now} end
    for _, t in ipairs(tl) do
        if inWeek(t.to) and (not theft or t.to - t.from > theft.len) then theft = {name = t.thief, len = t.to - t.from} end
    end
    local function top(t)
        local best, n = nil, 0
        for name, v in pairs(t[week] or {}) do if v > n or (v == n and best and name < best) then best, n = name, v end end
        return best, n
    end
    local rc, rn = top(c.reclaims)
    local gc, gn = top(c.glory)
    local out = {}
    if reign then out[#out+1] = ("Longest reign: %s, %s"):format(reign.name, span(reign.len)) end
    if rc then out[#out+1] = ("Most reclaims: %s, %d"):format(rc, rn) end
    if gc then out[#out+1] = ("Most Crown glory: %s, %s"):format(gc, ns.plural(math.floor(gn), "minute")) end
    if theft then out[#out+1] = ("Thief who kept it longest: %s, %s"):format(theft.name, span(theft.len)) end
    if #out == 0 then out[1] = "No reign this week yet." end
    return out
end
-- Crown glory: a minute flagged where the Crown is at risk. Towns, sanctuaries, rest and instances earn nothing.
function ns.crownRisk(flagged, resting, pvpType, inInstance)
    return flagged == true and not resting and pvpType ~= "sanctuary" and not inInstance
end
-- And the risk must be real: an enemy player seen lately, a Claimed Ground underfoot, or zone pressure this hour.
function ns.crownLive(db, now, zone, enemyAt)
    if enemyAt and now - enemyAt <= ns.CROWN_ENEMY then return "enemy" end
    zone = tostring(zone or "")
    if zone == "" then return nil end
    if ns.groundsFor then
        for _, z in ipairs(ns.groundsFor(db, now) or {}) do if z == zone then return "ground" end end
    end
    for _, e in ipairs(ns.pressure and ns.pressure(db).e or {}) do
        if e.t < now - ns.CROWN_PRESSURE then break end
        if e.z == zone and e.t <= now then return "pressure" end
    end
    return nil
end
function ns.crownMinute(db, me, now, risky)
    local c = ns.crown(db)
    if not same(c.holder, me) then return nil end
    c.mine.reign = (c.mine.reign or 0) + 1
    if risky then
        c.mine.glory = (c.mine.glory or 0) + 1
        bump(c.glory, ns.weekKey(now), short(me))
        return "glory"
    end
    return "reign"
end

-- The holder's status, the Grade 5 call, a Wraith's words and the rally point ride one record.
ns.CROWN_KINDS = {status = true, grade = true, wraith = true, rally = true}
function ns.buildCrown(me, kind, fields, now)
    local parts = {'{"schema":"udl.crown","version":1,"by":' .. ns.quote(me) .. ',"kind":' .. ns.quote(kind)}
    for _, k in ipairs({"zone", "text"}) do
        if fields and fields[k] ~= nil then parts[#parts+1] = ',"' .. k .. '":' .. ns.quote(tostring(fields[k]):sub(1, 120)) end
    end
    for _, k in ipairs({"glory", "map", "x", "y", "grade"}) do
        local v = fields and tonumber(fields[k])
        if v then parts[#parts+1] = ',"' .. k .. '":' .. math.floor(v + 0.5) end
    end
    parts[#parts+1] = ',"at":' .. math.floor(tonumber(now) or 0) .. "}"
    return table.concat(parts)
end
function ns.receiveCrown(db, record, sender, roster, now)
    if not roster[short(sender)] then return nil, "not a guild member" end
    if not ns.sameName(record.by, sender) then return nil, "a member speaks only for themselves" end
    if not ns.CROWN_KINDS[record.kind] then return nil, "unknown kind" end
    local c = ns.crown(db)
    local by = short(sender)
    if record.kind == "status" then
        if not same(c.holder, by) then return nil, "not the holder" end
        c.status = {zone = type(record.zone) == "string" and record.zone:sub(1, 60) or nil, at = now}
        local g = math.max(0, math.min(100000, math.floor(tonumber(record.glory) or 0)))
        local week = ns.weekKey(now)
        c.glory[week] = type(c.glory[week]) == "table" and c.glory[week] or {}
        c.glory[week][by] = math.max(c.glory[week][by] or 0, g)
        return "crown-status", by
    elseif record.kind == "rally" then
        if not (ns.huntedSeat and ns.huntedSeat(roster, by)) then return nil, "only the Arch Lich and Officers set the rally point" end
        local map, x, y = tonumber(record.map), tonumber(record.x), tonumber(record.y)
        if not (map and map > 0 and x and y and x >= 0 and x <= 10000 and y >= 0 and y <= 10000) then return nil, "invalid place" end
        db.rally = {map = math.floor(map), x = x / 10000, y = y / 10000, zone = type(record.zone) == "string" and record.zone:sub(1, 60) or "", by = by, at = now}
        return "rally", by
    end
    local text = type(record.text) == "string" and record.text:gsub("[%c|]", ""):sub(1, 120) or ""
    return "crown-" .. record.kind, {by = by, zone = type(record.zone) == "string" and record.zone:sub(1, 60) or "", text = text, grade = tonumber(record.grade)}
end

-- The Phylactery -------------------------------------------------------------------------------------------------

function ns.phylactery(db)
    db.phylactery = type(db.phylactery) == "table" and db.phylactery or {}
    local p = db.phylactery
    p.banked, p.shattered, p.best = tonumber(p.banked) or 0, tonumber(p.shattered) or 0, tonumber(p.best) or 0
    return p
end
-- The grade of a pot carried in a Phylactery: 1 to 5, and its multiplier.
function ns.phylGrade(pot)
    pot = tonumber(pot) or 0
    local g = 1
    for i, x in ipairs(ns.PHYL_GRADES) do if pot >= x.at then g = i end end
    return g, ns.PHYL_GRADES[g].mult
end
-- The bonus a bank adds: the pot times its grade's multiplier, less the pot.
function ns.phylBonus(pot)
    local _, mult = ns.phylGrade(pot)
    return math.floor((tonumber(pot) or 0) * (mult - 1) + 0.5)
end
-- Yards between two points on one map, from the map's size in yards.
function ns.yardsApart(w, h, x1, y1, x2, y2)
    if not (w and h and x1 and y1 and x2 and y2) then return nil end
    return math.sqrt(((x1 - x2) * w) ^ 2 + ((y1 - y2) * h) ^ 2)
end
-- Where a Phylactery may be banked: a town (resting), a graveyard (the Spirit Healer in your target), the rally point.
-- spot: {resting, healer, map, x, y, w, h, zone, zoneOnly}. Returns the place, or nil.
function ns.phylBankPoint(db, spot)
    if spot.resting then return "town" end
    if spot.healer then return "graveyard" end
    local r = db.rally
    if r then
        if spot.zoneOnly then return spot.zone == r.zone and "rally point" or nil end
        local d = spot.map == r.map and ns.yardsApart(spot.w, spot.h, spot.x, spot.y, r.x, r.y)
        if d and d <= ns.RALLY_RANGE then return "rally point" end
    end
    return nil
end

-- The Wraith Walk ------------------------------------------------------------------------------------------------

function ns.wraith(db)
    db.wraith = type(db.wraith) == "table" and db.wraith or {}
    local w = db.wraith
    w.nights = type(w.nights) == "table" and w.nights or {}       -- [night] = {minutes, deaths = {[enemy] = n}}
    w.reported = type(w.reported) == "table" and w.reported or {} -- [enemy] = when you saw them as a Wraith
    w.sightings, w.assists, w.walks = tonumber(w.sightings) or 0, tonumber(w.assists) or 0, tonumber(w.walks) or 0
    return w
end
-- A night runs from 6 in the morning to 6 the next morning.
function ns.nightKey(now)
    local clock = date or (os and os.date)
    return clock and clock("%Y-%m-%d", now - 6 * 3600) or tostring(math.floor((now - 6 * 3600) / 86400))
end
function ns.wraithNight(db, now)
    local w, key = ns.wraith(db), ns.nightKey(now)
    local n = type(w.nights[key]) == "table" and w.nights[key] or {minutes = 0, deaths = {}, seen = 0}
    w.nights[key] = n
    local keys = {}
    for k in pairs(w.nights) do keys[#keys+1] = k end
    table.sort(keys)
    for i = 1, #keys - 14 do w.nights[keys[i]] = nil end
    return n
end
-- A death to an enemy player: counted for the night. Returns true when it puts them in Wraith's Debt.
function ns.wraithDeath(db, enemy, now)
    local n = ns.wraithNight(db, now)
    local name = short(enemy)
    n.deaths[name] = (n.deaths[name] or 0) + 1
    return n.deaths[name] == ns.WRAITH_DEBT
end
function ns.wraithDebt(db, enemy, now)
    local n = ns.wraithNight(db, now)
    return (n.deaths[short(enemy)] or 0) >= ns.WRAITH_DEBT
end
-- An enemy seen while walking as a Wraith. Returns true the first time in this walk.
function ns.wraithSaw(db, walk, enemy, class, now)
    local name = short(enemy)
    if name == "" or walk.seen[name] then return false end
    walk.seen[name] = {at = now, class = class}
    walk.count = (walk.count or 0) + 1
    local w = ns.wraith(db)
    w.sightings = w.sightings + 1
    w.reported[name] = now
    ns.wraithNight(db, now).seen = (ns.wraithNight(db, now).seen or 0) + 1
    for k, at in pairs(w.reported) do if now - at > ns.WRAITH_SHARE then w.reported[k] = nil end end
    return true
end
function ns.wraithEnd(db, walk, now)
    local mins = math.max(0, math.floor((now - walk.start) / 60 + 0.5))
    local n = ns.wraithNight(db, now)
    n.minutes = n.minutes + mins
    ns.wraith(db).walks = ns.wraith(db).walks + 1
    return mins
end
-- The Wraith's word to the guild: how many, which classes, where. The member may add their own words.
function ns.wraithWords(walk, zone, now, extra)
    local classes, n = {}, 0
    for _, s in pairs(walk.seen) do
        if now - s.at <= 120 then
            n = n + 1
            if s.class and s.class ~= "" then classes[s.class] = (classes[s.class] or 0) + 1 end
        end
    end
    local list = {}
    for c, k in pairs(classes) do list[#list+1] = (k > 1 and (k .. " ") or "") .. c end
    table.sort(list)
    local text = n == 0 and "No enemies in sight" or ("%d %s near my corpse%s"):format(n, n == 1 and "enemy" or "enemies", #list > 0 and (": " .. table.concat(list, ", ")) or "")
    if zone and zone ~= "" then text = text .. " in " .. zone end
    extra = tostring(extra or ""):gsub("[%c|]", ""):sub(1, 60)
    if extra ~= "" then text = text .. ". " .. extra end
    return text
end
function ns.graveLine(db, now)
    local n = ns.wraithNight(db, now)
    local deaths = 0
    for _, k in pairs(n.deaths) do deaths = deaths + k end
    return ("Wraith Walk tonight: %s, %s, %d seen"):format(ns.plural(math.floor(n.minutes), "minute"), ns.plural(deaths, "death"), n.seen or 0)
end

-- Samples for /bl test and the tests.
function ns.crownSample(db, now)
    local c = ns.crown(db)
    c.holder, c.since, c.thief, c.stolen = "Morth", now - 3 * 3600, nil, nil
    c.reigns = {{name = "Bone", from = now - 9 * 3600, to = now - 4 * 3600, how = "stolen"}}
    c.thefts = {{thief = "Skarlok", from = now - 4 * 3600, to = now - 3 * 3600, how = "reclaimed"}}
    local week = ns.weekKey(now)
    c.reclaims = {[week] = {Morth = 1}}
    c.glory = {[week] = {Morth = 95, Bone = 140}}
    c.status = {zone = "Hillsbrad Foothills", at = now}
    return c
end

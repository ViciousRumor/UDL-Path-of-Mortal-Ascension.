local _, ns = ...

-- Enemy intelligence (December 17, 2026). Written for the Black Ledger from scratch.
-- What it sees: enemy players the game shows this client (nameplates, target, mouseover, focus and the targets of
-- group members). WoW: Forever closes the combat log to addons, so nothing here reads it, and an enemy the game
-- does not show is never claimed. Detection range is the game's own: nameplate distance at most.
-- Nothing here awards Favor.

ns.INTEL_EXPIRE = 60        -- seconds an enemy stays on the nearby list after last seen
ns.INTEL_TOGETHER = 15      -- enemies seen within this many seconds of each other count as together
ns.INTEL_REALERT = 120      -- seconds before the same enemy alerts again
ns.GANK_KEEP = 500          -- gank marks kept
ns.AAR_KEEP = 30            -- after-action reports kept

-- Base danger by class, our own reading of open-world fights: burst and stealth classes rank highest.
ns.CLASS_DANGER = {ROGUE = 18, MAGE = 16, WARLOCK = 16, WARRIOR = 14, HUNTER = 13, SHAMAN = 12, DRUID = 12, PALADIN = 11, PRIEST = 10}

-- Stealth spells by spell ID (every rank), and by name for clients that give the name only.
ns.STEALTH_SPELLS = {[1784] = "Stealth", [1785] = "Stealth", [1786] = "Stealth", [1787] = "Stealth",
    [1856] = "Vanish", [1857] = "Vanish", [11327] = "Vanish", [11329] = "Vanish",
    [5215] = "Prowl", [6783] = "Prowl", [9913] = "Prowl", [20580] = "Shadowmeld"}
ns.STEALTH_NAMES = {Stealth = true, Vanish = true, Prowl = true, Shadowmeld = true}
function ns.isStealthSpell(id, name)
    if id and ns.STEALTH_SPELLS[tonumber(id) or -1] then return true end
    return name ~= nil and ns.STEALTH_NAMES[tostring(name)] == true
end

function ns.intel(db)
    db.intel = type(db.intel) == "table" and db.intel or {}
    local i = db.intel
    i.ganks = type(i.ganks) == "table" and i.ganks or {}
    i.aar = type(i.aar) == "table" and i.aar or {}
    i.seenGank = type(i.seenGank) == "table" and i.seenGank or {}
    return i
end

-- Threat ---------------------------------------------------------------------------------------------------

-- A score from 0 to 100. ctx: {myLevel, kos, killedUs (guild), killedMe (you), together (enemies seen with them), tags}.
function ns.threatScore(e, ctx)
    ctx = ctx or {}
    local score = ns.CLASS_DANGER[tostring(e.class or ""):upper()] or 12
    local lvl, mine = tonumber(e.level), tonumber(ctx.myLevel)
    if lvl and lvl < 0 then score = score + 35                  -- the game shows ?? : far above you
    elseif lvl and mine then score = score + math.max(-15, math.min(30, (lvl - mine) * 4)) end
    if (ctx.together or 0) > 0 then score = score + math.min(20, ctx.together * 8) end
    if ctx.kos then score = score + 35 end
    score = score + math.min(20, (ctx.killedUs or 0) * 4) + math.min(16, (ctx.killedMe or 0) * 8)
    -- Fair-fight tags the guild has seen on them (Ganker, Camper, Cheap shot).
    score = score + math.min(15, (ctx.tags or 0) * 5)
    return math.max(0, math.min(100, math.floor(score + 0.5)))
end
function ns.threatBand(score)
    if score >= 80 then return "Deadly" elseif score >= 60 then return "High" elseif score >= 35 then return "Medium" end
    return "Low"
end

-- Nearby enemies: state is the addon's own table for this session (never saved). info: {name, class, level, guild, source}.
-- Returns the entry and whether it is new to the list.
function ns.noteEnemy(state, info, now)
    local name = ns.shortName(tostring(info.name or ""))
    if name == "" then return nil end
    local e = state[name]
    local fresh = not e or now - (e.lastSeen or 0) > ns.INTEL_EXPIRE
    if not e then e = {name = name}; state[name] = e end
    if fresh then e.firstSeen = now end
    e.class = info.class or e.class
    e.level = info.level or e.level
    e.guild = info.guild or e.guild
    e.source = info.source or e.source
    e.lastSeen = now
    return e, fresh
end

-- The nearby list, scored and sorted, dropping enemies not seen for a minute.
local function byLastSeen(a, b) return (a.lastSeen or 0) < (b.lastSeen or 0) end
local function byScore(a, b)
    if a.score ~= b.score then return a.score > b.score end
    return a.name < b.name
end
function ns.intelNearby(state, db, now, myLevel)
    local list = {}
    for name, e in pairs(state) do
        if now - (e.lastSeen or 0) > ns.INTEL_EXPIRE then state[name] = nil else list[#list+1] = e end
    end
    local g = ns.guildWar(db)
    local w = ns.warRecord(db)
    local ctx = {myLevel = myLevel}
    local n = #list
    if n > 1 then table.sort(list, byLastSeen) end
    local lo, hi = 1, 1
    for i = 1, n do
        local e = list[i]
        local t = e.lastSeen or 0
        while lo < i and t - (list[lo].lastSeen or 0) > ns.INTEL_TOGETHER do lo = lo + 1 end
        while hi < n and (list[hi + 1].lastSeen or 0) - t <= ns.INTEL_TOGETHER do hi = hi + 1 end
        local together = hi - lo
        local ge, me = g.enemies[e.name], w.enemies[e.name]
        e.kos = ns.kosFind(db, e.name) ~= nil
        e.together = together
        ctx.kos, ctx.together, ctx.killedUs, ctx.killedMe = e.kos, together, ge and ge.killedUs or 0, me and me.killedMe or 0
        ctx.tags = math.max(ns.tagCount(ge and ge.tags), ns.tagCount(me and me.tags))
        e.score = ns.threatScore(e, ctx)
        e.band = ns.threatBand(e.score)
    end
    if n > 1 then table.sort(list, byScore) end
    return list
end

-- One plain line for an enemy on the list.
function ns.enemyLine(e)
    local cls = e.class and (e.class:sub(1, 1) .. e.class:sub(2):lower()) or "?"
    local lvl = tonumber(e.level) and (tonumber(e.level) < 0 and "??" or tostring(e.level)) or "?"
    return ("%s  %s %s  %s%s"):format(e.name, cls, lvl, e.band or "Low", e.kos and "  KOS" or "")
end

-- The gank map ---------------------------------------------------------------------------------------------

-- kind: "killed" (a member died to an enemy player), "attacked" (a member was set upon) or "wraith" (seen by a member's ghost, 0.88.0).
function ns.buildGank(me, kind, enemyName, mapID, x, y, zone, now, zoneOnly)
    return '{"schema":"udl.gank","version":1,"by":' .. ns.quote(me) .. ',"kind":' .. ns.quote(kind)
        .. ',"enemy":' .. ns.quote(enemyName or "") .. (zoneOnly and "" or ',"map":' .. math.floor(tonumber(mapID) or 0)
        .. ',"x":' .. math.floor((tonumber(x) or 0) * 10000 + 0.5) .. ',"y":' .. math.floor((tonumber(y) or 0) * 10000 + 0.5))
        .. ',"zone":' .. ns.quote(zone or "") .. ',"at":' .. math.floor(tonumber(now) or 0) .. "}"
end

function ns.noteGank(db, record, sender, now, private)
    local i = ns.intel(db)
    if record.kind ~= "killed" and record.kind ~= "attacked" and record.kind ~= "wraith" then return nil, "invalid kind" end
    local map, x, y, at = tonumber(record.map), tonumber(record.x), tonumber(record.y), tonumber(record.at)
    local zoneOnly = record.map == nil and record.x == nil and record.y == nil and type(record.zone) == "string" and record.zone ~= ""
    if not at or not (zoneOnly or map and map > 0 and x and y and x >= 0 and x <= 10000 and y >= 0 and y <= 10000) then return nil, "invalid place" end
    if (record.kind ~= "wraith" or record.enemy ~= nil) and type(record.enemy) ~= "string" then return nil, "no enemy named" end
    local key = tostring(sender):lower() .. "|" .. record.kind .. "|" .. at
    if i.seenGank[key] then return "gank", key end
    i.seenGank[key] = at
    if ns.noteHarm and record.enemy ~= "" and record.kind ~= "wraith" then ns.noteHarm(record.enemy, sender, record.kind, at) end
    table.insert(i.ganks, 1, {by = ns.shortName(sender), kind = record.kind, enemy = type(record.enemy) == "string" and record.enemy ~= "" and record.enemy or nil,
        mapID = map, x = x and x / 10000, y = y and y / 10000, zone = record.zone, at = at, private = private})
    while #i.ganks > ns.GANK_KEEP do table.remove(i.ganks) end
    for k, t in pairs(i.seenGank) do if t < (now or at) - 30 * 86400 then i.seenGank[k] = nil end end
    return "gank", key
end

function ns.receiveGank(db, record, sender, roster, now)
    if not roster[sender] then return nil, "not a guild member" end
    if not ns.sameName(record.by, sender) then return nil, "a member reports only their own fights" end
    return ns.noteGank(db, record, sender, now)
end

-- The time filters of the gank map.
ns.GANK_WINDOWS = {{label = "24 hours", seconds = 86400}, {label = "7 days", seconds = 7 * 86400}, {label = "All", seconds = nil}}
function ns.gankMarks(db, now, seconds)
    local out = {}
    for _, g in ipairs(ns.intel(db).ganks) do
        if type(g) == "table" and (not seconds or (type(g.at) == "number" and g.at >= now - seconds)) then out[#out+1] = g end
    end
    return out
end
function ns.gankLabel(g)
    if g.kind == "wraith" then return ("%s saw %s as a Wraith, %s"):format(tostring(g.by or "?"), type(g.enemy) == "string" and g.enemy ~= "" and g.enemy or "an enemy", ns.displayDate(g.at, true)) end
    return ("%s %s%s, %s"):format(tostring(g.by or "?"), g.kind == "killed" and "killed" or "attacked", type(g.enemy) == "string" and g.enemy ~= "" and (" by " .. g.enemy) or "",
        ns.displayDate(g.at, true))
end

-- After-action reports --------------------------------------------------------------------------------------

-- A world PvP fight: begun when combat starts with enemy players about, ended when combat ends.
function ns.fightStart(now, zone, enemies, allies)
    local f = {start = now, zone = zone, enemies = {}, allies = {}, kills = {}, died = false}
    for _, n in ipairs(enemies or {}) do f.enemies[n] = true end
    for _, n in ipairs(allies or {}) do f.allies[n] = true end
    return f
end
function ns.fightSaw(f, name) if f and name then f.enemies[ns.shortName(name)] = true end end
function ns.fightAlly(f, name) if f and name then f.allies[ns.shortName(name)] = true end end
function ns.fightKill(f, victim) if f then f.kills[#f.kills+1] = victim and ns.shortName(victim) or "unknown" end end
function ns.fightDied(f, killer) if f then f.died = true; f.killer = killer and ns.shortName(killer) or f.killer end end
-- The death recap can arrive after the fight has closed: set the killer on the report too.
function ns.fightKiller(f, killer, tags)
    if not f then return end
    local name = killer and ns.shortName(killer) or nil
    f.died, f.killer, f.tags = true, name, tags
    if f.report then
        f.report.died, f.report.killer, f.report.tags = true, name, tags
        f.report.outcome = (type(f.report.kills) == "table" and #f.report.kills > 0) and "Traded" or "Lost"
    end
end

local function sorted(set)
    local out = {}
    for n in pairs(set) do out[#out+1] = n end
    table.sort(out)
    return out
end
-- Close the fight and keep its report. Outcome: Won (a kill, no death), Lost (you died), Traded (both), Broke off.
function ns.fightEnd(db, f, now)
    if not f then return nil end
    local enemies = sorted(f.enemies)
    if #enemies == 0 and #f.kills == 0 and not f.died then return nil end
    local outcome = (#f.kills > 0 and f.died) and "Traded" or #f.kills > 0 and "Won" or f.died and "Lost" or "Broke off"
    local r = {at = f.start, ended = now, zone = f.zone, enemies = enemies, allies = sorted(f.allies), kills = f.kills,
        died = f.died, killer = f.killer, tags = f.tags, outcome = outcome}
    local i = ns.intel(db)
    table.insert(i.aar, 1, r)
    while #i.aar > ns.AAR_KEEP do table.remove(i.aar) end
    f.report = r
    return r
end
function ns.aarText(r)
    local secs = math.max(0, (r.ended or r.at) - r.at)
    local parts = {("%s, %s, %s, %dm %02ds"):format(r.outcome, r.zone or "?", ns.displayDate(r.at, true), math.floor(secs / 60), secs % 60)}
    if #r.enemies > 0 then parts[#parts+1] = "enemies " .. table.concat(r.enemies, ", ") end
    if #r.allies > 0 then parts[#parts+1] = "with " .. table.concat(r.allies, ", ") end
    if #r.kills > 0 then parts[#parts+1] = "slain " .. table.concat(r.kills, ", ") end
    if r.died then
        local tags = ns.tagText and ns.tagText(r.tags) or ""
        parts[#parts+1] = "you died" .. (r.killer and (" to " .. r.killer) or "") .. (tags ~= "" and (" (" .. tags .. ")") or "")
    end
    return table.concat(parts, ". ") .. "."
end

local _, ns = ...

-- World PvP and battleground records. WoW: Forever hides the combat log from addons, so who killed whom is
-- worked out from what the game does show: honorable kills as they are credited, a dead enemy player in
-- your target when one is credited, the enemy player you were fighting when you died, the battleground
-- scoreboard, and enemy players seen by target, mouseover or nameplate. Nothing here awards Favor.

local function short(name) return ns.shortName(tostring(name or "")) end

-- Your own record -----------------------------------------------------------------------------------------

function ns.warRecord(db)
    db.war = type(db.war) == "table" and db.war or {}
    local w = db.war
    w.kills = w.kills or {}        -- {at, enemy, class, zone}
    w.deaths = w.deaths or {}      -- {at, killer, class, zone, pvp}
    w.enemies = w.enemies or {}    -- [name] = {class, guild, killedMe, iKilled, lastSeen, lastZone}
    w.streak = w.streak or 0
    w.bestStreak = w.bestStreak or 0
    w.recaps = w.recaps or {}      -- battleground recaps, newest first
    if type(w.totals) ~= "table" then
        local named, wanted, pvpDeaths = 0, 0, 0
        for _, k in ipairs(w.kills) do
            if k.enemy then named = named + 1 end
            if k.wanted then wanted = wanted + 1 end
        end
        for _, d in ipairs(w.deaths) do
            if d.pvp and not d.blooding then pvpDeaths = pvpDeaths + 1 end
        end
        w.totals = {kills = #w.kills, deaths = #w.deaths, pvpDeaths = pvpDeaths, named = named, wanted = wanted}
    end
    return w
end
local function keep(list, n) while #list > n do table.remove(list) end end
local function enemy(w, name, class, guild)
    local e = w.enemies[name] or {killedMe = 0, iKilled = 0}
    if class and class ~= "" then e.class = class end
    if guild and guild ~= "" then e.guild = guild end
    w.enemies[name] = e
    return e
end

-- A kill streak's name, from the second kill on.
ns.STREAK_NAMES = {[2] = "Double kill", [3] = "Triple kill", [4] = "Rampage", [5] = "Reaper's harvest", [10] = "Unstoppable", [15] = "Myrkul's chosen"}
function ns.streakName(n)
    local best
    for at, name in pairs(ns.STREAK_NAMES) do if n >= at and (not best or at > best) then best = at end end
    return best and ns.STREAK_NAMES[best] or nil
end

-- An honorable kill was credited. victim is the dead enemy player in your target, when there is one.
-- Returns the new streak and whether it just reached a named step.
function ns.warKill(db, now, victim, class, zone, guild, tags)
    local w = ns.warRecord(db)
    w.streak = w.streak + 1
    if w.streak > w.bestStreak then w.bestStreak = w.streak end
    -- A wanted enemy (Kill on Sight, or this week's Most Wanted) counts apart in the 24-hour tracking.
    local wanted = victim and ns.wantedReason and ns.wantedReason(db, victim, now) ~= nil or nil
    w.totals.kills = (w.totals.kills or 0) + 1
    if victim then w.totals.named = (w.totals.named or 0) + 1 end
    if wanted then w.totals.wanted = (w.totals.wanted or 0) + 1 end
    tags = ns.cleanTags and ns.cleanTags(tags) or {}
    table.insert(w.kills, 1, {at = now, enemy = victim and short(victim) or nil, class = class, zone = zone, wanted = wanted,
        tags = #tags > 0 and tags or nil})
    keep(w.kills, 300)
    if victim then
        local e = enemy(w, short(victim), class, guild)
        e.iKilled = e.iKilled + 1
        e.lastSeen, e.lastZone = now, zone
    end
    return w.streak, ns.STREAK_NAMES[w.streak] ~= nil
end

-- You died. killer is who the game's death recap names, or else the enemy you were fighting.
-- extra: {how = "recap" or "guess", level (theirs), tags (fair-fight tag keys)}.
function ns.warDeath(db, now, killer, class, zone, pvp, guild, extra)
    local w = ns.warRecord(db)
    local streak = w.streak
    w.streak = 0
    extra = extra or {}
    w.totals.deaths = (w.totals.deaths or 0) + 1
    if pvp and not extra.blooding then w.totals.pvpDeaths = (w.totals.pvpDeaths or 0) + 1 end
    local tags = ns.cleanTags and ns.cleanTags(extra.tags) or {}
    table.insert(w.deaths, 1, {at = now, killer = killer and short(killer) or nil, class = class, zone = zone, pvp = pvp and true or nil, streak = streak,
        how = killer and extra.how or nil, level = killer and tonumber(extra.level) or nil, tags = #tags > 0 and tags or nil})
    keep(w.deaths, 200)
    if killer then
        local e = enemy(w, short(killer), class, guild)
        e.killedMe = e.killedMe + 1
        e.lastSeen, e.lastZone = now, zone
        e.tags = e.tags or {}
        for _, t in ipairs(tags) do e.tags[t] = (e.tags[t] or 0) + 1 end
    end
    return streak
end

-- An enemy player was seen.
function ns.warSeen(db, now, name, class, zone, guild)
    local w = ns.warRecord(db)
    local e = enemy(w, short(name), class, guild)
    e.lastSeen, e.lastZone = now, zone
end

function ns.warTotals(db, from)
    local w = ns.warRecord(db)
    local t = {kills = 0, deaths = 0, pvpDeaths = 0, named = 0, wanted = 0}
    for _, k in ipairs(w.kills) do
        if k.at >= (from or 0) then
            t.kills = t.kills + 1
            if k.enemy then t.named = t.named + 1 end
            if k.wanted then t.wanted = t.wanted + 1 end
        end
    end
    for _, d in ipairs(w.deaths) do if d.at >= (from or 0) then t.deaths = t.deaths + 1; if d.pvp and not d.blooding then t.pvpDeaths = t.pvpDeaths + 1 end end end
    if not from or from <= 0 then
        local tot = w.totals
        t.kills = math.max(t.kills, tot.kills or 0)
        t.deaths = math.max(t.deaths, tot.deaths or 0)
        t.pvpDeaths = math.max(t.pvpDeaths, tot.pvpDeaths or 0)
        t.named = math.max(t.named, tot.named or 0)
        t.wanted = math.max(t.wanted, tot.wanted or 0)
    end
    return t
end

-- The guild's war: shared deaths and kills, Most Wanted and kill on sight -----------------------------

-- extra (0.87.0, optional): pack (other enemies seen near), level (the enemy's), mine (the member's level), for traits,
-- and bg (1 in a battleground or arena), so the Hierarchy counts the open world only by default.
function ns.buildWarEvent(me, kind, enemyName, class, zone, now, guild, tags, extra)
    tags = ns.cleanTags and ns.cleanTags(tags) or {}
    local more = ""
    -- 0.88.0: wraith (1 for a Wraith sighting).
    for _, k in ipairs({"pack", "level", "mine", "bg", "wraith", "pact", "vow", "guess", "inst", "duel", "noguild", "battle"}) do
        local v = type(extra) == "table" and tonumber(extra[k])
        if v then more = more .. ',"' .. k .. '":' .. math.floor(math.max(-1, math.min(v, 999))) end
    end
    -- 0.142.0 (Strikes.lua): when a death counts toward Kill on Sight, its server time and the killer's surname.
    if type(extra) == "table" and tonumber(extra.stamp) then more = more .. ',"stamp":' .. ("%d"):format(extra.stamp) end
    -- 0.179.0 (GuildHunt.lua): the server time of a kill that counts for a hunt its killer signed up for.
    if type(extra) == "table" and tonumber(extra.hunt) then more = more .. ',"hunt":' .. ("%d"):format(extra.hunt) end
    -- 0.180.0 (CityRaid.lua): a kill in an Alliance capital from a raid of ten guildmates or more carries how many they were.
    if type(extra) == "table" and tonumber(extra.city) then more = more .. ',"city":' .. ("%d"):format(extra.city) end
    if type(extra) == "table" and type(extra.sur) == "string" and extra.sur ~= "" then more = more .. ',"sur":' .. ns.quote(extra.sur:sub(1, 30)) end
    return '{"schema":"udl.war-event","version":1,"by":' .. ns.quote(me) .. ',"kind":' .. ns.quote(kind)
        .. (#tags > 0 and (',"tags":' .. ns.quote(table.concat(tags, ","))) or "") .. more
        .. ',"enemy":' .. ns.quote(enemyName) .. ',"class":' .. ns.quote(class or "") .. ',"guild":' .. ns.quote(guild or "")
        .. ',"zone":' .. ns.quote(zone or "") .. ',"week":' .. ns.quote(ns.weekKey(now)) .. ',"at":' .. ns.quote(ns.timestamp(now)) .. "}"
end
function ns.buildKos(me, enemyName, add, note, now)
    return '{"schema":"udl.kos","version":1,"by":' .. ns.quote(me) .. ',"enemy":' .. ns.quote(enemyName)
        .. ',"add":' .. (add and "true" or "false") .. ',"note":' .. ns.quote(tostring(note or ""):sub(1, 100))
        .. ',"t":' .. ("%d"):format(tonumber(now) or 0) .. ',"at":' .. ns.quote(ns.timestamp(now)) .. "}"
end

local function guildWar(db)
    db.guildWar = type(db.guildWar) == "table" and db.guildWar or {}
    local g = db.guildWar
    g.enemies = g.enemies or {}   -- [name] = {class, guild, killedUs, weKilled, week = {[week] = {killedUs, weKilled}}, lastSeen, lastZone, lastBy, victims}
    g.kos = g.kos or {}           -- [name] = {by, note, at}
    g.seen = g.seen or {}         -- event keys already counted
    return g
end
ns.guildWar = guildWar

-- Keep only the requested leaders for each period. Sightings change details,
-- not rank. Read those details live so alerts still cost little in a crowd.
local wanted = setmetatable({}, {__mode = "k"})
function ns.wantedChanged(db)
    if db.guildWar then wanted[db.guildWar] = nil end
end

-- Record a guild member's kill, death or sighting. Used for one's own events too.
function ns.noteWarEvent(db, record, sender, now)
    local g = guildWar(db)
    local name = short(record.enemy)
    if name == "" then return nil, "no enemy" end
    local key = tostring(sender):lower() .. "|" .. tostring(record.kind) .. "|" .. name:lower() .. "|" .. tostring(record.at)
    if g.seen[key] then return "war-event", name end
    g.seen[key] = now
    -- 0.142.0: one death is counted once, even when it is sent again with another time on it.
    if ns.deathCounts and ns.deathCounts(record) and ns.deathKnown(db, sender, tonumber(record.stamp)) then return "war-event", name end
    local fresh = g.enemies[name] == nil
    local e = g.enemies[name] or {killedUs = 0, weKilled = 0, week = {}, victims = {}}
    if fresh then e.from = short(sender) end   -- 0.255.0: whose report brought the name here, for ns.warMemberTrim
    if record.class and record.class ~= "" then e.class = record.class end
    if record.guild and record.guild ~= "" then e.guild = record.guild end
    -- 0.253.0: a week there was. A made-up one filled the enemy's list and showed nowhere.
    local week = ns.weekKey(now)
    for back = 1, 4 do if record.week == ns.weekKey(now - back * 7 * 86400) then week = record.week; break end end
    e.week[week] = e.week[week] or {killedUs = 0, weKilled = 0}
    if record.kind ~= "seen" then ns.wantedChanged(db) end
    if record.kind == "death" then
        e.killedUs = e.killedUs + 1
        e.week[week].killedUs = e.week[week].killedUs + 1
        e.victims[short(sender)] = (e.victims[short(sender)] or 0) + 1
        e.week[week].victims = e.week[week].victims or {}
        e.week[week].victims[short(sender)] = (e.week[week].victims[short(sender)] or 0) + 1
        -- Fair-fight tags the member's own addon set (Recap.lua). Only known tags are kept.
        local tags = ns.cleanTags and ns.cleanTags(record.tags) or {}
        if #tags > 0 then
            e.tags = e.tags or {}
            for _, t in ipairs(tags) do if t ~= "giant" then e.tags[t] = (e.tags[t] or 0) + 1 end end
        end
    elseif record.kind == "kill" then
        e.weKilled = e.weKilled + 1
        e.week[week].weKilled = e.week[week].weKilled + 1
        e.lastKillAt, e.lastKillBy = now, short(sender)
        e.lastKillZone = (type(record.zone) == "string" and record.zone ~= "") and record.zone or nil
        e.lastKillBg = tonumber(record.bg) == 1 or nil
        e.lastKillDuel = tonumber(record.duel) == 1 or nil
        e.lastKillNoGuild = (not record.guild or record.guild == "") and true or nil
    end
    e.lastSeen, e.lastZone, e.lastBy = now, record.zone, short(sender)
    e.lastBg = tonumber(record.bg) == 1 or nil   -- 0.255.0: for a war tag on this report (Wars.lua)
    g.enemies[name] = e
    if fresh then ns.warMemberTrim(db, e.from) end
    if ns.kosSpell and ns.kosSpell(db, record.enemy) then ns.kosSettle(db) end
    if ns.mercyEvent then pcall(ns.mercyEvent, db, record, sender, now) end
    if ns.kosEvent then pcall(ns.kosEvent, db, record, sender, now) end
    -- Zone pressure counts each guild kill and death once (WarRoom.lua).
    if ns.notePressure and (record.kind == "death" or record.kind == "kill") then pcall(ns.notePressure, db, record.zone, record.kind, now) end
    -- Wars and the Black List (Wars.lua) count it too, and tell the screen what to announce.
    if record.kind == "death" or record.kind == "kill" then
        if ns.matchupNote then pcall(ns.matchupNote, db, record, ns.memberClass and ns.memberClass(sender)) end
        if record.kind == "death" and ns.noteHarm then ns.noteHarm(record.enemy, sender, "killed", now) end
        if ns.seasonNoteEvent then pcall(ns.seasonNoteEvent, db, record, now, sender) end
        if ns.groundNoteEvent then
            local ok, hit = pcall(ns.groundNoteEvent, db, record, sender, now)
            if ok and hit and ns.groundHitHook then pcall(ns.groundHitHook, hit) end
        end
    end
    -- The Hierarchy of the Hunted (Hunted.lua) climbs, scars and learns traits from every event.
    if ns.huntedNoteEvent then
        local ok, changes = pcall(ns.huntedNoteEvent, db, record, sender, now)
        if ok and ns.huntedHook then for _, c in ipairs(changes) do pcall(ns.huntedHook, c, sender) end end
    end
    -- The Crown of Bones and Wraith assists (Crown.lua).
    if ns.crownNoteEvent then
        local ok, changes = pcall(ns.crownNoteEvent, db, record, sender, now, ns.me, ns.crownGone)
        if ok and ns.crownHook then for _, c in ipairs(changes) do pcall(ns.crownHook, c, sender) end end
        if ok and ns.scribeNote then for _, c in ipairs(changes) do pcall(ns.scribeLine, db, "crown", c, sender, now) end end
    end
    -- Blood Pacts, Wardens' saves and Lure catches (Bonds.lua).
    if ns.bondNoteEvent then
        local ok, changes = pcall(ns.bondNoteEvent, db, record, sender, now, ns.me)
        if ok and ns.bondHook then for _, c in ipairs(changes) do pcall(ns.bondHook, c, sender) end end
        if ok and ns.scribeNote then for _, c in ipairs(changes) do pcall(ns.scribeLine, db, "bond", c, sender, now) end end
    end
    -- The Bone Scribe (Scribe.lua) counts the deed and writes the notable ones. The Oracle hears a subject fall.
    if ns.scribeNote then pcall(ns.scribeLine, db, "war", record, sender, now) end
    if ns.oracleNoteKill and record.kind == "kill" and tonumber(record.bg) ~= 1 then pcall(ns.oracleNoteKill, db, record.enemy, now) end
    -- Myrkul's Omens (Myrkul.lua) keep every sighting by zone and hour.
    if ns.omenNote and ns.featureOn and ns.featureOn(db.ui, "omens") then pcall(ns.omenNote, db, record, now) end
    if ns.warNoteEvent and (record.kind == "death" or record.kind == "kill") then
        local ok, hits = pcall(ns.warNoteEvent, db, record, sender, now)
        if ok and ns.warHitHook then for _, h in ipairs(hits) do pcall(ns.warHitHook, h) end end
    end
    -- Forget old counted-event keys periodically instead of scanning on every single event.
    g._seenAdded = (g._seenAdded or 0) + 1
    if g._seenAdded >= 200 then
        g._seenAdded = 0
        ns.warPruneSeen(g, now)
    end
    return "war-event", name
end

ns.WAR_SEEN_MAX = 2000
function ns.warPruneSeen(g, now)
    if type(g) ~= "table" or type(g.seen) ~= "table" then return end
    local cutoff, n = now - 14 * 86400, 0
    for k, t in pairs(g.seen) do
        if type(t) ~= "number" or t < cutoff then g.seen[k] = nil
        else n = n + 1 end
    end
    if n > ns.WAR_SEEN_MAX then
        local rows = {}
        for k, t in pairs(g.seen) do rows[#rows+1] = {k = k, t = t} end
        table.sort(rows, function(a, b) return a.t < b.t end)
        for i = 1, n - ns.WAR_SEEN_MAX do g.seen[rows[i].k] = nil end
    end
end

-- 0.255.0 (Decide 225): what one member brings to the guild's book of enemies. A name counts for the member whose report
-- brought it here. While the book holds more than ns.ENEMIES_KEPT, a member who brought over half of that loses their own
-- names first, the longest unseen first, so made-up names cannot push out the names others met.
-- Names on Kill on Sight stay. A name written before this version says nothing about who brought it, and stays too.
ns.ENEMIES_MEMBER = 500
local function warMemberSort(a, b)
    if a.at ~= b.at then return a.at > b.at end
    return a.key < b.key
end
function ns.warMemberTrim(db, who)
    local g, n = guildWar(db), 0
    for name, e in pairs(g.enemies) do
        if e.from == who and not g.kos[name] then n = n + 1 end
    end
    if n <= ns.ENEMIES_MEMBER then return end
    local rows = {}
    for name, e in pairs(g.enemies) do
        if e.from == who and not g.kos[name] then
            rows[#rows + 1] = {at = tonumber(e.lastSeen) or 0, key = name}
        end
    end
    table.sort(rows, warMemberSort)
    for i = ns.ENEMIES_MEMBER + 1, #rows do g.enemies[rows[i].key] = nil end
    ns.wantedChanged(db)
end

-- 0.253.0: both books of enemies grew with every name for as long as the guild plays. Over the limit, those met least
-- and not seen for a month go first. Names on Kill on Sight and names with your own note stay. Weeks gone by are not read.
ns.ENEMIES_KEPT = 1000
function ns.warTrim(db, now)
    ns.wantedChanged(db)
    local g, w = guildWar(db), ns.warRecord(db)
    ns.warPruneSeen(g, now)
    local weeks = {[ns.weekKey(now - 7 * 86400)] = true, [ns.weekKey(now)] = true, [ns.weekKey(now + 7 * 86400)] = true}
    for _, e in pairs(g.enemies) do
        for week in pairs(e.week or {}) do if not weeks[week] then e.week[week] = nil end end
    end
    local function trim(book, a, b, stays)
        local n, old = 0, {}
        for name, e in pairs(book) do
            n = n + 1
            local seen = tonumber(e.lastSeen) or 0
            if seen < now - 30 * 86400 and not stays(name) then old[#old+1] = {name = name, met = (tonumber(e[a]) or 0) + (tonumber(e[b]) or 0), seen = seen} end
        end
        if n <= ns.ENEMIES_KEPT then return end
        table.sort(old, function(x, y)
            if x.met ~= y.met then return x.met < y.met end
            if x.seen ~= y.seen then return x.seen < y.seen end
            return x.name < y.name
        end)
        for i = 1, math.min(#old, n - ns.ENEMIES_KEPT) do book[old[i].name] = nil end
    end
    trim(g.enemies, "killedUs", "weKilled", function(name) return g.kos[name] ~= nil end)
    trim(w.enemies, "killedMe", "iKilled", function(name) return ns.enemyNote(db, name) ~= nil end)
end

function ns.receiveWar(db, json, record, sender, me, roster, now)
    now = now or (GetServerTime and GetServerTime() or time())
    local member = roster[sender]
    if not member then return nil, "not a guild member" end
    if record.schema == "udl.war-event" then
        if not ns.sameName(record.by, sender) then return nil, "a member reports only their own fights" end
        if record.kind ~= "death" and record.kind ~= "kill" and record.kind ~= "seen" then return nil, "invalid kind" end
        if type(record.enemy) ~= "string" or record.enemy == "" then return nil, "no enemy" end
        return ns.noteWarEvent(db, record, sender, now)
    elseif record.schema == "udl.kos" then
        -- 0.172.0: Inner Council adds a name with a reason, Knights too by their rule. Only Inner Council takes one off.
        -- A member who turned Kill on Sight sync off keeps their own list as it is.
        if db.ui and db.ui.kosSync == false and not ns.sameName(sender, me) then return nil, "Kill on Sight sync is off" end
        if type(record.enemy) ~= "string" or record.enemy == "" then return nil, "no enemy" end
        if not ns.sameName(record.by, sender) then return nil, "a member speaks only for themselves" end
        -- 0.142.0: dated, so the newest action wins (Strikes.lua).
        return ns.kosHand(db, record, sender, member.rank, now, roster)
    end
    return nil, "unknown"
end

-- How many fair-fight tags an enemy carries in all (Giant slayer is about us, not them).
function ns.tagCount(tags)
    if type(tags) ~= "table" then return 0 end
    local n = 0
    for k, v in pairs(tags) do if k ~= "giant" then n = n + (tonumber(v) or 0) end end
    return n
end

-- Most Wanted: the enemies who killed guild members most, this week or all told.
local function wantedRows(g, week, allTime, limit)
    local cache = wanted[g]
    if not cache or cache.enemies ~= g.enemies or cache.kos ~= g.kos then
        cache = {enemies = g.enemies, kos = g.kos}
        wanted[g] = cache
    end
    local period = allTime and "all" or "week"
    local top = cache[period]
    if top and (allTime or top.week == week) and top.limit >= limit then return top.rows end
    limit = math.max(5, limit)
    local list = {}
    for name, e in pairs(g.enemies) do
        local wk = e.week and e.week[week]
        local n = allTime and e.killedUs or (wk and wk.killedUs or 0)
        if n > 0 or g.kos[name] then
            local victims
            if allTime then
                victims = 0
                for _ in pairs(e.victims or {}) do victims = victims + 1 end
            elseif wk and wk.victims then
                victims = 0
                for _ in pairs(wk.victims) do victims = victims + 1 end
            elseif n == 0 then
                victims = 0
            end
            list[#list+1] = {name = name, killedUs = n, victims = victims, kos = g.kos[name] ~= nil,
                weKilled = allTime and e.weKilled or (wk and wk.weKilled or 0), tagCount = ns.tagCount(e.tags)}
        end
    end
    -- Kill on Sight names show too (December 17, 2026), even before they have killed anyone.
    for name in pairs(g.kos) do
        if not g.enemies[name] then
            list[#list+1] = {name = name, killedUs = 0, weKilled = 0, victims = 0, kos = true}
        end
    end
    table.sort(list, function(a, b)
        if a.killedUs ~= b.killedUs then return a.killedUs > b.killedUs end
        if a.kos ~= b.kos then return a.kos end
        if (a.tagCount or 0) ~= (b.tagCount or 0) then return (a.tagCount or 0) > (b.tagCount or 0) end
        return a.name < b.name
    end)
    local rows = {}
    for i = 1, math.min(limit, #list) do rows[i] = list[i] end
    cache[period] = {rows = rows, week = week, limit = limit}
    return rows
end

function ns.mostWanted(db, now, allTime, limit)
    local g, out = guildWar(db), {}
    limit = limit or 10
    local rows = wantedRows(g, ns.weekKey(now), allTime, limit)
    for i = 1, math.min(#rows, limit) do
        local r = rows[i]
        local e, k = g.enemies[r.name], g.kos[r.name]
        local row = {name = r.name, killedUs = r.killedUs, weKilled = r.weKilled, victims = r.victims, kos = r.kos}
        if e then
            row.class, row.guild, row.tags, row.tagCount = e.class, e.guild, e.tags, r.tagCount or 0
            row.lastSeen, row.lastZone, row.lastBy = e.lastSeen, e.lastZone, e.lastBy
        end
        if k then row.kosNote = k.note end
        out[i] = row
    end
    return out
end

-- Whether a seen enemy should raise an alert: on the kill-on-sight list, or among this week's five most wanted.
function ns.wantedReason(db, name, now)
    local g = guildWar(db)
    local n = short(name)
    local k = ns.kosFind(db, name)
    if k then return "Kill on Sight" .. (k.note ~= "" and (": " .. k.note) or "") end
    for i, w in ipairs(wantedRows(g, ns.weekKey(now), false, 5)) do
        if i > 5 then break end
        if w.name == n then return ("Most Wanted #%d: killed %d guild member%s this week"):format(i, w.killedUs, w.killedUs == 1 and "" or "s") end
    end
end

-- Rivals, private notes and revenge ----------------------------------------------------------------------

-- The enemies who killed you most (field "killedMe") or whom you killed most (field "iKilled"), all told.
function ns.rivals(db, field, limit)
    local w = ns.warRecord(db)
    local list = {}
    for name, e in pairs(w.enemies) do
        local n = tonumber(e[field]) or 0
        if n > 0 then list[#list+1] = {name = name, n = n, class = e.class, guild = e.guild} end
    end
    table.sort(list, function(a, b) if a.n ~= b.n then return a.n > b.n end return a.name < b.name end)
    for i = (limit or 3) + 1, #list do list[i] = nil end
    return list
end

-- Your own notes on enemy players. They stay on this character and are never sent to anyone.
-- The name a note is kept under. Typed in small letters it is still the same enemy.
function ns.noteName(notes, name)
    name = short(name)
    if notes[name] == nil then for n in pairs(notes) do if ns.sameName(n, name) then return n end end end
    return name
end
function ns.enemyNote(db, name)
    local w = ns.warRecord(db)
    return w.notes and w.notes[ns.noteName(w.notes, name)] or nil
end
function ns.setEnemyNote(db, name, text)
    local w = ns.warRecord(db)
    w.notes = type(w.notes) == "table" and w.notes or {}
    text = tostring(text or ""):gsub("^%s+", ""):gsub("%s+$", "")
    text = ns.utf8CutBytes and ns.utf8CutBytes(text, 120) or text:sub(1, 120)
    w.notes[ns.noteName(w.notes, name)] = text ~= "" and text or nil
    return text ~= ""
end

-- Revenge: the enemy killed you within the last hour. Returns the minutes since, and where.
ns.REVENGE_WINDOW = 3600
function ns.revengeFor(db, name, now)
    local w = ns.warRecord(db)
    local n = short(name)
    for _, d in ipairs(w.deaths) do
        if now - d.at > ns.REVENGE_WINDOW then return nil end
        if d.killer == n then return math.max(0, math.floor((now - d.at) / 60)), d.zone end
    end
end

-- Battleground recaps ------------------------------------------------------------------------------------

-- A foreign namesake is still a competitor. Never choose between two
-- possible player rows by their order on the board.
function ns.scorePlayer(rows, me)
    local mine
    for _, r in ipairs(rows or {}) do
        if ns.sameName(r.name, me) and (not rows.localRealm or not r.realm or rows.localRealm == r.realm) then
            if mine then return nil end
            mine = r
        end
    end
    return mine
end

-- rows: the scoreboard as {name, kb, hk, deaths, honor, faction}; me: your name; won: true, false or nil.
function ns.battlegroundRecap(rows, me, place, won, now)
    local mine = ns.scorePlayer(rows, me)
    if not mine then return nil end
    local function placeBy(key)
        if rows.incomplete or mine[key] == nil then return nil end
        local better = 0
        for _, r in ipairs(rows) do
            if r[key] == nil then return nil end
            if r[key] > mine[key] then better = better + 1 end
        end
        return better + 1
    end
    return {at = now, place = place, won = won, kb = mine.kb, hk = mine.hk, deaths = mine.deaths, honor = mine.honor,
        kbPlace = placeBy("kb"), hkPlace = placeBy("hk"), players = #rows}
end
function ns.addRecap(db, recap)
    local w = ns.warRecord(db)
    table.insert(w.recaps, 1, recap)
    keep(w.recaps, 50)
end
function ns.matchHeadline(r)
    local result = r.won == true and "Victory" or r.won == false and "Defeat" or "Match over"
    if (r.mates or 0) > 0 then result = result .. " with " .. ns.plural(r.mates, "guildmate") end
    return result .. (r.honor and (". " .. r.honor .. " Honor") or "")
end
function ns.matchScore(value, place, players)
    if value == nil then return "N/A" end
    if not place then return tostring(value) end
    return value .. " (#" .. place .. (players and " of " .. players or "") .. ")"
end
function ns.recapText(r)
    local function score(v, label, rank, players)
        if v == nil then return label .. "s unavailable" end
        return ns.plural(v, label) .. (rank and (" (#" .. rank .. (players and " of " .. players or "") .. ")") or "")
    end
    return ("%s%s: %s, %s, %s%s"):format(
        tostring(r.place or "Battleground"), r.won == true and " (won)" or r.won == false and " (lost)" or "",
        score(r.kb, "killing blow", r.kbPlace, r.players), score(r.hk, "honorable kill", r.hkPlace),
        score(r.deaths, "death"), r.honor == nil and ", honor unavailable" or r.honor > 0 and (", " .. r.honor .. " honor") or "")
end
function ns.recapTotals(db, from)
    local t = {matches = 0, wins = 0, kb = 0, hk = 0, deaths = 0}
    for _, r in ipairs(ns.warRecord(db).recaps) do
        if r.at >= (from or 0) then
            t.matches = t.matches + 1
            if r.won then t.wins = t.wins + 1 end
            t.kb = t.kb and r.kb and t.kb + r.kb
            t.hk = t.hk and r.hk and t.hk + r.hk
            t.deaths = t.deaths and r.deaths and t.deaths + r.deaths
        end
    end
    return t
end

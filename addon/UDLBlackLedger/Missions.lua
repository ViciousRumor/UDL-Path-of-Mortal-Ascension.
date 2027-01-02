local _, ns = ...

-- PvP goals for one member (0.193.0): War missions, Trespass and the Match goal. Only the rules are here, nothing of the game.
-- All of it stays on this character: nothing is sent to the guild. Each reward is paid once by ns.pvePay, by the server's day.

ns.addFeature({key = "warmissions", name = "War missions", line = "Pick 1 of 3 missions each day on the War Room for 10 Souls", group = "PvP"})
ns.addFeature({key = "trespass", name = "Trespass", line = "Walk into 3 enemy towns, flagged, and live 2 minutes in each. 2, 4 and 8 Souls", group = "PvP", trackers = {"war"}})
ns.addFeature({key = "matchgoal", name = "Match goal", line = "Pick a goal before a battleground. 3 Souls when you meet it and stay to the end", group = "PvP"})
ns.addAlert({key = "warmission", name = "War mission done", feature = "warmissions", group = "PvP", sound = "legendary", cooldown = 0})
ns.addAlert({key = "trespass", name = "Trespass: a town is done, or you died in it", feature = "trespass", group = "PvP", sound = "rush", cooldown = 0})
ns.addAlert({key = "matchgoal", name = "Match goal met", feature = "matchgoal", group = "PvP", sound = "legendary", cooldown = 0})
local function set(feature, key, name, line, choices, default) ns.addPveSet({key = key, name = name, line = line, choices = choices, default = default, feature = feature}) end
set("warmissions", "missionsouls", "War missions: Souls", "For a finished mission", {0, 3, 5, 10, 15, 20}, 10)
set("warmissions", "missionday", "War missions: times a day", "Missions that pay a member in one day", {1, 2, 3}, 1)
set("warmissions", "missionminutes", "War missions: Hold", "Minutes on one ground, flagged and moving", {5, 10, 15, 20, 30}, 10)
set("warmissions", "missionkills", "War missions: Strike", "Different enemies to kill in its zone", {1, 2, 3, 5, 8}, 3)
set("warmissions", "missionspots", "War missions: Scout", "Different enemies to spot in one zone", {3, 5, 8, 10}, 5)
set("trespass", "trespass1", "Trespass: first town", "For the first town of the day", {0, 1, 2, 3, 5}, 2)
set("trespass", "trespass2", "Trespass: second town", "For the second town of the day", {0, 2, 4, 6, 8}, 4)
set("trespass", "trespass3", "Trespass: third town", "For the third town of the day", {0, 4, 8, 10, 15}, 8)
set("trespass", "trespassminutes", "Trespass: minutes", "How long to stay alive in each town", {1, 2, 3, 5}, 2)
set("trespass", "trespassgroup", "Trespass: group size", "The largest group that counts", {1, 2, 3, 5}, 3)
set("trespass", "trespassyards", "Trespass: town size", "Yards around its flight point that count", {60, 80, 100, 150, 200}, 100)
set("matchgoal", "goalsouls", "Match goal: Souls", "For a goal that is met, win or lose", {0, 1, 2, 3, 5}, 3)
set("matchgoal", "goalday", "Match goal: matches a day", "Matches that pay a member in one day", {1, 2, 3, 5}, 3)
set("matchgoal", "goalkb", "Match goal: killing blows", "Killing blows for this goal", {3, 5, 8, 10}, 5)
set("matchgoal", "goaldeaths", "Match goal: deaths", "The most deaths this goal allows", {1, 2, 3, 5}, 3)
set("matchgoal", "goalleast", "Match goal: kills with few deaths", "Honorable kills few deaths needs too", {3, 5, 8, 10}, 5)
set("matchgoal", "goalhk", "Match goal: honorable kills", "Honorable kills for this goal", {5, 10, 15, 20}, 10)

-- War missions. -----------------------------------------------------------------------------------------------------------
ns.MISSIONS = {{key = "hold", name = "Hold", need = "missionminutes"}, {key = "strike", name = "Strike", need = "missionkills"}, {key = "scout", name = "Scout", need = "missionspots"}}
ns.MISSION_BY = {}
for _, m in ipairs(ns.MISSIONS) do ns.MISSION_BY[m.key] = m end
ns.MISSION_PAY = {key = "mission", souls = "missionsouls", limit = "missionday", per = "day", countZero = true}
ns.MISSION_IDLE = 120   -- seconds without a step or a fight, and minutes and sightings stop counting

-- {key, zone (Strike only), day, by = {zone = count}, seen = {"zone|name" = true}}. No key: nothing is picked.
function ns.mission(db)
    local m = ns.pvePart(db, "mission")
    if m.key and not ns.MISSION_BY[m.key] then m.key = nil end
    m.by, m.seen = type(m.by) == "table" and m.by or {}, type(m.seen) == "table" and m.seen or {}
    m.parts = type(m.parts) == "table" and m.parts or {}
    return m
end
-- Hands-free: with nothing picked, each of the three keeps its own count. {by, seen, zone and day (Strike only)}.
function ns.missionPart(db, key)
    local parts = ns.mission(db).parts
    parts[key] = type(parts[key]) == "table" and parts[key] or {by = {}, seen = {}}
    return parts[key]
end
-- The zone of a Strike that nobody picked. It stays once a kill counted there, until the mission is done.
function ns.missionStrike(db, zone, now)
    local p, day = ns.missionPart(db, "strike"), ns.dayKey(now)
    if not (p.zone and p.by[p.zone]) then p.zone, p.day = zone, day end
    return p.zone
end
function ns.missionClear(db)
    local m = ns.mission(db)
    m.key, m.zone, m.day, m.by, m.seen, m.parts = nil, nil, nil, {}, {}, {}
end
function ns.missionDone(db, now) return ns.pvePaid(db, ns.MISSION_PAY, now) >= ns.pveNum(db, "missionday") end
-- How far it is, in its best zone.
function ns.missionAt(db, by)
    local best, zone = 0, nil
    for z, n in pairs(by or ns.mission(db).by) do if n > best or n == best and zone and z < zone then best, zone = n, z end end
    return best, zone
end
function ns.missionNeed(db, key) return ns.pveNum(db, ns.MISSION_BY[key].need) end
-- A pick stays open to change until it has progress. One left over from an earlier day may always be changed.
function ns.missionFree(db, now)
    local m = ns.mission(db)
    return not m.key or ns.missionAt(db) == 0 or m.day ~= ns.dayKey(now)
end
function ns.missionPick(db, key, zone, now)
    if not ns.MISSION_BY[key] then return nil, "Pick hold, strike or scout" end
    if ns.missionDone(db, now) then return nil, "Today's mission is done. New missions at " .. ns.dayTurn(now) end   -- 0.268.0 (Decide 275)
    if not ns.missionFree(db, now) then return nil, "Your mission has begun. Finish it, or change it at " .. ns.dayTurn(now) end
    if key == "strike" and not zone then return nil, "No zone has enemy reports this week yet" end
    ns.missionClear(db)
    local m = ns.mission(db)
    m.key, m.zone, m.day = key, key == "strike" and zone or nil, ns.dayKey(now)
    return true
end
-- One minute (no name), one kill or one enemy spotted. The same name counts once in a zone. Returns count and need, or nil.
-- all: Hands-free, so it counts with nothing picked.
function ns.missionAdd(db, key, zone, name, all)
    local m = ns.mission(db)
    if all and not m.key then m = ns.missionPart(db, key) elseif m.key ~= key then return nil end
    if not zone or zone == "" or key == "strike" and zone ~= m.zone then return nil end
    if key ~= "hold" then
        if not name or name == "" then return nil end
        local id = zone .. "|" .. ns.lowName(name)
        if m.seen[id] then return nil end
        m.seen[id] = true
    end
    m.by[zone] = (m.by[zone] or 0) + 1
    return m.by[zone], ns.missionNeed(db, key)
end
-- The zone of a Strike: the most enemy reports of the last 7 days. zones: the world's zones {name, lo}, so a battleground
-- never comes up. One the member is too low for only comes when there is no other.
function ns.missionZone(db, now, zones, level)
    local low, by = nil, {}
    for _, z in ipairs(zones) do by[z.name] = z end
    for _, r in ipairs(ns.pressureRank(db, now, 7 * 86400)) do
        local z = by[r.zone]
        if z then
            if not (level and tonumber(z.lo) and z.lo > level) then return z.name end
            low = low or z.name
        end
    end
    return low
end
function ns.missionText(db, key, zone)
    local n = ns.missionNeed(db, key)
    if key == "hold" then return ("Hold: %d min on a Claimed Ground"):format(n) end
    if key == "strike" then return zone and ("Strike: kill %d enemies in %s"):format(n, zone) or "Strike: opens when a zone has enemy reports" end
    return ("Scout: spot %d enemies in one zone"):format(n)
end

-- Trespass. ---------------------------------------------------------------------------------------------------------------
ns.TRESPASS_TOWNS, ns.TRESPASS_AWAY, ns.TRESPASS_IDLE = 3, 30, 30   -- towns a day, seconds away that end the clock, seconds without a step
ns.TRESPASS_SHARED = 400   -- yards. A town with a flight point of our own side, or of nobody's, this near is no enemy town
function ns.trespass(db, now)
    local t, day = ns.pvePart(db, "trespass"), ns.dayKey(now)
    if t.day ~= day or type(t.done) ~= "table" or type(t.fell) ~= "table" then t.day, t.done, t.fell, t.clock = day, {}, {}, nil end
    return t
end
function ns.trespassWas(t, town)
    if t.fell[town] then return "fell" end
    for _, d in ipairs(t.done) do if d == town then return "done" end end
    return nil
end
-- One look. s: {town, dead, why}. why: what holds the clock, as words. Returns "start", "done" or "fell", the town, and the Souls.
function ns.trespassLook(db, now, s)
    local t = ns.trespass(db, now)
    local c = t.clock
    if #t.done >= ns.TRESPASS_TOWNS then t.clock = nil; return nil end
    if c and (now - c.at > ns.TRESPASS_AWAY or now < c.at) then t.clock, c = nil, nil end
    if s.dead then
        if not c then return nil end
        t.fell[c.town], t.clock = true, nil
        return "fell", c.town
    end
    if not s.town or ns.trespassWas(t, s.town) then t.clock = nil; return nil end
    if not c or c.town ~= s.town then
        t.clock = {town = s.town, secs = 0, at = now, why = s.why}
        return "start", s.town
    end
    if not s.why then c.secs = c.secs + math.min(5, now - c.at) end
    c.at, c.why = now, s.why
    if c.secs < ns.pveNum(db, "trespassminutes") * 60 then return nil end
    t.done[#t.done+1], t.clock = c.town, nil
    return "done", c.town, ns.pvePay(db, {key = "trespass" .. #t.done, souls = "trespass" .. #t.done, per = "day"}, now, "town")
end
-- The enemy towns among a map's flight points. nodes: {name, x, y, side}, side 1 Horde, 2 Alliance, 0 nobody's.
function ns.trespassTowns(nodes, w, h)
    local out = {}
    if type(nodes) ~= "table" then return out end
    for _, n in ipairs(nodes) do
        if type(n) == "table" and n.side == 2 and type(n.name) == "string" and n.name ~= ""
            and type(n.x) == "number" and type(n.y) == "number" then
            local shared = false
            for _, o in ipairs(nodes) do
                if type(o) == "table" and o.side ~= 2 then
                    local d = w and h and type(o.x) == "number" and type(o.y) == "number" and ns.yardsApart(w, h, n.x, n.y, o.x, o.y)
                    if o.name == n.name or (d and d <= ns.TRESPASS_SHARED) then shared = true end
                end
            end
            for _, l in ipairs(ns.ALLIANCE_LEADERS or {}) do if tostring(l.city):find(n.name, 1, true) == 1 then shared = true end end   -- a capital counts by its own zone
            if not shared then out[#out+1] = n end
        end
    end
    table.sort(out, function(a, b) return a.name < b.name end)
    return out
end
function ns.trespassClock(db, c) return ("%d:%02d of %d:00"):format(math.floor(c.secs / 60), c.secs % 60, ns.pveNum(db, "trespassminutes")) end

-- Match goal. -------------------------------------------------------------------------------------------------------------
ns.MATCH_GOALS = {"kills", "deaths", "honor"}
ns.MATCH_FIGHT, ns.MATCH_AWAY = 60, 120   -- seconds in combat a match needs, seconds marked Away it allows
ns.MATCH_PAY = {key = "matchgoal", souls = "goalsouls", limit = "goalday", per = "day"}
function ns.matchText(db, goal)
    if goal == "kills" then return ("%d killing blows"):format(ns.pveNum(db, "goalkb")) end
    if goal == "honor" then return ("%d honorable kills"):format(ns.pveNum(db, "goalhk")) end
    return ("%d deaths or fewer, with %d honorable kills"):format(ns.pveNum(db, "goaldeaths"), ns.pveNum(db, "goalleast"))
end
function ns.matchMet(db, goal, r)
    if goal == "kills" then return r.kb ~= nil and r.kb >= ns.pveNum(db, "goalkb") end
    if goal == "honor" then return r.hk ~= nil and r.hk >= ns.pveNum(db, "goalhk") end
    return r.deaths ~= nil and r.hk ~= nil and r.deaths <= ns.pveNum(db, "goaldeaths") and r.hk >= ns.pveNum(db, "goalleast")
end
-- {pick, run = {zone, at, seen, goal, fight, away, cap, over}, last}. The goal of a match is the pick as you entered it.
function ns.matchGoal(db)
    local g = ns.pvePart(db, "matchgoal")
    if g.pick and g.pick ~= "kills" and g.pick ~= "deaths" and g.pick ~= "honor" then g.pick = nil end
    return g
end
-- A second inside a battleground. After a reload the same match goes on.
function ns.matchSecond(db, zone, now, fighting, away)
    local g = ns.matchGoal(db)
    local r = g.run
    if not r or r.zone ~= zone or now - r.seen > 900 or now < r.seen then
        r = {zone = zone, at = now, seen = now, goal = g.pick, fight = 0, away = 0}
        g.run = r
    end
    local passed = math.min(5, now - r.seen)
    if fighting then r.fight = r.fight + passed end
    if away then r.away = r.away + passed end
    r.seen = now
    return r
end
-- The match is over and you are still in it. Returns the Souls and one line that says what came of it.
-- all: Hands-free, so the first goal that was met is the one that pays.
function ns.matchOver(db, row, now, all)
    local g = ns.matchGoal(db)
    local r = g.run
    if not r or r.over then return 0 end
    r.over = true
    if all then
        r.goal = nil
        for _, k in ipairs(ns.MATCH_GOALS) do if not r.goal and ns.matchMet(db, k, row) then r.goal = k end end
        if not r.goal then g.last = "no goal was met" end
    end
    if not r.goal then return 0 end
    local what, souls, line = ns.matchText(db, r.goal), 0, nil
    if not ns.matchMet(db, r.goal, row) then line = "not met, " .. what
    elseif r.cap then line = "met, but the weekly cap bonus paid this match"
    elseif r.away > ns.MATCH_AWAY then line = "no Souls: you were marked Away too long"
    elseif r.fight < ns.MATCH_FIGHT then line = ("no Souls: it needs %d seconds of combat"):format(ns.MATCH_FIGHT)
    else
        if ns.pveNum(db, "goalsouls") <= 0 then
            line = "met: " .. what
        else
            souls = ns.pvePay(db, ns.MATCH_PAY, now, r.zone .. r.at)
            line = souls > 0 and ("met: %s. %s"):format(what, ns.plural(souls, "Soul")) or "met, but today's matches are all paid"
        end
    end
    g.last = souls > 0 and ("%s. %s"):format(what, ns.plural(souls, "Soul")) or line
    return souls, line
end

ns.PRACTICE_MISSION = {"pick", "kill", "same", "done", "hold", "scout"}
ns.PRACTICE_TRESPASS = {"walk", "live", "die", "second", "third"}
ns.PRACTICE_GOAL = {"pick", "met", "few", "cap", "limit"}

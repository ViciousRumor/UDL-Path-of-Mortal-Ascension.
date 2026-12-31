local _, ns = ...

-- Medals, Rise again and Zone trophies (0.192.0). PvE only: PvP moments already pay and make marks.
-- Medals and Rise again use the pull counts of Pulls.lua and the times of Ghost.lua. Zone trophies use the rare names the game
-- itself gives in Rare spawn calls. The addon holds no list of rares: Inner Council confirms the names of each zone.
local plain, low = ns.plainName, ns.lowName

ns.MEDALS = {
    {key = "first", name = "First try", how = "A boss dies on the first pull of your group"},
    {key = "fell", name = "Nobody fell", how = "A dungeon cleared with no deaths"},
    {key = "best", name = "New best", how = "Your group beats the guild's Ghost run time"},
}
ns.MEDAL_BY = {}
for _, m in ipairs(ns.MEDALS) do ns.MEDAL_BY[m.key] = m end
ns.MEDAL_BELOW = 5       -- a dungeon whose levels end this far below you still pays
ns.MEDAL_AGAIN = 7200    -- seconds: a run left unfinished and entered again gives no New best
ns.RISE_LEAST = 30       -- seconds: a shorter pull adds nothing
ns.RARES_MOST = 20       -- names on one zone's list
ns.RARES_SEEN = 30       -- names kept for one zone until Inner Council looks

ns.MEDAL_PAY = {
    first = {key = "medalfirst", souls = "medalFirst", per = "day"},
    fell = {key = "medalfell", souls = "medalFell", limit = "medalFellDay", per = "day"},
    best = {key = "medalbest", souls = "medalBest", limit = "medalBestDay", per = "day"},
}
ns.RISE_PAY = {key = "riseagain", souls = "riseSouls", per = "day"}

function ns.medals(db)
    local x = ns.pvePart(db, "medals")
    x.n = x.n or {}
    x.first = x.first or {}
    return x
end
-- Whether a place still counts for this level. A place whose levels are not known counts.
function ns.medalWorth(place, level)
    local range = ns.DUNGEON_LEVELS[ns.placeKey(place)]
    return not (range and (tonumber(level) or 0) - range[2] > ns.MEDAL_BELOW)
end
-- This boss fell to you before, by your own run records.
function ns.fellBefore(db, place, boss)
    if ns.medals(db).first[plain(place) .. "|" .. plain(boss)] then return true end
    for _, rc in ipairs(ns.runs(db).list) do
        if plain(rc.place) == plain(place) then for _, b in ipairs(rc.bosses) do if plain(b) == plain(boss) then return true end end end
    end
    return false
end
-- The guild's best time that this kill beat, or nil. Only the end boss is the run's time.
function ns.ghostBeaten(db, run, boss, s)
    if s < ns.GHOST_MIN then return nil end
    local place = ns.ghosts(db)[run.place]
    local best = place and place[boss]
    if not best or s >= best.s then return nil end
    if ns.DUNGEON_BOSSES[ns.placeKey(run.place)] then
        if not ns.isFinalBoss(run.place, boss) then return nil end
    else for _, x in pairs(place) do if x.s > best.s then return nil end end end
    -- The clock starts at the door, so a run left half done does not start a new one.
    local last
    for _, cand in ipairs(ns.runs(db).list) do
        if cand.place == run.place and #(cand.bosses or {}) > 0 then last = cand; break end
    end
    if last and run.start - ((last.start or 0) + (last.minutes or 0) * 60) < ns.MEDAL_AGAIN then
        local ended = false
        for _, b in ipairs(last.bosses) do if plain(b) == plain(boss) then ended = true end end
        if not ended then return nil end
    end
    return best
end
function ns.medalLine(db)
    local x, out = ns.medals(db), {}
    for _, m in ipairs(ns.MEDALS) do out[#out+1] = m.name .. " " .. (x.n[m.key] or 0) end
    return "Medals: " .. table.concat(out, ", ") .. "."
end

-- Rise again. x: the boss of ns.pullDone in this run. x.rise counts its wipes that add a Soul. ----------------------------------
function ns.riseWipe(db, x)
    if x.last < ns.RISE_LEAST then return x.rise or 0 end
    x.rise = math.min((x.rise or 0) + 1, ns.pveNum(db, "riseMost"))
    return x.rise
end
function ns.riseHeld(db, place, x, now)
    if not (x and (x.rise or 0) > 0) then return 0 end
    local p = ns.pvePart(db, "paid").riseagain
    if p and p.period == "d" .. ns.dayKey(now) and p.ids[plain(place) .. "|" .. plain(x.boss)] then return 0 end
    return math.min(x.rise, ns.pveNum(db, "riseMost")) * ns.pveNum(db, "riseSouls")
end
function ns.risePay(db, place, x, now)
    local held = ns.riseHeld(db, place, x, now)
    return held > 0 and ns.pvePay(db, ns.RISE_PAY, now, plain(place) .. "|" .. plain(x.boss)) > 0 and held or 0
end
-- 0.255.0 (Decide 226): the texts say the numbers Inner Council set, not always 3. One sentence for the switch in
-- Settings, its hover tip, the word list and the Dungeon guide. With the settings as they come it reads as it always did.
function ns.riseAgainWords(db)
    local souls, most = ns.pveNum(db, "riseSouls"), ns.pveNum(db, "riseMost")
    if souls == 0 then return "Each wipe on a boss adds no Souls now. Inner Council set Rise again to 0 Souls" end
    if souls == 1 then return ("Each wipe on a boss adds a Soul for that boss, %d at most. You get them when it dies"):format(most) end
    return ("Each wipe on a boss adds %d Souls for that boss, %s at most. You get them when it dies"):format(souls, ns.plural(most, "wipe"))
end
-- Writes the sentence where it is read. True when it changed.
function ns.riseAgainSay(db)
    local s = ns.riseAgainWords(db)
    if ns.riseAgainSaid == s then return false end
    ns.riseAgainSaid = s
    ns.FEATURE_BY.riseagain.line = s
    local w = ns.WORD_BY and ns.WORD_BY["rise again"]
    if w then w[2] = s end
    for _, sec in ipairs(ns.pveGuide and ns.pveGuide.sections or {}) do
        for i, line in ipairs(sec.lines or {}) do
            if type(line) == "string" and line:find("^Rise again: ") then sec.lines[i] = "Rise again: " .. s:sub(1, 1):lower() .. s:sub(2) .. "." end
        end
    end
    return true
end

-- Zone trophies ----------------------------------------------------------------------------------------------------------------
local function clean(text) return (tostring(text or ""):gsub("[~|%c]", " "):gsub("^%s+", ""):gsub("%s+$", "")) end
ns.addPveRecord("udl.zone-rares", {feature = "chartworld", council = true, keep = 3650 * 86400, heard = "ztHeard", id = function(r) return tostring(r.map) end, take = function(db, r, ctx)
    local map = tonumber(r.map)
    if not (map and map > 0 and map == math.floor(map) and type(r.names) == "table" and #r.names <= ns.RARES_MOST) then return nil, "invalid list" end
    local names, have = {}, {}
    for _, n in ipairs(r.names) do
        n = type(n) == "string" and clean(n) or ""
        if n == "" or #n > ns.RARE_NAME then return nil, "invalid name" end
        if not have[plain(n)] then have[plain(n)] = true; names[#names+1] = n end
    end
    table.sort(names)
    local all, key = ns.pvePart(db, "rarelist"), tostring(map)
    local old = all[key]
    local oldAt = type(old) == "table" and tonumber(old.at)
    if oldAt and (oldAt > r.at or oldAt == r.at and tostring(old.by or ""):lower() <= ctx.who:lower()) then return key, "known" end
    all[key] = {names = names, by = ctx.who, at = r.at}
    return key, "new"
end})
function ns.rareList(db, map) local l = ns.pvePart(db, "rarelist")[tostring(map)]; return l and l.names or {} end
-- A name the game marked as rare in a zone. It waits for Inner Council.
function ns.rareSeen(db, map, name)
    local all, key = ns.pvePart(db, "rareseen"), tostring(map)
    all[key] = all[key] or {}
    name = clean(name)
    if name == "" or #name > ns.RARE_NAME then return end
    local n = 0
    for _, x in ipairs(all[key]) do if plain(x) == plain(name) then return end n = n + 1 end
    if n < ns.RARES_SEEN then table.insert(all[key], name) end
end
function ns.rareWaiting(db, map)
    local out, have = {}, {}
    for _, n in ipairs(ns.rareList(db, map)) do have[plain(n)] = true end
    for _, n in ipairs(ns.pvePart(db, "rareseen")[tostring(map)] or {}) do if not have[plain(n)] then out[#out+1] = n end end
    return out
end
-- Your own kill stands, on the list or not yet.
function ns.rareKilled(db, map, name, now)
    local x = ns.pvePart(db, "rarekills")
    x[tostring(map)] = x[tostring(map)] or {}
    local zone = x[tostring(map)]
    zone[plain(name)] = zone[plain(name)] or now
end
-- nil where no list is confirmed. {n, of, done = when, names = {{name, at}}}
function ns.trophyOf(db, map)
    local list, done = ns.rareList(db, map), ns.pvePart(db, "trophies")[tostring(map)]
    if #list == 0 and not done then return nil end
    local kills, out = ns.pvePart(db, "rarekills")[tostring(map)] or {}, {n = 0, of = #list, done = done, names = {}}
    for _, n in ipairs(list) do
        local at = kills[plain(n)]
        out.names[#out.names+1] = {name = n, at = at}
        if at then out.n = out.n + 1 end
    end
    return out
end
-- All dead for the first time: the Souls it pays, once for each zone. nil when there is nothing new.
function ns.trophyTake(db, map, now)
    local t = ns.trophyOf(db, map)
    if not t or t.done or t.of == 0 or t.n < t.of then return nil end
    ns.pvePart(db, "trophies")[tostring(map)] = now
    return ns.pveNum(db, "trophySouls")
end

ns.PRACTICE_MEDALS = {"first", "fell", "chain", "best"}
ns.PRACTICE_RISEAGAIN = {"wipe", "short", "more", "kill", "again"}
ns.PRACTICE_TROPHY = {"list", "kill", "all", "council"}

ns.addFeature({key = "medals", name = "Medals", line = "A banner and a sound for a first try, a dungeon with no deaths and a new best time", group = "PvE", head = "Bosses"})
ns.addFeature({key = "riseagain", name = "Rise again", line = "Each wipe on a boss adds a Soul for that boss, 3 at most. You get them when it dies", group = "PvE", head = "Bosses"})
ns.addAlert({key = "medal", name = "Your group earns a medal", feature = "medals", group = "PvE", sound = "legendary", cooldown = 0})
ns.addAlert({key = "riseagain", name = "Rise again: the Souls a boss held for you", feature = "riseagain", group = "PvE", sound = "rush", cooldown = 0})
ns.addAlert({key = "zonetrophy", name = "Zone trophies: a rare on the list dies, or the zone is done", feature = "chartworld", group = "PvE", sound = "legendary", cooldown = 0})
ns.addPveSet({key = "medalFirst", name = "First try", line = "Souls for a boss that dies on the first pull, once for each boss", choices = {0, 1, 2, 3, 5, 10}, default = 3, feature = "medals", words = "Souls: %s"})
ns.addPveSet({key = "medalFell", name = "Nobody fell", line = "Souls for a dungeon cleared with no deaths", choices = {0, 1, 2, 3, 5, 10}, default = 2, feature = "medals", words = "Souls: %s"})
ns.addPveSet({key = "medalFellDay", name = "Nobody fell, each day", line = "How many clears pay on one day", choices = {1, 2, 3, 5}, default = 1, feature = "medals", words = "Clears: %s"})
ns.addPveSet({key = "medalBest", name = "New best", line = "Souls when your group beats the guild's Ghost run time", choices = {0, 1, 2, 3, 5, 10}, default = 2, feature = "medals", words = "Souls: %s"})
ns.addPveSet({key = "medalBestDay", name = "New best, each day", line = "How many new best times pay on one day", choices = {1, 2, 3, 5}, default = 3, feature = "medals", words = "Times: %s"})
ns.addPveSet({key = "riseSouls", name = "Rise again", line = "Souls each wipe adds for that boss", choices = {0, 1, 2, 3}, default = 1, feature = "riseagain", words = "Souls: %s"})
ns.addPveSet({key = "riseMost", name = "Rise again, wipes", line = "How many wipes on one boss add Souls", choices = {1, 2, 3, 4}, default = 3, feature = "riseagain", words = "Wipes: %s"})
ns.addPveSet({key = "trophySouls", name = "Zone trophies", line = "Souls for killing every rare on a zone's list, once for each zone", choices = {0, 5, 10, 15, 20}, default = 10, feature = "chartworld", words = "Souls: %s"})

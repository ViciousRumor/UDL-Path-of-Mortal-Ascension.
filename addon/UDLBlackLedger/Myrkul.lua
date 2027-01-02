local _, ns = ...

-- Myrkul's Omens and the Whispers of Myrkul (0.91.0).
-- Omens: every guild sighting, kill and death is kept by zone and hour of the week. Once a zone and hour has
-- enough of them the addon forecasts how busy it will be: Quiet, Restless, Stirring or Bloodtide. Old weeks
-- fade over six weeks. Too little data gives no forecast.
-- Whispers: three daily contracts written from the gaps in your own record. Souls and prestige marks only.

local short = function(n) return ns.shortName(tostring(n or "")) end

-- Omens -----------------------------------------------------------------------------------------------------

ns.OMEN_LEVELS = {"Quiet", "Restless", "Stirring", "Bloodtide"}
ns.OMEN_AT = {0, 1, 3, 6}        -- enemies expected in the hour, for each level
ns.OMEN_NEED = 20                -- sightings a zone and hour of day need before a forecast
ns.OMEN_WEEKS = 6                -- weeks a sighting counts, fading
ns.OMEN_KILL_SOULS = 2           -- bonus Souls for a kill inside a forecast Bloodtide
ns.OMEN_STREAK_MARK = 10         -- nights for Reader of Omens
ns.OMEN_CALM = 900               -- seconds before a Bloodtide that a marked zone is warned
ns.OMEN_FOE_NEED = 5             -- sightings before a ladder enemy gets their own omen
ns.OMEN_FOES_MOST = 100

function ns.omens(db)
    db.omens = type(db.omens) == "table" and db.omens or {}
    local o = db.omens
    o.cells = type(o.cells) == "table" and o.cells or {}       -- [zone][hour of week][week] = sightings
    o.classes = type(o.classes) == "table" and o.classes or {} -- [zone][class] = sightings
    o.classWeeks = type(o.classWeeks) == "table" and o.classWeeks or {} -- [zone][week][class] = sightings
    o.foes = type(o.foes) == "table" and o.foes or {}          -- [enemy] = {n, at = {[zone|hour of day] = n}}
    o.recent = type(o.recent) == "table" and o.recent or {}    -- one sighting of an enemy in a zone each hour
    o.marked = type(o.marked) == "table" and o.marked or {}
    o.streak = tonumber(o.streak) or 0
    return o
end
-- A small guild may forecast from fewer sightings (Settings).
function ns.omenNeed(db) return type(db.ui) == "table" and db.ui.omenLow and 10 or ns.OMEN_NEED end
function ns.omenWeek(t) return math.floor(t / 604800) end
function ns.omenHour(t) return math.floor((t % 604800) / 3600) end

-- Every war event feeds the Omens: one sighting for each enemy, zone and hour.
function ns.omenNote(db, record, now)
    local kind = record.kind
    if not (kind == "seen" or kind == "kill" or kind == "death") or tonumber(record.bg) == 1 then return false end
    local zone, enemy = tostring(record.zone or ""), short(record.enemy)
    if zone == "" or enemy == "" then return false end
    local o = ns.omens(db)
    local abs = math.floor(now / 3600)
    local key = enemy:lower() .. "|" .. zone .. "|" .. abs
    if o.recent[key] then return false end
    o.recent[key] = abs
    local h, week = ns.omenHour(now), ns.omenWeek(now)
    o.cells[zone] = o.cells[zone] or {}
    o.cells[zone][h] = o.cells[zone][h] or {}
    o.cells[zone][h][week] = (o.cells[zone][h][week] or 0) + 1
    o.first = math.min(o.first or now, now)
    o.total = (o.total or 0) + 1
    local class = tostring(record.class or "")
    if class ~= "" then
        o.classes[zone] = o.classes[zone] or {}
        o.classes[zone][class] = (o.classes[zone][class] or 0) + 1
        o.classWeeks[zone] = o.classWeeks[zone] or {}
        o.classWeeks[zone][week] = o.classWeeks[zone][week] or {}
        o.classWeeks[zone][week][class] = (o.classWeeks[zone][week][class] or 0) + 1
    end
    if ns.huntedTier and (ns.huntedTier(db, enemy) or 0) > 0 then
        local f = o.foes[enemy] or {n = 0, at = {}}
        local spot = zone .. "|" .. (h % 24)
        f.n, f.at[spot], f.last = f.n + 1, (f.at[spot] or 0) + 1, now
        o.foes[enemy] = f
    end
    return true
end
-- Forget what has faded. Run now and then.
function ns.omenTrim(db, now)
    local o = ns.omens(db)
    local curWeek = ns.omenWeek(now)
    local oldest, abs = curWeek - ns.OMEN_WEEKS, math.floor(now / 3600)
    for k, at in pairs(o.recent) do if at < abs - 2 then o.recent[k] = nil end end
    for zone, hours in pairs(o.cells) do
        for h, weeks in pairs(hours) do
            for wk in pairs(weeks) do if wk <= oldest then weeks[wk] = nil end end
            if not next(weeks) then hours[h] = nil end
        end
        local cw = o.classWeeks[zone]
        if type(cw) == "table" then
            local rebuilt, hasPast = {}, false
            for wk, byClass in pairs(cw) do
                if wk <= oldest or type(byClass) ~= "table" then
                    cw[wk] = nil
                else
                    if curWeek - wk >= 1 then hasPast = true end
                    for c, n in pairs(byClass) do
                        rebuilt[c] = (rebuilt[c] or 0) + n
                    end
                end
            end
            if not next(cw) then
                o.classWeeks[zone] = nil
                o.classes[zone] = nil
            elseif hasPast then
                o.classes[zone] = rebuilt
            end
        end
        if not next(hours) then o.cells[zone] = nil; o.classes[zone] = nil; o.classWeeks[zone] = nil end
    end
    local keep, foes = ns.OMEN_WEEKS * 604800, {}
    for enemy, f in pairs(o.foes) do
        if type(f) ~= "table" or (type(f.last) == "number" and now - f.last > keep) then
            o.foes[enemy] = nil
        else
            foes[#foes + 1] = {name = enemy, last = type(f.last) == "number" and f.last or 0, n = tonumber(f.n) or 0}
        end
    end
    if #foes > ns.OMEN_FOES_MOST then
        table.sort(foes, function(a, b)
            if a.last ~= b.last then return a.last > b.last end
            if a.n ~= b.n then return a.n > b.n end
            return a.name < b.name
        end)
        for i = ns.OMEN_FOES_MOST + 1, #foes do o.foes[foes[i].name] = nil end
    end
end

function ns.omenLevelOf(expect)
    local level = 1
    for i, at in ipairs(ns.OMEN_AT) do if expect >= at then level = i end end
    return level
end
-- The class seen most in a zone, when it is at least 4 in 10 of the sightings there.
function ns.omenClass(db, zone, t)
    local o = ns.omens(db)
    local counts = o.classes[zone]
    local cw = o.classWeeks[zone]
    if t ~= nil and type(cw) == "table" and next(cw) ~= nil then
        local week = ns.omenWeek(t)
        local hasPast = false
        for wk in pairs(cw) do if week - wk >= 1 then hasPast = true; break end end
        if hasPast then
            counts = {}
            for wk, byClass in pairs(cw) do
                local age = week - wk
                if age >= 1 and age < ns.OMEN_WEEKS and type(byClass) == "table" then
                    for class, n in pairs(byClass) do
                        counts[class] = (counts[class] or 0) + n
                    end
                end
            end
        end
    end
    local best, bestN, total = nil, 0, 0
    for class, n in pairs(counts or {}) do
        total = total + n
        if n > bestN or (n == bestN and best and class < best) then best, bestN = class, n end
    end
    if best and bestN * 10 >= total * 4 then return best end
end
-- The omen for a zone at a time. level 0 is too few sightings.
function ns.omenAt(db, zone, t)
    local o = ns.omens(db)
    local cell = o.cells[zone]
    local om = {zone = zone, t = t, level = 0, expect = 0, raw = 0}
    if not cell then return om end
    local week, h = ns.omenWeek(t), ns.omenHour(t)
    local hod = h % 24
    local weighted, same = 0, 0
    -- Past weeks only: the same hour on every day of the week, the forecast hour itself counted apart.
    for d = 0, 6 do
        local hh = d * 24 + hod
        for wk, n in pairs(cell[hh] or {}) do
            local age = week - wk
            if age >= 1 and age < ns.OMEN_WEEKS then
                local wgt = 1 - age / ns.OMEN_WEEKS
                om.raw = om.raw + n
                weighted = weighted + n * wgt
                if hh == h then same = same + n * wgt end
            end
        end
    end
    if om.raw < ns.omenNeed(db) then return om end
    local weeks = math.max(1, math.min(ns.OMEN_WEEKS - 1, week - ns.omenWeek(o.first or t)))
    local span = 0
    for a = 1, weeks do span = span + (1 - a / ns.OMEN_WEEKS) end
    -- Three parts this hour of the week, one part this hour on the other days.
    om.expect = 0.75 * same / span + 0.25 * weighted / (span * 7)
    om.level = ns.omenLevelOf(om.expect)
    om.lo, om.hi = math.floor(om.expect * 0.75), math.max(1, math.ceil(om.expect * 1.25))
    om.class = ns.omenClass(db, zone, t)
    return om
end
function ns.omenName(level) return level == 0 and "Not enough sightings yet" or ns.OMEN_LEVELS[level] end
local CLASS_NAMES = {ROGUE = "Rogues", MAGE = "Mages", WARLOCK = "Warlocks", WARRIOR = "Warriors", HUNTER = "Hunters", SHAMAN = "Shamans", DRUID = "Druids",
    PALADIN = "Paladins", PRIEST = "Priests"}
function ns.hour12(hour)
    hour = hour % 24
    return ((hour + 11) % 12 + 1) .. (hour < 12 and " am" or " pm")
end
-- "Hillsbrad Foothills, Thu 8 pm: Bloodtide. Expect 6 to 10 enemies, mostly Rogues"
function ns.omenText(om, when)
    local text = ("%s, %s: %s"):format(om.zone, when, ns.omenName(om.level))
    if om.level >= 2 then
        text = text .. (". Expect %d to %d enemies"):format(om.lo, om.hi)
        local class = om.class and (CLASS_NAMES[tostring(om.class):upper()] or (tostring(om.class) .. "s"))
        if class then text = text .. ", mostly " .. class end
    end
    return text
end
-- The hottest hour of each zone between two times, hottest zone first.
function ns.omensBetween(db, from, to, limit)
    local out = {}
    for zone in pairs(ns.omens(db).cells) do
        local best
        local t = from - from % 3600
        while t < to do
            local om = ns.omenAt(db, zone, t)
            if om.level > 0 and (not best or om.expect > best.expect) then best = om end
            t = t + 3600
        end
        if best then out[#out+1] = best end
    end
    table.sort(out, function(a, b) if a.expect ~= b.expect then return a.expect > b.expect end return a.zone < b.zone end)
    while limit and #out > limit do table.remove(out) end
    return out
end
-- Where and when a ladder enemy usually appears: zone, hour of day (UTC). nil until there is enough.
function ns.omenFoe(db, name)
    local f = ns.omens(db).foes[short(name)]
    if not f or f.n < ns.OMEN_FOE_NEED then return nil end
    local best, bestN
    for spot, n in pairs(f.at) do if not bestN or n > bestN or (n == bestN and spot < best) then best, bestN = spot, n end end
    if not best or bestN * 10 < f.n * 3 then return nil end
    local zone, hod = best:match("^(.*)|(%d+)$")
    return zone, tonumber(hod)
end

-- Tonight's forecast, kept so the morning can grade it. day is the local day number.
function ns.omenSnapshot(db, day, from, to)
    local o = ns.omens(db)
    -- A night is kept once, and never one before the last.
    if o.night and day <= o.night.day then return o.night, false end
    -- 0.239.0 (idea 243): a night with a forecast Bloodtide that you did not attend is a missed night.
    -- A night with no Bloodtide forecast, or one you were not online for, is never counted as missed.
    local was = o.night
    if type(was) == "table" and o.streak > 0 and was.day and (o.attended or -1) < was.day then
        local tide = false
        for _, f in ipairs(was.list or {}) do if (f.level or 0) >= 4 then tide = true end end
        if tide then ns.streakMiss(o, was.day, 1) end
    end
    local list = {}
    for _, om in ipairs(ns.omensBetween(db, from, to, 6)) do
        if om.level >= 3 then list[#list+1] = {zone = om.zone, t = om.t, level = om.level} end
    end
    o.last, o.night = o.night, {day = day, list = list}
    return o.night, true
end
-- How many enemies were seen in a zone in the hour that holds t.
function ns.omenActual(db, zone, t)
    local cell = ns.omens(db).cells[zone]
    return cell and cell[ns.omenHour(t)] and cell[ns.omenHour(t)][ns.omenWeek(t)] or 0
end
-- Prophecy check: grade last night's forecasts. A forecast is right when the hour reached the level below it.
function ns.omenGrade(db, now)
    local o = ns.omens(db)
    local n = o.last
    if not n or n.graded or #n.list == 0 then return nil end
    for _, f in ipairs(n.list) do if f.t + 3600 > now then return nil end end
    local right, heard = 0, 0
    for _, f in ipairs(n.list) do
        local actual = ns.omenActual(db, f.zone, f.t)
        heard = heard + actual
        if ns.omenLevelOf(actual) >= f.level - 1 then right = right + 1 end
    end
    n.graded = true
    -- Nothing heard at all means you were away, not that the omens failed.
    if heard == 0 then return nil end
    o.grade = {day = n.day, right = right, total = #n.list}
    return o.grade
end
-- Standing in a zone during its forecast Bloodtide counts the night. Returns the new streak, once a night.
function ns.omenAttend(db, zone, now, day)
    local o = ns.omens(db)
    if (o.attended or day - 1) >= day or ns.omenAt(db, zone, now).level < 4 then return nil end
    o.attended = day
    o.streak = o.streak + 1
    o.bestStreak = math.max(o.bestStreak or 0, o.streak)
    return o.streak
end
function ns.omenSample(db, now)
    local o = ns.omens(db)
    local week = ns.omenWeek(now)
    local function fill(zone, perHour, class)
        o.cells[zone], o.classes[zone], o.classWeeks[zone] = {}, {[class] = 30, WARRIOR = 10}, {}
        for wk = week - 3, week - 1 do o.classWeeks[zone][wk] = {[class] = 10, WARRIOR = 3} end
        for h = 0, 167 do
            o.cells[zone][h] = {}
            for wk = week - 3, week - 1 do o.cells[zone][h][wk] = perHour end
        end
    end
    fill("Hillsbrad Foothills", 8, "ROGUE")
    fill("Arathi Highlands", 4, "MAGE")
    fill("Ashenvale", 1, "DRUID")
    o.first, o.total = now - 3 * 604800, 4368
    o.foes.Skarlok = {n = 9, at = {["Arathi Highlands|" .. (ns.omenHour(now) % 24)] = 7, ["Ashenvale|3"] = 2}}
    o.streak, o.grade = 4, {day = 0, right = 3, total = 4}
    o.marked["Hillsbrad Foothills"] = true
    return o
end

-- Whispers --------------------------------------------------------------------------------------------------

ns.WHISPER_SOULS = {easy = 3, hard = 8, strange = 6, seventh = 25}
ns.WHISPER_SLOTS = {"easy", "hard", "strange"}
ns.WHISPER_SLOT_NAMES = {easy = "Easy", hard = "Hard", strange = "Strange", seventh = "The Seventh Whisper"}
ns.WHISPER_STREAK_BONUS = 5      -- one more Soul for each streak day, up to this
ns.WHISPER_SEVENTH = 7           -- streak days between Seventh Whispers
ns.WHISPER_MARK = 30             -- streak days for Myrkul's Devoted
ns.WHISPER_CHAIN = 900           -- seconds between the boss and the kill for a chain whisper
ns.WHISPER_DAY_MIN = 79200      -- seconds between the starts of two dealt days: a day, less 2 hours for clock changes
ns.WHISPER_REFUSE_RUN = 3        -- days of refusing before Myrkul whispers something harder
local ALL_CLASSES = {"Druid", "Hunter", "Mage", "Paladin", "Priest", "Rogue", "Shaman", "Warlock", "Warrior"}

-- 0.239.0 (idea 243): one pause a week for a streak. s: the streak's record (streak, bestStreak, pauseDay, resetDay).
-- first: the first missed day. missed: how many in a row. One missed day is forgiven when no pause was used
-- in the 7 days before it. Anything more resets the streak. The best streak is never touched.
-- 0.254.0 (owner, Decide 263): the 7 days are a number Inner Council sets. A streak has one pause in that many days.
ns.STREAK_PAUSE_DAYS = 7   -- the setting itself is in Comfort.lua, which loads after Pve.lua
function ns.streakPauseDays()
    local d = ns.pveDb and ns.pveDb()
    return ns.pveNum(d, "streakpause")
end
-- How the texts name it: "a week" while it is 7 days.
function ns.streakSpan(week, days)
    local n = ns.streakPauseDays()
    return n == 7 and week or days:format(n)
end
function ns.streakMiss(s, first, missed)
    s.bestStreak = math.max(tonumber(s.bestStreak) or 0, tonumber(s.streak) or 0)
    if s.pauseDay == first then missed = missed - 1; first = first + 1 end   -- this day was already forgiven
    if missed <= 0 then return "paused" end
    if missed == 1 and (not s.pauseDay or first - s.pauseDay >= ns.streakPauseDays()) then
        s.pauseDay = first
        return "paused"
    end
    s.streak, s.resetDay, s.resetFrom, s.seventhFor = 0, first + missed - 1, s.bestStreak, nil
    return "reset"
end
-- Days until the next pause is ready. 0: it is ready now.
function ns.streakPauseIn(s, day)
    if not s.pauseDay then return 0 end
    return math.max(0, s.pauseDay + ns.streakPauseDays() - day)
end
function ns.whispers(db)
    db.whispers = type(db.whispers) == "table" and db.whispers or {}
    local w = db.whispers
    w.list = type(w.list) == "table" and w.list or {}
    w.streak = tonumber(w.streak) or 0
    w.done = tonumber(w.done) or 0
    w.refuseRun = tonumber(w.refuseRun) or 0
    return w
end
local function classKey(c) return tostring(c or ""):lower():gsub("%s", "") end

-- What your own record lacks, for the day's whispers.
function ns.whisperGaps(db, now)
    local war = ns.warRecord(db)
    local g = {classCount = {}, zoneCount = {}, kills7 = 0, deaths7 = 0, never = {}, zones = {}}
    for _, k in ipairs(war.kills) do
        local c = classKey(k.class)
        if c ~= "" then g.classCount[c] = (g.classCount[c] or 0) + 1 end
        if k.zone and k.zone ~= "" then g.zoneCount[k.zone] = (g.zoneCount[k.zone] or 0) + 1 end
        if k.at >= now - 7 * 86400 then g.kills7 = g.kills7 + 1 end
    end
    for _, c in ipairs(ALL_CLASSES) do if not g.classCount[classKey(c)] then g.never[#g.never+1] = c end end
    local least, leastN
    for _, c in ipairs(ALL_CLASSES) do
        local n = g.classCount[classKey(c)] or 0
        if n > 0 and (not leastN or n < leastN) then least, leastN = c, n end
    end
    g.least = least
    -- Zones the guild fights in and you do not.
    for zone in pairs(ns.omens(db).cells) do if not g.zoneCount[zone] then g.zones[#g.zones+1] = zone end end
    table.sort(g.zones)
    -- Who killed you most this week.
    local by = {}
    for _, d in ipairs(war.deaths) do
        if d.at >= now - 7 * 86400 then
            g.deaths7 = g.deaths7 + 1
            if d.killer and d.pvp then by[d.killer] = (by[d.killer] or 0) + 1 end
        end
    end
    for name, n in pairs(by) do
        if n >= 2 and (not g.revengeN or n > g.revengeN or (n == g.revengeN and name < g.revenge)) then g.revenge, g.revengeN = name, n end
    end
    -- The highest enemy on the Hierarchy.
    if ns.huntedLadder then
        local top = ns.huntedLadder(db)[1]
        if top and top.tier >= 2 then g.foe, g.foeTier = top.name, top.tier end
    end
    -- A listed dungeon you have never run with a Bone Card.
    if ns.rites and ns.DUNGEON_BOSSES then
        local ran, places = {}, {}
        for _, r in ipairs(ns.rites(db).records) do ran[ns.riteListed(r.place)] = true end
        for place in pairs(ns.DUNGEON_BOSSES) do if not ran[place] then places[#places+1] = place end end
        table.sort(places)
        g.dungeons = places
        g.anyRite = #ns.rites(db).records > 0
    end
    g.omensOn = not ns.featureOn or ns.featureOn(db.ui, "omens")
    return g
end

-- Each maker returns a whisper or nil when your record gives it nothing to say.
local MAKERS = {
    easy = {
        function(g) return {on = "kill", text = "Send one enemy to me before midnight."} end,
        function(g) return g.least and {on = "kill", class = g.least, text = ("You have slain few %ss. Slay one more."):format(g.least)} end,
        function(g) return {on = "boss", text = "Fell one dungeon boss today."} end,
        function(g) return {on = "seen", need = 5, text = "Lay eyes on 5 enemies. I want their names."} end,
    },
    hard = {
        function(g, roll)
            if #g.never == 0 then return nil end
            local class = g.never[roll(#g.never)]
            local zone = #g.zones > 0 and g.zones[roll(#g.zones)] or nil
            return {on = "kill", class = class, zone = zone, text = zone and ("You have never slain a %s in %s. Do it before midnight."):format(class, zone)
                or ("You have never slain a %s. Do it before midnight."):format(class)}
        end,
        function(g) return g.revenge and {on = "kill", enemy = g.revenge, text = ("%s killed you %d times this week. End them."):format(g.revenge, g.revengeN)} end,
        function(g) return g.foe and {on = "kill", enemy = g.foe, text = ("%s %s is on the Hunted ladder. Bring me their soul."):format(ns.tierName and ns.tierName(g.foeTier) or "The Hunted", g.foe)} end,
        function(g, roll)
            if #g.zones == 0 then return nil end
            local zone = g.zones[roll(#g.zones)]
            return {on = "kill", zone = zone, text = ("The guild bleeds in %s and you stay away. Win a fight there."):format(zone)}
        end,
        function(g, roll)
            if not g.dungeons or #g.dungeons == 0 then return nil end
            local place = g.dungeons[roll(#g.dungeons)]
            return {on = "rite", place = place, text = ("You have never run %s with a Bone Card. Keep one there."):format(place)}
        end,
        function(g) return {on = "kill", need = 5, text = "Five souls before midnight. No fewer."} end,
    },
    strange = {
        function(g) return {on = "chain", text = "Fell a dungeon boss, then win a world fight within 15 minutes of leaving."} end,
        function(g) return {on = "kill", pack = 2, text = "Slay an enemy who has 2 or more others at their side."} end,
        function(g) return {on = "call", text = "Answer a guildmate's Call to Arms with a kill."} end,
        function(g) return g.omensOn ~= false and {on = "omen", text = "Stand in a zone during its Bloodtide."} or nil end,
        function(g) return g.dungeons and not g.anyRite and {on = "rite", text = "Run any dungeon with a Bone Card and keep it."} or nil end,
        function(g) return {on = "kill", need = 2, zones = 2, text = "Slay enemies in 2 different zones today."} end,
    },
}
-- One whisper for a slot. avoid: an "on" kind already dealt today, where another can be had.
function ns.whisperMake(slot, gaps, roll, avoidText)
    local makers = MAKERS[slot == "seventh" and "hard" or slot]
    local picks, all = {}, {}
    for i = 1, #makers do
        local wsp = makers[i](gaps, roll)
        if wsp then
            all[#all+1] = wsp
            if wsp.text ~= avoidText then picks[#picks+1] = wsp end
        end
    end
    if #picks == 0 then picks = all end
    local wsp = picks[roll(#picks)]
    wsp.slot, wsp.have = slot, 0
    return wsp
end
-- Your mood this week bends the hard whisper: revenge when you lose a lot, pride when you win a lot.
function ns.whisperMood(gaps)
    if gaps.revenge and gaps.deaths7 > gaps.kills7 then return "revenge" end
    if gaps.kills7 >= 10 and gaps.kills7 >= 2 * gaps.deaths7 then return "pride" end
    return nil
end
-- Deal the day's whispers. day is the local day number. Returns true when new ones were dealt.
-- dayStart: the server time that day began. A day is never dealt before the last one, nor less than
-- 22 hours after the last one began, so no clock or time zone change deals twice.
function ns.whisperDeal(db, day, now, roll, dayStart)
    local w = ns.whispers(db)
    if w.day and day <= w.day then return false end
    if dayStart and w.dayStart and dayStart < w.dayStart + ns.WHISPER_DAY_MIN then return false end
    w.dayStart = dayStart or w.dayStart
    -- 0.239.0 (idea 243): one missed day a week pauses the streak. A second one resets it. The best stays on record.
    -- A streak from before this rule starts fresh: it is not judged on days missed under the old rule.
    if w.kindRule ~= 1 then
        w.kindRule = 1
        if w.streak > 0 then w.lastDone = day - 1 end
    elseif w.streak > 0 and w.lastDone and w.missedFor ~= w.lastDone .. ":" .. day then
        local missed = day - w.lastDone - 1
        w.missedFor = w.lastDone .. ":" .. day
        if missed >= 1 then ns.streakMiss(w, w.lastDone + 1, missed) end
    end
    -- Refusing days in a row hardens the easy whisper.
    w.refuseRun = (w.refusedOn == (w.day or -1) and w.day == day - 1) and w.refuseRun + 1 or 0
    local gaps = ns.whisperGaps(db, now)
    local mood = ns.whisperMood(gaps)
    w.day, w.list, w.mood, w.chainAt, w.refusedOn = day, {}, mood, nil, w.refusedOn
    for _, slot in ipairs(ns.WHISPER_SLOTS) do
        local as = (slot == "easy" and w.refuseRun >= ns.WHISPER_REFUSE_RUN) and "hard" or slot
        local wsp
        if as == "hard" and slot == "hard" and mood == "revenge" then
            wsp = {on = "kill", enemy = gaps.revenge, text = ("%s killed you %d times this week. End them."):format(gaps.revenge, gaps.revengeN), have = 0}
        elseif as == "hard" and slot == "hard" and mood == "pride" then
            wsp = {on = "kill", pack = 2, text = "You have won much. Now slay an enemy who has 2 or more others at their side.", have = 0}
        else
            wsp = ns.whisperMake(as, gaps, roll)
        end
        wsp.slot = slot
        w.list[#w.list+1] = wsp
    end
    if w.seventhFor and w.streak < w.seventhFor then w.seventhFor = nil end
    if w.streak > 0 and w.streak % ns.WHISPER_SEVENTH == 0 and w.seventhFor ~= w.streak then
        w.seventhFor = w.streak
        w.list[#w.list+1] = {slot = "seventh", on = "kill", need = 5, zones = 2, have = 0, text = "Seven days you listened. Now slay 5 enemies across 2 zones before midnight."}
    end
    return true
end
-- Refuse one whisper a day: another takes its place.
function ns.whisperRefuse(db, index, roll, now)
    local w = ns.whispers(db)
    local old = w.list[index]
    assert(old, "No such whisper")
    assert(not old.done, "That whisper is already done")
    assert(old.slot ~= "seventh", "The Seventh Whisper cannot be refused")
    assert(w.refusedOn ~= w.day, "You may refuse one whisper a day")
    w.refusedOn = w.day
    local as = (old.slot == "easy" and w.refuseRun >= ns.WHISPER_REFUSE_RUN) and "hard" or old.slot
    local wsp = ns.whisperMake(as, ns.whisperGaps(db, now), roll, old.text)
    wsp.slot = old.slot
    w.list[index] = wsp
    return wsp
end
function ns.whisperPay(db, wsp)
    local w = ns.whispers(db)
    return (ns.WHISPER_SOULS[wsp.slot] or 0) + (w.bonusDay ~= w.day and math.min(ns.WHISPER_STREAK_BONUS, w.streak) or 0)
end
-- 0.228.0: what a whisper would pay if it were kept now. The first of a day raises the streak before it pays.
function ns.whisperWould(db, wsp)
    local w = ns.whispers(db)
    local streak = w.streak + (w.lastDone ~= w.day and 1 or 0)
    return (ns.WHISPER_SOULS[wsp.slot] or 0) + (w.bonusDay ~= w.day and math.min(ns.WHISPER_STREAK_BONUS, streak) or 0)
end
-- Something happened. kind: kill, seen, boss, rite, call, omen, left (a run ended with a boss down).
-- info: class, zone, enemy, pack, place, kept. Returns the whispers this completed, each with its Souls.
function ns.whisperEvent(db, kind, info, now)
    local w = ns.whispers(db)
    info = info or {}
    local out = {}
    if kind == "left" then w.chainAt = now; return out end
    for _, wsp in ipairs(w.list) do
        local hit = false
        if not wsp.done then
            if wsp.on == "chain" then
                hit = kind == "kill" and w.chainAt ~= nil and now - w.chainAt <= ns.WHISPER_CHAIN
            elseif wsp.on == kind then
                hit = true
                if wsp.class and classKey(wsp.class) ~= classKey(info.class) then hit = false end
                if wsp.zone and wsp.zone ~= info.zone then hit = false end
                if wsp.enemy and short(wsp.enemy):lower() ~= short(info.enemy):lower() then hit = false end
                if wsp.pack and (tonumber(info.pack) or 0) < wsp.pack then hit = false end
                if wsp.place and ns.riteListed(wsp.place) ~= ns.riteListed(info.place or "") then hit = false end
                if kind == "rite" and #(info.kept or {}) == 0 then hit = false end
                if hit and wsp.on == "seen" and type(info.enemy) == "string" and info.enemy ~= "" then
                    local foeKey = short(info.enemy):lower()
                    if foeKey ~= "" then
                        wsp.seenEnemies = type(wsp.seenEnemies) == "table" and wsp.seenEnemies or {}
                        if wsp.seenEnemies[foeKey] then hit = false else wsp.seenEnemies[foeKey] = true end
                    end
                end
            end
        end
        if hit then
            wsp.have = (wsp.have or 0) + 1
            if wsp.zones then
                wsp.seenZones = wsp.seenZones or {}
                if info.zone and info.zone ~= "" then wsp.seenZones[info.zone] = true end
                local n = 0
                for _ in pairs(wsp.seenZones) do n = n + 1 end
                hit = wsp.have >= (wsp.need or 1) and n >= wsp.zones
            else
                hit = wsp.have >= (wsp.need or 1)
            end
        end
        if hit then
            wsp.done = now
            if w.lastDone ~= w.day then
                w.streak = w.streak + 1
                w.lastDone = w.day
                w.bestStreak = math.max(w.bestStreak or 0, w.streak)
            end
            w.done = w.done + 1
            out[#out+1] = {whisper = wsp, souls = ns.whisperPay(db, wsp)}
            w.bonusDay = w.day
        end
    end
    return out
end
function ns.whisperLine(wsp)
    if type(wsp) ~= "table" then return "" end
    local need, have = tonumber(wsp.need) or 1, tonumber(wsp.have) or 0
    local slot = ns.WHISPER_SLOT_NAMES[wsp.slot] or tostring(wsp.slot or "")
    local progress = ""
    if not wsp.done and need > 1 then
        progress = (", %d of %d"):format(math.min(have, need), need)
        local zNeed = tonumber(wsp.zones) or 0
        if zNeed > 1 then
            local zHave = 0
            for _ in pairs(type(wsp.seenZones) == "table" and wsp.seenZones or {}) do zHave = zHave + 1 end
            progress = progress .. (", %d of %d zones"):format(math.min(zHave, zNeed), zNeed)
        end
    end
    -- 0.228.0: the count stands before the text, so a narrow tracker never cuts it off.
    return ("%s %s%s: %s"):format(wsp.done and "[x]" or "[  ]", slot, progress, tostring(wsp.text or ""))
end
function ns.whisperCount(db)
    local done, all = 0, 0
    for _, wsp in ipairs(ns.whispers(db).list) do
        all = all + 1
        if wsp.done then done = done + 1 end
    end
    return done, all
end
function ns.whisperSample(db, day, now)
    local w = ns.whispers(db)
    w.day, w.streak, w.lastDone, w.done, w.bestStreak = day, 6, day, 41, 12
    w.list = {
        {slot = "easy", on = "kill", text = "Send one enemy to me before midnight.", have = 1, done = now - 3600},
        {slot = "hard", on = "kill", class = "Druid", zone = "Ashenvale", text = "You have never slain a Druid in Ashenvale. Do it before midnight.", have = 0},
        {slot = "strange", on = "chain", text = "Fell a dungeon boss, then win a world fight within 15 minutes of leaving.", have = 0},
    }
    return w
end

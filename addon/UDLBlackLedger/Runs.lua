local _, ns = ...

-- Dungeon and raid runs. A run starts when you enter a dungeon or raid and ends when you leave it. While it
-- lasts the addon notes the bosses defeated, your deaths, the guild members in the group and the rare and
-- better items you receive. The recap is kept on your character and shared with the guild, which keeps a
-- list of recent guild runs and the fastest guild clear of each place. Nothing here awards Favor.

local MIN_SECONDS = 120   -- a visit shorter than this is not a run

function ns.runs(db)
    db.runs = type(db.runs) == "table" and db.runs or {}
    db.runs.list = db.runs.list or {}
    return db.runs
end

ns.RUN_AWAY = 1800   -- logged out in a dungeon for longer than this ends the run
function ns.runStart(db, now, place, kind, with)
    local r = ns.runs(db)
    r.active = {place = place, kind = kind, start = now, clock = "server", bosses = {}, deaths = 0, loot = {}, with = {}}
    for _, n in ipairs(with or {}) do r.active.with[#r.active.with+1] = n end
    return r.active
end

-- Guild members seen in the group during the run.
function ns.runGroup(db, with)
    local a = ns.runs(db).active
    if not a then return end
    local have = {}
    for _, n in ipairs(a.with) do have[n] = true end
    for _, n in ipairs(with or {}) do if not have[n] then a.with[#a.with+1] = n; have[n] = true end end
end

-- The guild ranks of the members seen in the group, by name, so the run knows whether a Knight or
-- Inner Council member was there to mark bosses.
function ns.runRanks(db, ranks)
    local a = ns.runs(db).active
    if not a then return end
    a.ranks = type(a.ranks) == "table" and a.ranks or {}
    for name, rank in pairs(ranks or {}) do if type(rank) == "string" then a.ranks[name] = rank end end
end

function ns.runBoss(db, name, now)
    local a = ns.runs(db).active
    if not a or not name or name == "" then return end
    for _, b in ipairs(a.bosses) do if b.name == name then return end end
    a.bosses[#a.bosses+1] = {name = name, at = now}
    return true
end

-- 0.228.0: the same run, left and entered again. The last visit to this place ended under two hours before, with a boss
-- down, its end boss standing, and none of its bosses killed again in this visit. bosses: names, or {name = ..} rows.
ns.RUN_AGAIN = 7200
function ns.runContinues(db, place, start, bosses)
    start = tonumber(start) or 0
    for _, last in ipairs(ns.runs(db).list) do
        if last.place == place and last.start ~= start then
            local ended = (last.start or 0) + (last.minutes or 0) * 60
            if start < (last.start or 0) then return nil end
            if start - ended >= ns.RUN_AGAIN then return nil end
            local had = {}
            for _, b in ipairs(last.bosses) do
                if ns.isFinalBoss and ns.isFinalBoss(place, b) then return nil end
                had[b] = true
            end
            for _, b in ipairs(bosses or {}) do if had[type(b) == "table" and b.name or b] then return nil end end
            if #(last.bosses or {}) > 0 then return last end   -- a visit with no boss is looked past
        end
    end
    return nil
end
-- 0.253.0: when the run you are in began, visits before this one included.
function ns.runBegan(db, place, start, bosses)
    local last = ns.runContinues(db, place, start, bosses)
    if not last then return start end
    local began, had, on = last.start, {}, false
    for _, list in ipairs({bosses or {}, last.bosses}) do for _, b in ipairs(list) do had[type(b) == "table" and b.name or b] = true end end
    for _, rc in ipairs(ns.runs(db).list) do
        if on and rc.place == place then
            if began - ((rc.start or 0) + (rc.minutes or 0) * 60) >= ns.RUN_AGAIN then return began end
            for _, b in ipairs(rc.bosses) do if had[b] or ns.isFinalBoss and ns.isFinalBoss(place, b) then return began end end
            for _, b in ipairs(rc.bosses) do had[b] = true end
            if #rc.bosses > 0 then began = rc.start end
        end
        on = on or rc == last
    end
    return began
end
-- Any visit in a continuing run chain, including 0-boss intermediate visits, recorded a death.
function ns.runPriorFell(db, place, start, bosses)
    local last = ns.runContinues(db, place, start, bosses)
    if not last then return false end
    start = tonumber(start) or 0
    local began, had, on, pendingFell = last.start, {}, false, false
    for _, list in ipairs({bosses or {}, last.bosses}) do
        for _, b in ipairs(list) do had[type(b) == "table" and b.name or b] = true end
    end
    for _, rc in ipairs(ns.runs(db).list) do
        if not on then
            if rc == last then
                if (rc.deaths or 0) > 0 or rc.fell then return true end
                on = true
            elseif rc.place == place and rc.start ~= start and (rc.start or 0) <= start then
                if (rc.deaths or 0) > 0 or rc.fell then return true end
            end
        elseif rc.place == place then
            if began - ((rc.start or 0) + (rc.minutes or 0) * 60) >= ns.RUN_AGAIN then return false end
            for _, b in ipairs(rc.bosses) do
                if had[b] or (ns.isFinalBoss and ns.isFinalBoss(place, b)) then return false end
            end
            if #rc.bosses > 0 then
                if pendingFell or (rc.deaths or 0) > 0 or rc.fell then return true end
                for _, b in ipairs(rc.bosses) do had[b] = true end
                began = rc.start
            elseif (rc.deaths or 0) > 0 or rc.fell then
                pendingFell = true
            end
        end
    end
    return false
end
function ns.runDeath(db)
    local a = ns.runs(db).active
    if a then a.deaths = a.deaths + 1 end
end

-- An item you received. quality: 3 rare, 4 epic, 5 legendary; lower is not kept.
function ns.runLoot(db, item, quality)
    local a = ns.runs(db).active
    if not a or (quality or 0) < 3 or #a.loot >= 20 then return end
    a.loot[#a.loot+1] = {item = tostring(item):sub(1, 80), quality = quality}
end

-- The quality of an item from its link's colour.
local QUALITY = {a335ee = 4, ["0070dd"] = 3, ff8000 = 5, e6cc80 = 6}
function ns.lootFromMessage(text)
    text = tostring(text or "")
    if not (text:find("^You receive loot") or text:find("^You receive item")) then return nil end
    local color, name = text:match("|cff(%x%x%x%x%x%x)|Hitem:[^|]+|h%[(.-)%]|h|r")
    if not name then
        -- 0.228.0: the newer links carry the quality as a number.
        local q, newer = text:match("|cnIQ(%d+):|Hitem:[^|]+|h%[(.-)%]|h|r")
        if newer then return newer, tonumber(q) or 0 end
        return nil
    end
    return name, QUALITY[color:lower()] or 0
end

-- Close the run. Returns the recap, or nil when the visit was too short to count.
function ns.runEnd(db, now)
    local r = ns.runs(db)
    local a = r.active
    r.active = nil
    if a and a.ended then now = a.ended end   -- the moment you logged out in there
    if not a or now - a.start < MIN_SECONDS then return nil end
    local recap = {place = a.place, kind = a.kind, start = a.start, ended = now, minutes = math.max(1, math.floor((now - a.start) / 60 + 0.5)),
        bosses = {}, deaths = a.deaths, loot = a.loot, with = a.with, role = a.role, fell = a.mdFell or nil}
    local bossAt = {}
    for _, b in ipairs(a.bosses) do
        recap.bosses[#recap.bosses+1] = b.name
        local at = tonumber(b.at)
        if at and at > 0 then bossAt[b.name] = math.floor(at) end
    end
    if next(bossAt) then recap.bossAt = bossAt end
    -- Carry deaths from any earlier visit of the same continuing run, including 0-boss intermediate visits.
    if ns.runPriorFell(db, a.place, a.start, a.bosses) then recap.fell = true end
    -- Your best: the fastest run of this place with as many bosses. A first clear is not a best yet.
    if #recap.bosses > 0 then
        local prior
        for _, old in ipairs(r.list) do
            if old.place == recap.place and #old.bosses == #recap.bosses and (not prior or old.minutes < prior) then prior = old.minutes end
        end
        if prior and recap.minutes < prior then recap.personalBest, recap.beat = true, prior end
    end
    table.insert(r.list, 1, recap)
    while #r.list > 60 do table.remove(r.list) end
    return recap
end

-- 0.252.0: a saved count that is missing, not a number or endless reads as 0.
function ns.saneCount(n) n = tonumber(n); return n and n == n and math.abs(n) < 1e9 and n or 0 end
function ns.runText(rc)
    local parts = {("%s: %d min, %d boss%s"):format(tostring(rc.place), ns.saneCount(rc.minutes), #rc.bosses, #rc.bosses == 1 and "" or "es")}
    parts[#parts+1] = ("%d death%s"):format(ns.saneCount(rc.deaths), rc.deaths == 1 and "" or "s")
    if rc.with and #rc.with > 0 then parts[#parts+1] = "with " .. table.concat(rc.with, ", ") end
    return table.concat(parts, ", ")
end

-- Totals by place: runs, best time for the most bosses, bosses all told.
function ns.runTotals(db)
    local by = {}
    for _, rc in ipairs(ns.runs(db).list) do
        local t = by[rc.place] or {place = rc.place, kind = rc.kind, runs = 0, bosses = 0, mostBosses = 0}
        t.runs, t.bosses = t.runs + 1, t.bosses + #rc.bosses
        if #rc.bosses > t.mostBosses or (#rc.bosses == t.mostBosses and (not t.best or rc.minutes < t.best)) then
            t.mostBosses, t.best = #rc.bosses, rc.minutes
        end
        by[rc.place] = t
    end
    local list = {}
    for _, t in pairs(by) do list[#list+1] = t end
    table.sort(list, function(a, b) if a.runs ~= b.runs then return a.runs > b.runs end return a.place < b.place end)
    return list
end

-- Shared with the guild ------------------------------------------------------------------------------------

function ns.buildRun(me, rc, now)
    local bosses, with, bossAt = {}, {}, {}
    for _, b in ipairs(rc.bosses) do
        bosses[#bosses+1] = ns.quote(b)
        local at = type(rc.bossAt) == "table" and tonumber(rc.bossAt[b]) or nil
        if at and at > 0 then bossAt[#bossAt+1] = ns.quote(b) .. ":" .. math.floor(at) end
    end
    for _, n in ipairs(rc.with or {}) do with[#with+1] = ns.quote(n) end
    local extra = ""
    local ended = tonumber(rc.ended)
    if ended and ended > 0 then extra = extra .. ',"ended":' .. math.floor(ended) end
    if #bossAt > 0 then extra = extra .. ',"bossTimes":{' .. table.concat(bossAt, ",") .. "}" end
    return '{"schema":"udl.run","version":1,"by":' .. ns.quote(me) .. ',"place":' .. ns.quote(rc.place) .. ',"kind":' .. ns.quote(rc.kind or "")
        .. ',"minutes":' .. math.floor(rc.minutes) .. ',"deaths":' .. math.floor(rc.deaths or 0) .. ',"bosses":[' .. table.concat(bosses, ",")
        .. '],"with":[' .. table.concat(with, ",") .. '],"role":' .. ns.quote(rc.role or "") .. ',"start":' .. math.floor(rc.start or now)
        .. extra .. ',"at":' .. ns.quote(ns.timestamp(now)) .. "}"
end

-- The role each reporter had (0.145.0), so First time in this role can be checked.
local ROLES = {Tank = true, Healer = true, Damage = true}
local function noteRole(g, sender, role)
    if not ROLES[role] then return end
    g.roles = type(g.roles) == "table" and g.roles or {}
    g.roles[ns.shortName(sender):lower()] = role
end

-- 0.253.0: two reports of one place at the same time, for over a minute.
function ns.runOverlap(a, b)
    local s, t = tonumber(a.start) or 0, tonumber(b.start) or 0
    return s > 0 and t > 0 and math.min(s + (a.minutes or 0) * 60, t + (b.minutes or 0) * 60) - math.max(s, t) > 60
end
-- One member came late or came back, so the starts are far apart: the same run when both ended together and share a member.
local function sameEnd(g, r, sender)
    if not ns.runOverlap(g, r) or math.abs(g.start + (g.minutes or 0) * 60 - r.start - r.minutes * 60) >= 600 then return false end
    local there = {[ns.shortName(sender):lower()] = true}
    for _, n in ipairs(r.with) do there[ns.shortName(n):lower()] = true end
    if there[ns.shortName(g.by):lower()] then return true end
    for _, n in ipairs(g.with or {}) do if there[ns.shortName(n):lower()] then return true end end
    return false
end
-- 0.255.0 (Decide 225): the guild's list holds this many runs, and one member this many of them once it is full.
ns.RUNS_KEPT, ns.RUNS_MEMBER = 100, 50
local function trimRuns(list)
    -- 0.255.0 (Decide 225): over the list's size, a member who holds more than half of it loses their own oldest run
    -- first, so one member cannot push the others out. Under the size nothing goes, whoever holds how many.
    while #list > ns.RUNS_KEPT do
        local n, last, drop, most, name = {}, {}, #list, ns.RUNS_MEMBER, ""
        for i, g in ipairs(list) do
            local who = ns.shortName(tostring(g.by or "")):lower()
            n[who], last[who] = (n[who] or 0) + 1, i
        end
        for who, c in pairs(n) do
            if c > most or c == most and c > ns.RUNS_MEMBER and who < name then drop, most, name = last[who], c, who end
        end
        table.remove(list, drop)
    end
end

-- Decide 361. Waiting rows never enter guild totals, fastest runs or mastery.
function ns.recentGuildRuns(db)
    local rows = {}
    for _, list in ipairs({db.guildRuns or {}, db.waitingRuns or {}}) do
        for i = 1, math.min(10, #list) do rows[#rows+1] = list[i] end
    end
    table.sort(rows, function(a, b) return (a.start or 0) > (b.start or 0) end)
    return rows
end

local function ranWith(row, name)
    for _, other in ipairs(row.with or {}) do if ns.sameName(other, name) then return true end end
    return false
end

local function sameParty(g, r)
    return ns.sameName(g.by, r.by) or ranWith(g, r.by) or ranWith(r, g.by)
end

local function knownDungeonBoss(place, boss)
    if not (ns.DUNGEON_BOSSES and ns.dungeonName) then return true end
    local dn = ns.dungeonName(place)
    local def = dn and ns.DUNGEON_BOSSES[dn]
    if not def then return true end
    local want = tostring(boss or ""):lower()
    for _, b in ipairs(def.bosses or {}) do if tostring(b):lower() == want then return true end end
    for _, w in ipairs(def.wings or {}) do
        if w.final and tostring(w.final):lower() == want then return true end
        for _, b in ipairs(w.bosses or {}) do if tostring(b):lower() == want then return true end end
    end
    return false
end

local function runAgrees(g, r)
    if not sameParty(g, r) or not ns.runOverlap(g, r) then return false end
    if math.abs(g.start - r.start) >= 600 and not sameEnd(g, r, r.by) then return false end
    local smaller, larger = g.bosses, r.bosses
    if #smaller > #larger then smaller, larger = larger, smaller end
    if #smaller == 0 then return #larger == 0 end
    local have = {}
    for _, name in ipairs(smaller) do have[name] = true end
    for _, name in ipairs(larger) do
        if not have[name] then
            if ns.isFinalBoss and ns.isFinalBoss(r.place, name) then return false end
            if not knownDungeonBoss(r.place, name) then return false end
        end
        have[name] = nil
    end
    return not next(have)
end

local function mergeRunWith(g, who, with)
    g.with = type(g.with) == "table" and g.with or {}
    if who and not ns.sameName(g.by, who) and not ranWith(g, who) and #g.with < 40 then g.with[#g.with+1] = who end
    for _, n in ipairs(with or {}) do
        if #g.with < 40 and not ns.sameName(g.by, n) and not ranWith(g, n) then g.with[#g.with+1] = n end
    end
end

local function noteBossReporters(g, who, bosses)
    if type(g) ~= "table" or not who or who == "" then return end
    g.bossReporters = type(g.bossReporters) == "table" and g.bossReporters or {}
    for _, b in ipairs(bosses or {}) do
        local bk = tostring(b):lower()
        if bk ~= "" then
            g.bossReporters[bk] = type(g.bossReporters[bk]) == "table" and g.bossReporters[bk] or {}
            g.bossReporters[bk][who] = true
        end
    end
end

local function seedBossReporters(g)
    if type(g) ~= "table" or g.bossReporters ~= nil then return end
    g.bossReporters = {}
    for _, b in ipairs(g.bosses or {}) do
        local bk = tostring(b):lower()
        if bk ~= "" then
            g.bossReporters[bk] = {}
            for name in pairs(g.reporters or {[tostring(g.by)] = true}) do
                g.bossReporters[bk][name] = true
            end
        end
    end
end

local function noteReportedBosses(g, who, bosses)
    local has = {}
    for _, b in ipairs(g.bosses or {}) do has[tostring(b):lower()] = true end
    local reported = {}
    for _, b in ipairs(bosses or {}) do
        if has[tostring(b):lower()] then reported[#reported+1] = b end
    end
    noteBossReporters(g, who, reported)
end

local function mergeBossAt(g, bossAt, bosses)
    if type(g) ~= "table" or type(bossAt) ~= "table" then return end
    for _, b in ipairs(bosses or g.bosses or {}) do
        local at = tonumber(bossAt[b])
        if at and at > 0 then
            g.bossAt = type(g.bossAt) == "table" and g.bossAt or {}
            if not g.bossAt[b] then g.bossAt[b] = math.floor(at) end
        end
    end
end

local function runCanScribe(g)
    if type(g) ~= "table" or type(g.bosses) ~= "table" or #g.bosses == 0 then return false end
    if ns.DUNGEON_BOSSES and ns.dungeonName and ns.isFinalBoss then
        local dn = ns.dungeonName(g.place, g.bosses)
        if dn and ns.DUNGEON_BOSSES[dn] then
            for _, b in ipairs(g.bosses) do
                if ns.isFinalBoss(g.place, b) then return true end
            end
            return false
        end
    end
    return true
end

-- Extra bosses reported for a confirmed run count only once two distinct members report them.
local function mergeExtraBosses(g, who, bosses, minutes, deaths, with, bossAt)
    local have, added = {}, false
    local bestMin, bestDeaths = g.minutes or 1, g.deaths or 0
    for _, b in ipairs(g.bosses or {}) do have[tostring(b):lower()] = true end
    local more = type(g.more) == "table" and g.more or nil
    local moreCount = 0
    if more then for _ in pairs(more) do moreCount = moreCount + 1 end end
    for _, bn in ipairs(bosses or {}) do
        local bk = tostring(bn):lower()
        if bk ~= "" and not have[bk] and knownDungeonBoss(g.place, bn) then
            local prev = more and more[bk]
            local at = type(bossAt) == "table" and tonumber(bossAt[bn]) or nil
            if type(prev) == "table" and prev.by and not ns.sameName(prev.by, who) then
                g.bosses[#g.bosses+1] = bn
                have[bk] = true
                more[bk] = nil
                moreCount = moreCount - 1
                added = true
                bestMin = math.max(bestMin, tonumber(prev.minutes) or 1, minutes or 1)
                bestDeaths = math.max(bestDeaths, tonumber(prev.deaths) or 0, deaths or 0)
                g.bossReporters = type(g.bossReporters) == "table" and g.bossReporters or {}
                g.bossReporters[bk] = type(g.bossReporters[bk]) == "table" and g.bossReporters[bk] or {}
                g.bossReporters[bk][prev.by] = true
                g.bossReporters[bk][who] = true
                local bestAt = at or tonumber(prev.at)
                if bestAt and bestAt > 0 then
                    g.bossAt = type(g.bossAt) == "table" and g.bossAt or {}
                    g.bossAt[bn] = g.bossAt[bn] or math.floor(bestAt)
                end
            elseif not prev and moreCount < 30 then
                more = more or {}
                more[bk] = {by = who, minutes = minutes or 1, deaths = deaths or 0, at = at and math.floor(at) or nil}
                moreCount = moreCount + 1
            end
        end
    end
    g.more = (more and next(more)) and more or nil
    if added then
        g.minutes = math.max(bestMin, #g.bosses)
        g.deaths = bestDeaths
        mergeRunWith(g, who, with)
    end
    return added
end

-- The third value: this run was known, with its end boss down.
function ns.receiveRun(db, record, sender, roster, now)
    if not roster[sender] then return nil, "not a guild member" end
    if not ns.sameName(record.by, sender) then return nil, "a member reports only their own runs" end
    if type(record.place) ~= "string" or type(record.bosses) ~= "table" or type(record.with) ~= "table" then return nil, "invalid run" end
    db.guildRuns = type(db.guildRuns) == "table" and db.guildRuns or {}
    -- Several members of one group report the same run: keep one, with everyone who reported it.
    local start = tonumber(record.start) or 0
    if not (start >= 0 and start <= (tonumber(now) or 0) + 86400) then start = 0 end
    local bosses, with, seenBoss, bossAt = {}, {}, {}, {}
    local rawBossAt = type(record.bossTimes) == "table" and record.bossTimes or (type(record.bossAt) == "table" and record.bossAt or nil)
    for i, b in ipairs(record.bosses) do
        if i <= 30 and type(b) == "string" then
            local bn = b:sub(1, 60)
            local bk = bn:lower()
            if bn ~= "" and not seenBoss[bk] then
                seenBoss[bk] = true
                bosses[#bosses+1] = bn
                local at = rawBossAt and tonumber(rawBossAt[bn]) or nil
                if at and at > 0 and at <= (tonumber(now) or 0) + 86400 then bossAt[bn] = math.floor(at) end
            end
        end
    end
    local minutes = math.min(9999, math.max(1, math.floor(tonumber(record.minutes) or 1)))
    local deaths = math.min(9999, math.max(0, math.floor(tonumber(record.deaths) or 0)))
    local ended = tonumber(record.ended)
    if not (ended and ended >= start and ended <= (tonumber(now) or 0) + 86400) then ended = nil else ended = math.floor(ended) end
    for i, n in ipairs(record.with) do if i <= 40 and type(n) == "string" then with[#with+1] = n:sub(1, 40) end end
    if minutes < #bosses or start <= 0 then return nil, "invalid run time" end
    local who = ns.shortName(sender)
    local this = {place = record.place:sub(1, 60), kind = tostring(record.kind or ""), by = who,
        minutes = minutes, deaths = deaths, bosses = bosses, with = with, start = start, ended = ended,
        bossAt = next(bossAt) and bossAt or nil, seen = now, reporters = {[who] = true}}
    noteBossReporters(this, who, bosses)
    if not next(with) or (#with == 1 and ns.sameName(who, with[1])) then return "run-alone", this.place end
    noteRole(this, who, record.role)
    for _, g in ipairs(db.guildRuns) do
        if g.place == this.place and sameParty(g, this) and ns.runOverlap(g, this) and (math.abs((g.start or 0) - start) < 600 or sameEnd(g, this, sender)) then
            seedBossReporters(g)
            g.reporters = g.reporters or {}
            g.reporters[who] = true
            noteReportedBosses(g, who, bosses)
            mergeBossAt(g, this.bossAt, g.bosses)
            if this.ended and (not g.ended or this.ended > g.ended) then g.ended = this.ended end
            noteRole(g, who, record.role)
            local hadClear = runCanScribe(g)
            if mergeExtraBosses(g, who, bosses, minutes, deaths, with, this.bossAt) then
                if not hadClear and not g.scribed and ns.scribeLine and runCanScribe(g) then
                    g.scribed = true
                    pcall(ns.scribeLine, db, "run", g, g.by, math.min(now, g.start))
                end
                return "run", g.place, false, g
            end
            return "run", this.place, true
        end
    end
    local waiting = type(db.waitingRuns) == "table" and db.waitingRuns or {}
    db.waitingRuns = waiting
    local first
    for i, g in ipairs(waiting) do
        if g.place == this.place and runAgrees(g, this) then
            if ns.sameName(g.by, who) then return "run-waiting", this.place end
            first = table.remove(waiting, i)
            break
        end
    end
    if not first then
        this.waiting = true
        local at = 1
        while waiting[at] and waiting[at].start > start do at = at + 1 end
        table.insert(waiting, at, this)
        trimRuns(waiting)
        return "run-waiting", this.place
    end
    first.waiting, first.reporters[who] = nil, true
    seedBossReporters(first)
    noteRole(first, who, record.role)
    if #bosses > #first.bosses then
        first.first, first.start = first.start, start
        first.bosses, first.minutes, first.deaths = bosses, minutes, deaths
    elseif #bosses == #first.bosses then
        if start < first.start then first.first, first.start = first.start, start end
        first.minutes = math.max(first.minutes or 1, minutes)
        first.deaths = math.max(first.deaths or 0, deaths)
    end
    noteBossReporters(first, who, bosses)
    mergeBossAt(first, this.bossAt, first.bosses)
    if this.ended and (not first.ended or this.ended > first.ended) then first.ended = this.ended end
    mergeRunWith(first, who, with)
    for i = #waiting, 1, -1 do
        local w = waiting[i]
        if w.place == first.place and sameParty(first, w) and ns.runOverlap(first, w) and (math.abs((first.start or 0) - (w.start or 0)) < 600 or sameEnd(first, w, w.by)) then
            table.remove(waiting, i)
            first.reporters[w.by] = true
            noteReportedBosses(first, w.by, w.bosses)
            mergeBossAt(first, w.bossAt, first.bosses)
            if w.ended and (not first.ended or w.ended > first.ended) then first.ended = w.ended end
            if type(w.roles) == "table" then
                first.roles = type(first.roles) == "table" and first.roles or {}
                for k, v in pairs(w.roles) do first.roles[k] = v end
            end
            mergeExtraBosses(first, w.by, w.bosses, w.minutes, w.deaths, w.with, w.bossAt)
        end
    end
    local spot = 1
    while db.guildRuns[spot] and (db.guildRuns[spot].start or 0) > first.start do spot = spot + 1 end
    table.insert(db.guildRuns, spot, first)
    trimRuns(db.guildRuns)
    if ns.scribeLine and runCanScribe(first) then
        first.scribed = true
        pcall(ns.scribeLine, db, "run", first, first.by, math.min(now, first.start))
    end
    return "run", first.place, false, first
end

-- The guild's fastest run at each place, counting only runs with the most bosses seen there.
-- Whether a run beats the guild's record for its place: more bosses, or as many and faster.
-- Returns the old record's minutes when it does; nil when there was no record or it was not beaten.
function ns.beatsGuildRecord(db, rc)
    if #rc.bosses == 0 then return nil end
    for _, g in ipairs(ns.guildRecords(db)) do
        if g.place == rc.place then
            if #rc.bosses > #g.bosses or (#rc.bosses == #g.bosses and rc.minutes < g.minutes) then return g.minutes end
            return nil
        end
    end
end
function ns.guildRecords(db)
    local by = {}
    for _, g in ipairs(db.guildRuns or {}) do
        if type(g) == "table" and type(g.bosses) == "table" and g.place then
            local t = by[g.place]
            if not t or #g.bosses > #t.bosses or (#g.bosses == #t.bosses and ns.saneCount(g.minutes) < ns.saneCount(t.minutes)) then by[g.place] = g end
        end
    end
    local list = {}
    for _, g in pairs(by) do if #g.bosses > 0 then list[#list+1] = g end end
    table.sort(list, function(a, b) return a.place < b.place end)
    return list
end

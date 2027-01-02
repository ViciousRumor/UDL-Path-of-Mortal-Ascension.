local _, ns = ...

-- Ready for the raid (0.183.0): which bosses need a flask or resistance, one job for each member on each boss, and an end
-- time with one warning when one more pull fits. The leader sets it before the raid. Built on Pve.lua and RaidPlan.lua.
local low = ns.lowName

ns.RESISTS = {{key = "Fire", school = 2}, {key = "Nature", school = 3}, {key = "Frost", school = 4}, {key = "Shadow", school = 5}, {key = "Arcane", school = 6}}
ns.RESIST_BY = {}
for _, r in ipairs(ns.RESISTS) do ns.RESIST_BY[r.key] = r end
-- A number the addon suggests, only for a boss whose need is confirmed on Forever: {["Boss"] = {school = "Fire", need = 100}}.
ns.RESIST_KNOWN = {}
ns.BOSS_JOBS = {{"Main tank", "Main tank"}, {"Off tank", "Off tank"}, {"Tank heals", "Heal the tanks"}, {"Raid heals", "Heal the raid"},
    {"Interrupt", "Interrupt"}, {"Decurse", "Remove curses"}, {"Adds", "Kill the adds"}, {"Control", "Crowd control"}}   -- the button, the job
ns.PULLS_KEPT = 40            -- pulls remembered for each raid
ns.PULL_GUESS, ns.REST_GUESS = 300, 180   -- seconds, until the raid has pulls of its own
ns.FLASKS = {"Flask of the Titans", "Distilled Wisdom", "Supreme Power", "Chromatic Resistance"}

local function clean(x, n) return tostring(x or ""):gsub("[~;|%c]", " "):gsub("^%s+", ""):gsub("%s+$", ""):sub(1, n or 50) end
local function plain(x) return (tostring(x or ""):lower():gsub("[^%w]", "")) end
ns.plainName = plain
local function names(list, most)
    if type(list) ~= "table" or #list > most then return nil end
    local out = {}
    for i, x in ipairs(list) do if type(x) ~= "string" then return nil end out[i] = clean(x) end
    return out
end
local function newer(old, r, ctx) return not old or r.at > old.at or r.at == old.at and ctx.who:lower() < tostring(old.by):lower() end
local function lead(db, r, ctx) return type(r.event) == "string" and r.event ~= "" and #r.event <= 90 and ns.validWhen(r.starts) and ns.raidLeadOf(db, r.event, ctx.who, ctx.rank, r.org) end
local function trim(list, now) for k, x in pairs(list) do if now - (x.at or 0) > ns.PLAN_KEEP then list[k] = nil end end end
local function one(schema, part, feature, heard, read)
    ns.addPveRecord(schema, {feature = feature, keep = 14 * 86400, heard = heard, id = function(r) return r.event .. (r.boss and "|" .. plain(r.boss) or "") end, take = function(db, r, ctx)
        if not lead(db, r, ctx) then return nil, "only the raid's organizer or Inner Council sets this" end
        local x = read(r)
        if not x then return nil, "invalid record" end
        local bossKey = r.boss and plain(r.boss) or nil
        local all, key = ns.pvePart(db, part), r.event .. (bossKey and "|" .. bossKey or "")
        trim(all, ctx.now)
        local old = all[key]
        if bossKey then
            for k, prev in pairs(all) do
                if k ~= key and prev.event == r.event and plain(prev.boss) == bossKey then
                    if not old or (prev.at or 0) > (old.at or 0) or (prev.at == old.at and tostring(prev.by):lower() < tostring(old.by):lower()) then
                        old = prev
                    end
                end
            end
        end
        if not newer(old, r, ctx) then return key, "known" end
        if bossKey then
            for k, prev in pairs(all) do
                if k ~= key and prev.event == r.event and plain(prev.boss) == bossKey then all[k] = nil end
            end
        end
        x.event, x.starts, x.org, x.by, x.at = r.event, r.starts, clean(r.org), ctx.who, r.at
        all[key] = x
        return key, "new"
    end})
end

ns.PLAN_BOSSES = 25
-- The bosses that need a flask. bosses: all of them in order, so the ones without can say: save it.
one("udl.boss-flask", "flasks", "flaskcalls", "rrHeard", function(r)
    local bosses, yes = names(r.bosses, ns.PLAN_BOSSES), names(r.yes, ns.PLAN_BOSSES)
    return bosses and yes and {bosses = bosses, yes = yes} or nil
end)
-- The resistance a boss needs.
one("udl.boss-resist", "resists", "resist", "rrHeard", function(r)
    if type(r.needs) ~= "table" or #r.needs > 25 then return nil end
    local out = {}
    for i, n in ipairs(r.needs) do
        local need = type(n) == "table" and tonumber(n.need)
        local boss = type(n) == "table" and type(n.boss) == "string" and clean(n.boss) or ""
        if not (need and boss ~= "" and ns.RESIST_BY[n.school or ""] and need >= 1 and need <= 500) then return nil end
        out[i] = {boss = boss, school = n.school, need = math.floor(need)}
    end
    return {needs = out}
end)
-- What a member has, for the raid's leader alone.
ns.addPveRecord("udl.resist-mine", {feature = "resist", heard = "rrHeard", take = function(db, r, ctx)
    if not (type(r.event) == "string" and r.event ~= "" and #r.event <= 90 and type(r.list) == "table") then return nil, "invalid record" end
    if ctx.now - r.at > 14 * 86400 then return nil, "too old" end
    local list = {}
    for _, x in ipairs(ns.RESISTS) do local n = tonumber(r.list[x.key]); if n and n >= 0 and n < 1000 then list[x.key] = math.floor(n) end end
    ns.resistKeep(db, r.event, ctx.who, list, r.at, ctx.now)
    return r.event, "new"
end})
function ns.resistKeep(db, event, name, list, at, now)
    local all = ns.pvePart(db, "resisttold")
    local cut = now or at
    for k, x in pairs(all) do if cut - (x.at or 0) > 14 * 86400 then all[k] = nil end end
    all[event] = all[event] or {who = {}}
    local prev = all[event].who[low(name)]
    if prev and (prev.at or 0) > at then return end
    all[event].at = math.max(all[event].at or 0, at)
    all[event].who[low(name)] = {name = ns.shortName(name), list = list, at = at}
end
function ns.resistTold(db, event) return (ns.pvePart(db, "resisttold")[event] or {}).who or {} end
-- One boss's jobs, written as Battleground jobs are: name~job;name~job.
one("udl.boss-jobs", "bossjobs", "bossjobs", "rrJobsHeard", function(r)
    if not (type(r.boss) == "string" and plain(r.boss) ~= "" and type(r.jobs) == "string" and #r.jobs <= 4000) then return nil end
    local jobs = {}
    for part in r.jobs:gmatch("[^;]+") do
        local name, job = part:match("^(.-)~(.+)$")
        if name then jobs[low(name)] = clean(job, ns.JOB_LETTERS) end
    end
    return {boss = clean(r.boss), jobs = jobs, text = r.jobs, n = tonumber(r.n)}
end)
-- When the raid ends, in realm time.
one("udl.raid-end", "ends", "lastpull", "rrHeard", function(r) return r.ends == "" and {} or ns.validWhen(r.ends) and r.ends > r.starts and {ends = r.ends} or nil end)

function ns.flaskFor(db, event, boss)
    local f = ns.pvePart(db, "flasks")[event]
    if not f or #f.yes == 0 then return nil end
    for _, b in ipairs(f.yes) do if plain(b) == plain(boss) then return true end end
    return false
end
-- The boss a flask is saved for: the next one marked after this one.
function ns.flaskNext(db, event, boss)
    local f, past = ns.pvePart(db, "flasks")[event], false
    for _, b in ipairs(f and f.bosses or {}) do
        if past and ns.flaskFor(db, event, b) then return b end
        if plain(b) == plain(boss) then past = true end
    end
end
function ns.resistFor(db, event, boss)
    local r = ns.pvePart(db, "resists")[event]
    for _, n in ipairs(r and r.needs or {}) do if plain(n.boss) == plain(boss) then return n end end
end
function ns.bossJobs(db, event, boss)
    local want, best = plain(boss), nil
    for _, x in pairs(ns.pvePart(db, "bossjobs")) do
        if x.event == event and plain(x.boss) == want
            and (not best or (x.at or 0) > (best.at or 0) or (x.at == best.at and tostring(x.by):lower() < tostring(best.by):lower())) then
            best = x
        end
    end
    return best
end
function ns.bossJob(db, event, boss, name)
    local x = ns.bossJobs(db, event, boss)
    return x and x.jobs[low(name)] or nil
end
function ns.raidEnds(db, event) local x = ns.pvePart(db, "ends")[event]; return x and x.ends or nil end

-- A raid's bosses in order: the confirmed list, then what the leader or the night's record named.
function ns.eventBosses(db, e)
    local out, have, cap = {}, {}, ns.PLAN_BOSSES or 25
    local function add(list) for _, b in ipairs(list or {}) do if #out < cap and b ~= "" and not have[plain(b)] then have[plain(b)] = true; out[#out+1] = b end end end
    local dungeon = ns.briefingDungeon(e.place)
    if dungeon then add(ns.briefingBosses(db, dungeon)) end
    add((ns.pvePart(db, "flasks")[e.id] or {}).bosses)
    local typed = ns.pvePart(db, "bossnames")[plain(e.place)]
    add(typed)
    local jobs = {}
    for _, x in pairs(ns.pvePart(db, "bossjobs")) do if x.event == e.id then jobs[#jobs+1] = x end end
    table.sort(jobs, function(a, b) if (a.n or 99) ~= (b.n or 99) then return (a.n or 99) < (b.n or 99) end return a.boss < b.boss end)
    for _, x in ipairs(jobs) do add({x.boss}) end
    for _, n in ipairs((ns.pvePart(db, "resists")[e.id] or {}).needs or {}) do add({n.boss}) end
    return out
end
-- Next: the one in front of you, or the first that still stands.
function ns.nextBoss(bosses, down, seen)
    local fell = {}
    for _, b in ipairs(down or {}) do fell[plain(type(b) == "table" and b.name or b)] = true end
    for _, b in ipairs(bosses) do if seen and plain(b) == plain(seen) and not fell[plain(b)] then return b end end
    for _, b in ipairs(bosses) do if not fell[plain(b)] then return b end end
end

-- Pulls: how long each took, for this addon alone. ------------------------------------------------------------------------
function ns.pullBook(db, place)
    local all = ns.pvePart(db, "pulls")
    local key = plain(place)
    all[key] = type(all[key]) == "table" and all[key] or {}
    return all[key]
end
function ns.pullAdd(db, place, boss, from, to, won)
    local list = ns.pullBook(db, place)
    if to - from < 10 or to - from > 3600 then return nil end   -- a reset at the door is no pull
    list[#list+1] = {boss = clean(boss), from = from, secs = math.floor(to - from), won = won == true or nil}
    while #list > ns.PULLS_KEPT do table.remove(list, 1) end
    return list[#list]
end
local function middle(list) if #list == 0 then return nil end table.sort(list); return list[math.ceil(#list / 2)] end
-- The usual pull and the usual rest between two pulls, in seconds, and whether both are the raid's own.
function ns.usualPull(db, place)
    local pulls, rests, last = {}, {}, nil
    for _, p in ipairs(ns.pullBook(db, place)) do
        pulls[#pulls+1] = p.secs
        if last and p.from - last > 0 and p.from - last <= 1200 then rests[#rests+1] = p.from - last end
        last = p.from + p.secs
    end
    local own = #pulls >= 3
    return own and middle(pulls) or ns.PULL_GUESS, #rests >= 2 and middle(rests) or ns.REST_GUESS, own
end
-- left: minutes to the end. "last": one more pull fits and no second. "over": the time has come.
function ns.lastPull(left, pull, rest)
    if left <= 0 then return "over" end
    local need = (pull + rest) / 60
    if left >= pull / 60 and left < 2 * need then return "last" end
end
function ns.shortTime(secs)
    if secs < 90 then return ns.plural(math.floor(secs), "second") end
    return ns.plural(math.floor(secs / 60 + .5), "minute")
end

-- A group message at a ready check: this member's resistances. "R:2=120,4=35"
function ns.resistText(list)
    local out = {}
    for _, r in ipairs(ns.RESISTS) do if list[r.key] then out[#out+1] = r.school .. "=" .. math.floor(list[r.key]) end end
    return #out > 0 and "R:" .. table.concat(out, ",") or nil
end
function ns.resistRead(text)
    local rest = tostring(text):match("^R:([%d=,]+)$")
    if not rest then return nil end
    local out = {}
    for school, n in rest:gmatch("(%d+)=(%d+)") do
        for _, r in ipairs(ns.RESISTS) do if r.school == tonumber(school) then out[r.key] = math.min(999, tonumber(n)) end end
    end
    return next(out) and out or nil
end
-- told: {[name] = {name, list}}. Who has less than a boss needs, the least first.
function ns.resistShort(told, need)
    local out = {}
    for _, t in pairs(told or {}) do
        local n = t.list[need.school]
        if n and n < need.need then out[#out+1] = {name = t.name, n = n} end
    end
    table.sort(out, function(a, b) if a.n ~= b.n then return a.n < b.n end return a.name < b.name end)
    return out
end

ns.PRACTICE_BOSSPLAN = {"plan", "told", "ready", "short"}
ns.PRACTICE_LASTPULL = {"end", "last", "over"}

ns.addFeature({key = "flaskcalls", name = "Flask calls", line = "The leader marks which bosses need a flask. On the rest you read: save your flask", group = "PvE", head = "Raid night"})
ns.addFeature({key = "bossjobs", name = "Boss jobs", line = "One job for each member on each boss. Yours shows large when that boss is next", group = "PvE", head = "Raid night"})
ns.addFeature({key = "resist", name = "Resist check", line = "The resistance a boss needs, what you have, and for the leader who is short", group = "PvE", head = "Raid night"})
ns.addFeature({key = "lastpull", name = "Last pull", line = "The raid's end time, one warning when one more pull fits, and one line at the end", group = "PvE", head = "Raid night"})
ns.addAlert({key = "flaskcall", name = "Flask now or save it, at a ready check", feature = "flaskcalls", group = "PvE", sound = "rush", cooldown = 0})
ns.addAlert({key = "bossjob", name = "Your job on the next boss", feature = "bossjobs", group = "PvE", sound = "horn", cooldown = 0})
ns.addAlert({key = "resistshort", name = "Your resistance is short, or for the leader who is", feature = "resist", group = "PvE", sound = "rush", cooldown = 0})
ns.addAlert({key = "lastpull", name = "One more pull fits, and the raid's end time", feature = "lastpull", group = "PvE", sound = "horn", cooldown = 0})
ns.EVENT_PARTS = ns.EVENT_PARTS or {}
table.insert(ns.EVENT_PARTS, "rrEventRows")

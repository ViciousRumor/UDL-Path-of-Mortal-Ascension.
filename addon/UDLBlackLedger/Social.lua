local _, ns = ...

-- Daily tasks and the Leaderboard. Everything is counted from the game log (Observer.lua), which records
-- what the game itself reports. Each addon shares a short weekly summary of its own character with the
-- guild, so the Leaderboard fills in without anyone submitting anything. Nothing here awards Favor.

local DAY = 86400

-- Days and weeks run on UTC, so every member has the same tasks on the same day. Weeks start on Monday.
function ns.dayKey(t) return date("!%Y-%m-%d", t) end
function ns.weekKey(t)
    local week = math.floor((math.floor(t / DAY) + 3) / 7)   -- 1 January 1970 was a Thursday
    return date("!%Y-%m-%d", week * 7 * DAY - 3 * DAY)
end
local function dayStart(t) return math.floor(t / DAY) * DAY end
local function weekStart(t)
    local week = math.floor((math.floor(t / DAY) + 3) / 7)
    return week * 7 * DAY - 3 * DAY
end

-- How many honorable kills a "kills" log entry added.
local function killGain(e)
    if type(e.data) == "table" and type(e.data.gain) == "number" then return e.data.gain end
    return tonumber(tostring(e.detail or ""):match("%(%+(%d+)%)")) or 0
end
local function withGuildmate(e) return type(e.with) == "table" and #e.with >= 2 end

-- The things the game log can count, over a stretch of time.
function ns.logStats(log, from, to)
    local s = {kills = 0, battlegrounds = 0, wins = 0, bosses = 0, runs = 0, groupRuns = 0, dailyGroupRuns = 0,
        levels = 0, skills = 0, grouped = 0, greeted = 0, thanks = 0, mates = {}}
    for _, e in ipairs(log or {}) do
        if type(e.t) == "number" and e.t >= from and e.t < to then
            if e.kind == "kills" then s.kills = s.kills + killGain(e)
            elseif e.kind == "battleground" and tostring(e.detail):find("^Battleground finished") then
                s.battlegrounds = s.battlegrounds + 1
                if type(e.data) == "table" and e.data.won then s.wins = s.wins + 1 end
            elseif e.kind == "boss" then s.bosses = s.bosses + 1
            elseif e.kind == "instance" or (e.kind == "battleground" and tostring(e.detail):find("^Entered")) then
                s.runs = s.runs + 1
                if withGuildmate(e) then
                    s.groupRuns = s.groupRuns + 1
                    local isRaid = (type(e.data) == "table" and e.data.type == "raid") or tostring(e.detail):find("^Entered raid:") ~= nil
                    if not isRaid then s.dailyGroupRuns = s.dailyGroupRuns + 1 end
                end
            elseif e.kind == "level" then s.levels = s.levels + 1
            elseif e.kind == "skill" then s.skills = s.skills + 1
            elseif e.kind == "group" then
                s.grouped = s.grouped + 1
                if type(e.data) == "table" and e.data.name then s.mates[e.data.name] = true end
            elseif e.kind == "greet" then s.greeted = s.greeted + 1
            elseif e.kind == "thanks" then s.thanks = s.thanks + 1
            end
        end
    end
    return s
end

-- The task list. Each is small enough for a new Initiate; "social" tasks need another guild member.
ns.DAILY_TASKS = {
    {id = "greet", social = true, text = "Greet the guild in guild chat", done = function(s) return s.greeted > 0 end},
    {id = "group", social = true, text = "Group up with a guildmate", done = function(s) return s.grouped > 0 end},
    {id = "grouprun", social = true, text = "Do a dungeon or battleground with a guildmate", done = function(s) return (s.dailyGroupRuns or 0) > 0 end},
    {id = "thank", social = true, text = "Thank a guildmate (Guild tab, Daily tasks)", done = function(s) return s.thanks > 0 end},
    {id = "kills", text = "Earn 10 honorable kills", done = function(s) return s.kills >= 10 end, goal = 10, value = "kills"},
    {id = "battleground", text = "Finish a battleground", done = function(s) return s.battlegrounds > 0 end},
    {id = "boss", text = "Defeat a dungeon or raid boss", done = function(s) return s.bosses > 0 end},
    {id = "run", text = "Enter a dungeon, raid or battleground", done = function(s) return s.runs > 0 end},
    {id = "grow", text = "Gain a level or a profession skill point", done = function(s) return s.levels + s.skills > 0 end},
}

-- A small fixed hash of the day, so every addon picks the same three tasks.
local function seed(text)
    local h = 7
    for i = 1, #text do h = (h * 31 + text:byte(i)) % 2147483647 end
    return h
end

-- Today's three tasks: one social task and two others, the same for everyone.
function ns.dailyTasks(day)
    local social, other = {}, {}
    for _, t in ipairs(ns.DAILY_TASKS) do
        if t.social then social[#social+1] = t else other[#other+1] = t end
    end
    local h = seed(day)
    local first = social[h % #social + 1]
    local a = other[math.floor(h / 7) % #other + 1]
    local rest = {}
    for _, t in ipairs(other) do if t ~= a then rest[#rest+1] = t end end
    local b = rest[math.floor(h / 101) % #rest + 1]
    return {first, a, b}
end

-- 0.256.0 (Decide 235): Daily tasks follow the member's own midnight, as Whispers do. The panel tells the member's
-- own time here (ns.ownOffset, seconds ahead of UTC). Without it a day runs on UTC, as it always did.
-- A day is a number, days since 1970, and its key is its date. Each day's stretch of time is kept (db.daily.wins),
-- and no two stretches overlap, so no deed counts for two days when a clock or a time zone moves:
--   a day that has begun runs on until its end, also when the member's own date is ahead of it or behind it
--   a new day begins where the day before it ended, never earlier
--   the first day under this rule is the UTC day the member was in. It ends at the member's own midnight.
ns.DAILY_KEPT = 21   -- days whose stretch is kept
local function ownOff(now) return tonumber(ns.ownOffset and ns.ownOffset(now)) or 0 end
local function dayName(d) return ns.dayKey(d * DAY) end
-- The stretch of day d when none is kept: by UTC before this rule began, by the member's own time after, and
-- clear of the kept days around it.
local midCache, midCount, midFn, midDate, midOff = {}, 0, nil, nil, nil
local function localMid(d, off)
    local fn = ns.ownOffset
    if fn ~= midFn or date ~= midDate or off ~= midOff then
        midCache, midCount, midFn, midDate, midOff = {}, 0, fn, date, off
    end
    local hit = midCache[d]
    if hit ~= nil then return hit end
    local raw = fn ~= nil and ns.panel and fn == ns.panel.localOffset and ns.panel.rawOffset
    local o = raw and (tonumber(raw(d * DAY - off)) or 0) or ownOff(d * DAY - off)
    local v = d * DAY - o
    if midCount >= 32 then midCache, midCount = {}, 0 end
    midCache[d], midCount = v, midCount + 1
    return v
end
local function looseWin(wins, d, off)
    local first
    for k in pairs(wins) do if not first or k < first then first = k end end
    local from, till = localMid(d, off), localMid(d + 1, off)
    if first and d < first then from, till = d * DAY, math.min((d + 1) * DAY, wins[first].from) end
    for k, w in pairs(wins) do
        if k < d and w.till > from then from = w.till end
        if k > d and w.from < till then till = w.from end
    end
    return from, math.max(from, till)
end
-- The day the member is in: its number, where it began and where it ends.
function ns.dailyDay(db, now)
    db.daily = type(db.daily) == "table" and db.daily or {}
    db.daily.wins = type(db.daily.wins) == "table" and db.daily.wins or {}
    local wins, off = db.daily.wins, ownOff(now)
    local own, utc = math.floor((now + off) / DAY), math.floor(now / DAY)
    if next(wins) == nil and off ~= 0 then
        -- The first day: the UTC day goes on. West of UTC it ends at the member's own midnight, east of it at UTC midnight.
        wins[utc] = {from = utc * DAY, till = own <= utc and localMid(utc + 1, off) or (utc + 1) * DAY}
    end
    local at, last
    for d, w in pairs(wins) do
        if w.from <= now then
            if now < w.till and (not at or d > at) then at = d end
            if not last or d > last then last = d end
        end
    end
    if not at and last and last >= own then
        -- The member's own date fell back behind a day that has begun. That day goes on to its own midnight.
        at = last
        wins[at].till = localMid(at + 1, off)
        for d, w in pairs(wins) do if d > at and w.from < wins[at].till then wins[at].till = w.from end end
    end
    if not at then
        local from, till = looseWin(wins, own, off)
        wins[own] = {from = from, till = till}
        at = own
        local top = own
        for d in pairs(wins) do if d > top then top = d end end
        for d in pairs(wins) do if d < top - ns.DAILY_KEPT then wins[d] = nil end end
        if type(db.daily.done) == "table" then
            local cutoffDay = dayName(top - ns.DAILY_KEPT)
            for k in pairs(db.daily.done) do
                if type(k) ~= "string" or k < cutoffDay then db.daily.done[k] = nil end
            end
        end
    end
    if not wins[at] then return at, 0, 0 end
    return at, wins[at].from, wins[at].till
end

-- Observer and practice append immutable entries, dropping the oldest at
-- capacity. Check both ends as well as length for that constant-size case.
-- Cache only private inputs. Daily streaks and roster ranks stay live.
local windows = setmetatable({}, {__mode = "k"})
local function logWindows(log)
    if not log then return {} end
    local n, w = #log, windows[log]
    if not w or w.n ~= n or w.first ~= log[1] or w.last ~= log[n] then
        w = {n = n, first = log[1], last = log[n]}
        windows[log] = w
    end
    return w
end
local function windowStats(log, from, to)
    local w = logWindows(log)
    for _, part in ipairs(w) do
        if part.from == from and part.to == to then return part.stats end
    end
    local stats = ns.logStats(log, from, to)
    if #w >= 10 then table.remove(w, 1) end
    w[#w+1] = {from = from, to = to, stats = stats}
    return stats
end

-- Save any completed tasks for an entry's day before it rolls off db.log.
function ns.dailyNoteDrop(db, entry)
    if type(db) ~= "table" or type(entry) ~= "table" or type(entry.t) ~= "number" then return end
    local k = entry.kind
    if k ~= "greet" and k ~= "group" and k ~= "thanks" and k ~= "kills"
        and k ~= "battleground" and k ~= "instance" and k ~= "boss" and k ~= "level" and k ~= "skill" then
        return
    end
    local wins = type(db.daily) == "table" and type(db.daily.wins) == "table" and db.daily.wins or nil
    local d, from, till
    if wins then
        for n, w in pairs(wins) do
            if type(w) == "table" and entry.t >= w.from and entry.t < w.till then
                d, from, till = n, w.from, w.till
                break
            end
        end
    end
    if not d then
        if not wins or next(wins) == nil then
            d, from, till = ns.dailyDay(db, entry.t)
        else
            local off = ownOff(entry.t)
            d = math.floor((entry.t + off) / DAY)
            from, till = looseWin(wins, d, off)
        end
    end
    local day = dayName(d)
    local s = ns.logStats(db.log, from, till)
    db.daily = type(db.daily) == "table" and db.daily or {}
    db.daily.done = type(db.daily.done) == "table" and db.daily.done or {}
    db.daily.days = type(db.daily.days) == "table" and db.daily.days or {}
    local kept, all = type(db.daily.done[day]) == "table" and db.daily.done[day] or nil, true
    for _, t in ipairs(ns.dailyTasks(day)) do
        if t.done(s) then
            if not kept then kept = {}; db.daily.done[day] = kept end
            kept[t.id] = true
        elseif not (kept and kept[t.id]) then
            all = false
        end
    end
    if all then db.daily.days[day] = true end
end

-- Today's tasks with whether each is done, and the streak of days with all three done.
function ns.dailyStatus(db, now)
    local d, from, till = ns.dailyDay(db, now)
    local day = dayName(d)
    local s = windowStats(db.log, from, till)
    db.daily = type(db.daily) == "table" and db.daily or {}
    db.daily.days = db.daily.days or {}
    db.daily.done = type(db.daily.done) == "table" and db.daily.done or {}
    local kept = type(db.daily.done[day]) == "table" and db.daily.done[day] or nil
    local allKept = db.daily.days[day]
    local tasks, all = {}, true
    for _, t in ipairs(ns.dailyTasks(day)) do
        local live = t.done(s) and true or false
        local done = live or (kept and kept[t.id] and true) or (allKept and true) or false
        if done and not (kept and kept[t.id]) then
            if not kept then kept = {}; db.daily.done[day] = kept end
            kept[t.id] = true
        end
        all = all and done
        local prog = t.value and math.min(done and t.goal or s[t.value], t.goal) or nil
        tasks[#tasks+1] = {id = t.id, text = t.text, done = done, progress = prog, goal = t.goal}
    end
    if all then db.daily.days[day] = true end
    local streak, t = 0, d
    if not db.daily.days[day] then t = d - 1 end   -- today still open: the streak runs to yesterday
    while db.daily.days[dayName(t)] do streak = streak + 1; t = t - 1 end
    if streak > (db.daily.best or 0) then db.daily.best = streak end
    return {day = day, tasks = tasks, complete = all, streak = streak, best = db.daily.best or 0, from = from, till = till}
end

-- Leaderboard -------------------------------------------------------------------------------------

ns.BOARD = {
    {key = "kills", name = "Honorable kills"},
    {key = "battlegrounds", name = "Battlegrounds finished"},
    {key = "bosses", name = "Bosses defeated"},
    {key = "groupRuns", name = "Runs with guildmates"},
    {key = "tasks", name = "Daily tasks done"},
    {key = "thanked", name = "Thanks received"},
}
ns.GOAL_KINDS = {
    {key = "kills", name = "honorable kills", default = 500},
    {key = "groupRuns", name = "runs with guildmates", default = 25},
    {key = "bosses", name = "bosses defeated", default = 40},
    {key = "battlegrounds", name = "battlegrounds finished", default = 30},
    {key = "tasks", name = "daily tasks done", default = 100},
}

-- This character's numbers for the week, as shared with the guild.
function ns.weekStats(db, now, roster)
    local from = weekStart(now)
    local s = windowStats(db.log, from, from + 7 * DAY)
    local tasks = 0
    -- 0.256.0 (Decide 235): each day is counted over its own stretch, the one the member saw, so no deed counts twice.
    local wins = type(db.daily) == "table" and type(db.daily.wins) == "table" and db.daily.wins or {}
    local doneByDay = type(db.daily) == "table" and type(db.daily.done) == "table" and db.daily.done or nil
    local daysDone = type(db.daily) == "table" and type(db.daily.days) == "table" and db.daily.days or nil
    for d = 0, 6 do
        local n = math.floor(from / DAY) + d
        local a, b
        if wins[n] then a, b = wins[n].from, wins[n].till else a, b = looseWin(wins, n, ownOff(now)) end
        if a <= now and b > a then
            local ds = windowStats(db.log, a, b)
            local dName = dayName(n)
            local kept = doneByDay and type(doneByDay[dName]) == "table" and doneByDay[dName] or nil
            local allKept = daysDone and daysDone[dName]
            for _, task in ipairs(ns.dailyTasks(dName)) do
                local live = task.done(ds)
                if live or (kept and kept[task.id]) or allKept then
                    tasks = tasks + 1
                    if live and type(db.daily) == "table" then
                        db.daily.done = type(db.daily.done) == "table" and db.daily.done or {}
                        doneByDay = db.daily.done
                        if not kept then kept = {}; doneByDay[dName] = kept end
                        kept[task.id] = true
                    end
                end
            end
        end
    end
    local thanked = 0
    for _, n in pairs((db.thanked or {})[ns.weekKey(now)] or {}) do thanked = thanked + n end
    local status = ns.dailyStatus(db, now)
    return {kills = s.kills, battlegrounds = s.battlegrounds, wins = s.wins, bosses = s.bosses, groupRuns = s.groupRuns,
        tasks = tasks, thanked = thanked, streak = status.streak, run = ns.bestRun(db.log, from, from + 7 * DAY, roster)}
end

-- The week's run that brought the most newer members along (Recruits, Initiates and Squires), then the
-- biggest group. roster: {Name = {rank=}} to tell who is newer.
local NEWER = {Recruit = true, Initiate = true, Squire = true}
function ns.bestRun(log, from, to, roster)
    local w = logWindows(log)
    if not w.runs or w.from ~= from or w.to ~= to then
        local runs = {}
        for _, e in ipairs(log or {}) do
            if type(e.t) == "number" and e.t >= from and e.t < to and (e.kind == "instance" or (e.kind == "battleground" and tostring(e.detail):find("^Entered")))
                and type(e.with) == "table" and #e.with >= 2 then runs[#runs+1] = e end
        end
        w.runs, w.from, w.to = runs, from, to
    end
    if #w.runs == 0 then return nil end
    -- A first name may match more than one surname. Any newer member
    -- matches, even if an older member shares that first name.
    local full, first, best = {}, {}, nil
    for name, member in pairs(roster or {}) do
        if NEWER[member.rank] then
            if type(name) == "string" then full[ns.recordNameKey(name)] = true end
            first[(tostring(name):match("^(%S+)") or ""):lower()] = true
        end
    end
    for _, e in ipairs(w.runs) do
        local newer = 0
        for _, name in ipairs(e.with) do
            if (type(name) == "string" and full[ns.recordNameKey(name)]) or first[tostring(name):lower()] then
                newer = newer + 1
            end
        end
        local place = type(e.data) == "table" and e.data.name or tostring(e.detail):gsub("^Entered %a+: ", "")
        local score = newer * 100 + #e.with
        if not best or score > best.score then
            best = {score = score, place = tostring(place), with = {unpack(e.with, 1, math.min(5, #e.with))}, newer = newer}
        end
    end
    return best
end

-- ranked: whether this member chose to appear on the Leaderboard. Everyone's numbers count toward the
-- guild goal; only those who chose to appear are ranked.
function ns.buildWeekStats(me, stats, now, ranked)
    local parts = {}
    for _, b in ipairs(ns.BOARD) do parts[#parts+1] = ('"%s":%d'):format(b.key, stats[b.key] or 0) end
    parts[#parts+1] = ('"wins":%d,"streak":%d,"ranked":%s'):format(stats.wins or 0, stats.streak or 0, ranked and "true" or "false")
    local r = stats.run
    if type(r) == "table" then
        local with = {}
        for _, n in ipairs(r.with or {}) do with[#with+1] = ns.quote(n) end
        parts[#parts+1] = '"run":{"place":' .. ns.quote(r.place) .. ',"newer":' .. math.floor(r.newer or 0) .. ',"with":[' .. table.concat(with, ",") .. "]}"
    end
    return '{"schema":"udl.week-stats","version":1,"character":' .. ns.quote(me) .. ',"week":' .. ns.quote(ns.weekKey(now))
        .. ',"stats":{' .. table.concat(parts, ",") .. '},"at":' .. ns.quote(ns.timestamp(now)) .. "}"
end

function ns.buildGoal(me, kind, target, now, at)
    return '{"schema":"udl.guild-goal","version":1,"week":' .. ns.quote(ns.weekKey(now)) .. ',"kind":' .. ns.quote(kind)
        .. ',"target":' .. math.floor(target) .. ',"setBy":' .. ns.quote(me) .. ',"at":' .. math.floor(at or now) .. "}"
end

function ns.buildThanks(me, to, reason, now)
    return '{"schema":"udl.thanks","version":1,"from":' .. ns.quote(me) .. ',"to":' .. ns.quote(to)
        .. ',"reason":' .. ns.quote(reason or "") .. ',"week":' .. ns.quote(ns.weekKey(now)) .. ',"at":' .. ns.quote(ns.timestamp(now)) .. "}"
end

local function goalKind(key)
    for _, g in ipairs(ns.GOAL_KINDS) do if g.key == key then return g end end
end

-- Looking for group ----------------------------------------------------------------------------------
ns.LFG_KINDS = {"Dungeon", "Raid", "Battleground", "Anything"}
ns.LFG_MINUTES = 30
function ns.utf8CutBytes(s, maxBytes)
    s = tostring(s or "")
    if #s <= maxBytes then return s end
    local i, len = 1, #s
    while i <= len do
        local b = s:byte(i)
        local step = 1
        if b >= 240 then step = 4
        elseif b >= 224 then step = 3
        elseif b >= 192 then step = 2
        end
        if i + step - 1 > maxBytes or i + step - 1 > len then break end
        if step > 1 then
            local valid = true
            for j = i + 1, i + step - 1 do
                local cb = s:byte(j)
                if not cb or cb < 128 or cb > 191 then valid = false; break end
            end
            if not valid then step = 1 end
        end
        i = i + step
    end
    return s:sub(1, i - 1)
end
-- minutes 0 takes the member off the list.
function ns.buildLfg(me, kind, note, minutes)
    return '{"schema":"udl.lfg","version":1,"character":' .. ns.quote(me) .. ',"kind":' .. ns.quote(kind or "Anything")
        .. ',"note":' .. ns.quote(ns.utf8CutBytes(note or "", 80)) .. ',"minutes":' .. math.floor(minutes or 0) .. "}"
end
-- Who is ready right now, newest first; me is left out.
-- Match the advertised activity, never a word in a member's note.
local activities = {
    group = {Dungeon = true, Raid = true, Battleground = true, Anything = true},
    grouprun = {Dungeon = true, Battleground = true},
    run = {Dungeon = true, Raid = true, Battleground = true},
    boss = {Dungeon = true, Raid = true},
    battleground = {Battleground = true},
}
function ns.dailyGroups(tasks, listings)
    local matches = {}
    for _, e in ipairs(listings) do
        for _, task in ipairs(tasks) do
            local kinds = activities[task.id]
            if not task.done and kinds and kinds[e.kind] then
                matches[#matches+1] = {entry = e, task = task}
                break
            end
        end
    end
    return matches
end
-- Decide 359. Never infer a departure from a partial roster or the synthetic self row.
function ns.closeDeparted(db, roster, expected, me, now)
    if not expected or expected < 2 or not ns.rosterEntry(roster, me) then return false end
    local count = 0
    for name, member in pairs(roster) do
        if name == "" or not member.full or member.full == "" then return false end
        count = count + 1
    end
    if count ~= expected then return false end
    local function gone(name)
        if not name then return false end
        local member, _, ambiguous = ns.rosterEntry(roster, name)
        return not member and not ambiguous
    end
    for name in pairs(db.lfg or {}) do if gone(name) then db.lfg[name] = nil end end
    for name in pairs(db.duels and db.duels.asks or {}) do if gone(name) then db.duels.asks[name] = nil end end
    for _, w in pairs(db.warbands or {}) do if gone(w.leader) then w.open = false end end
    for _, b in pairs(db.bounties or {}) do
        if not b.auto and not b.claim and b.status == "Open" and gone(b.placer) then
            b.status, b.updatedAt, b.closedBy = "Withdrawn", ns.timestamp(now), b.placer
        end
    end
    for _, b in pairs(db.guildBounties or {}) do
        if b.status == "Open" and gone(b.placer) then
            ns.gbTaken(b)
            b.closed, b.status = {at = now, by = b.placer}, "Withdrawn"
        end
    end
    local bonds = ns.bonds(db)
    for k, pair in pairs(bonds.pairs) do
        if gone(pair.a) or gone(pair.b) then bonds.pairs[k] = nil end
    end
    for k, claim in pairs(bonds.claims) do
        if gone(claim.by) or gone(claim.to) then bonds.claims[k] = nil end
    end
    return true
end

function ns.lfgList(db, now, me)
    local list = {}
    for name, e in pairs(db.lfg or {}) do
        if e.expires > now and not ns.sameName(name, me) then list[#list+1] = {name = name, kind = e.kind, note = e.note, expires = e.expires, at = e.at} end
    end
    table.sort(list, function(a, b) return a.at > b.at end)
    return list
end

-- Ask the guild ----------------------------------------------------------------------------------------
local function utf8Cut(value, maxLetters, maxBytes)
    local s = tostring(value or "")
    local i, n, len = 1, 0, #s
    while i <= len do
        local b = s:byte(i)
        local step = 1
        if b >= 240 then step = 4
        elseif b >= 224 then step = 3
        elseif b >= 192 then step = 2
        end
        if i + step - 1 > len then break end
        if step > 1 then
            local valid = true
            for j = i + 1, i + step - 1 do
                local cb = s:byte(j)
                if not cb or cb < 128 or cb > 191 then valid = false; break end
            end
            if not valid then step = 1 end
        end
        if n + 1 > maxLetters or (maxBytes and i + step - 1 > maxBytes) then break end
        n = n + 1
        i = i + step
    end
    return s:sub(1, i - 1)
end

function ns.buildQuestion(me, id, text, now)
    return '{"schema":"udl.question","version":1,"id":' .. ns.quote(id) .. ',"from":' .. ns.quote(me)
        .. ',"text":' .. ns.quote(utf8Cut(text, 200, 800)) .. ',"at":' .. ns.quote(ns.timestamp(now)) .. "}"
end
function ns.buildAnswer(me, id, text, now)
    return '{"schema":"udl.answer","version":1,"id":' .. ns.quote(id) .. ',"from":' .. ns.quote(me)
        .. ',"text":' .. ns.quote(utf8Cut(text, 200, 800)) .. ',"at":' .. ns.quote(ns.timestamp(now)) .. "}"
end
-- 0.256.0 (owner, Decide 247): one member gives a question three answers at most. A question holds twenty, as before.
ns.ANSWERS_EACH, ns.ANSWERS_MOST = 3, 20
-- The answers a question keeps: of each member the three written first, by the moment on the answer and then by its words,
-- so every addon keeps the same three whatever order they arrived in. The list keeps its order. Saved questions with more
-- from one member, kept by an older version, show three and lose nothing else.
function ns.answersKept(answers)
    local by, keep, out = {}, {}, {}
    if type(answers) ~= "table" then return out end
    for _, a in ipairs(answers) do
        if type(a) == "table" then
            local who = tostring(a.from):lower()
            by[who] = by[who] or {}
            by[who][#by[who]+1] = a
        end
    end
    for _, list in pairs(by) do
        table.sort(list, function(x, y)
            local ax, ay = type(x.at) == "string" and x.at or "", type(y.at) == "string" and y.at or ""
            if ax ~= ay then return ax < ay end
            return tostring(x.text) < tostring(y.text)
        end)
        for i = 1, math.min(ns.ANSWERS_EACH, #list) do keep[list[i]] = true end
    end
    for _, a in ipairs(answers) do if keep[a] then out[#out+1] = a end end
    return out
end
-- How many answers of this member a question keeps.
function ns.answersBy(db, id, name)
    local q, n = db.questions and db.questions[id], 0
    for _, a in ipairs(q and ns.answersKept(q.answers) or {}) do if ns.sameName(a.from, name) then n = n + 1 end end
    return n
end
-- The last week's questions, newest first.
function ns.questions(db, now)
    local list = {}
    for id, q in pairs(db.questions or {}) do
        if (q.seen or 0) > now - 7 * DAY then list[#list+1] = {id = id, from = q.from, text = q.text, at = q.at, seen = q.seen, answers = ns.answersKept(q.answers)} end
    end
    table.sort(list, function(a, b) return (a.seen or 0) > (b.seen or 0) end)
    return list
end
local function forgetOldQuestions(db, now)
    for id, q in pairs(db.questions or {}) do if (q.seen or 0) < now - 14 * DAY then db.questions[id] = nil end end
end

ns.QUESTIONS_MOST, ns.THANKS_WEEKS = 50, 2
-- Shared summaries, goals and thanks from other members.
function ns.receiveSocial(db, json, record, sender, me, roster, now)
    now = now or time()
    local member = roster[sender]
    if not member then return nil, "not a guild member" end
    db.board = type(db.board) == "table" and db.board or {}
    if record.schema == "udl.week-stats" then
        if not ns.sameName(record.character, sender) then return nil, "a member shares only their own numbers" end
        if type(record.week) ~= "string" or type(record.stats) ~= "table" then return nil, "invalid summary" end
        -- 0.228.0: only this week and last week are taken, so a made-up week can never push the real ones out.
        if record.week ~= ns.weekKey(now) and record.week ~= ns.weekKey(now - 7 * 86400) and record.week ~= ns.weekKey(now + 86400) then return nil, "not this week or last week" end
        for w in pairs(db.board) do if type(w) ~= "string" or w > ns.weekKey(now + 86400) then db.board[w] = nil end end
        local stats = {}
        for _, b in ipairs(ns.BOARD) do stats[b.key] = math.max(0, math.min(100000, math.floor(tonumber(record.stats[b.key]) or 0))) end
        stats.wins = math.max(0, math.min(100000, math.floor(tonumber(record.stats.wins) or 0)))
        stats.streak = math.max(0, math.min(100000, math.floor(tonumber(record.stats.streak) or 0)))
        stats.ranked = record.stats.ranked == true
        local r = record.stats.run
        if type(r) == "table" and type(r.place) == "string" and type(r.with) == "table" then
            local with = {}
            for i, n in ipairs(r.with) do if i <= 5 and type(n) == "string" then with[#with+1] = n:sub(1, 40) end end
            stats.run = {place = r.place:sub(1, 60), newer = math.max(0, math.min(5, math.floor(tonumber(r.newer) or 0))), with = with}
        end
        db.board[record.week] = db.board[record.week] or {}
        db.board[record.week][ns.shortName(sender)] = stats
        -- Keep the last eight weeks only.
        local weeks = {}
        for w in pairs(db.board) do weeks[#weeks+1] = w end
        table.sort(weeks)
        for i = 1, #weeks - 8 do db.board[weeks[i]] = nil end
        return "week-stats", record.week
    elseif record.schema == "udl.guild-goal" then
        if member.rank ~= "Inner Council" then return nil, "only Inner Council sets the guild goal" end
        local target = math.floor(tonumber(record.target) or 0)
        if not goalKind(record.kind) or not (target >= 1 and target <= 1000000) or type(record.week) ~= "string" then return nil, "invalid goal" end
        local at = tonumber(record.at)
        if at and at > now + 600 then return nil, "from the future" end
        db.goals = type(db.goals) == "table" and db.goals or {}
        local old = db.goals[record.week]
        local oldAt = old and tonumber(old.at) or 0
        if not at then
            if oldAt > 0 then return nil, "older" end
        elseif at < oldAt then
            return nil, "older"
        end
        db.goals[record.week] = {kind = record.kind, target = target, setBy = sender, at = at or oldAt}
        local weeks = {}
        for w in pairs(db.goals) do weeks[#weeks+1] = w end
        if #weeks > 12 then
            table.sort(weeks, function(a, b) return tostring(a) < tostring(b) end)
            for i = 1, #weeks - 12 do db.goals[weeks[i]] = nil end
        end
        return "guild-goal", record.week
    elseif record.schema == "udl.lfg" then
        if not ns.sameName(record.character, sender) then return nil, "a member speaks only for themselves" end
        db.lfg = type(db.lfg) == "table" and db.lfg or {}
        local minutes = math.max(0, math.min(120, math.floor(tonumber(record.minutes) or 0)))
        local kind = "Anything"
        for _, k in ipairs(ns.LFG_KINDS) do if k == record.kind then kind = k end end
        local key = ns.shortName(sender)
        if minutes == 0 then db.lfg[key] = nil; return "lfg", key end
        db.lfg[key] = {kind = kind, note = tostring(record.note or ""):sub(1, 80), expires = now + minutes * 60, at = now}
        return "lfg", key
    elseif record.schema == "udl.question" then
        if not ns.sameName(record.from, sender) or type(record.id) ~= "string" or record.id == "" or #record.id > 60 or type(record.text) ~= "string" or record.text == "" then
            return nil, "invalid question"
        end
        db.questions = type(db.questions) == "table" and db.questions or {}
        forgetOldQuestions(db, now)
        local q = db.questions[record.id] or {answers = {}}
        -- 0.253.0: a question stays with the member who asked it, and one member fills only so many.
        if q.from and not ns.sameName(q.from, sender) then return nil, "that question belongs to another member" end
        local qText = utf8Cut(record.text, 200, 800)
        if qText == "" then return nil, "invalid question" end
        local qAt = (type(record.at) == "string" or type(record.at) == "number") and tostring(record.at):sub(1, 40) or nil
        q.from, q.text, q.at, q.seen = ns.shortName(sender), qText, qAt, q.seen or now
        db.questions[record.id] = q
        local rows = {}
        for id, x in pairs(db.questions) do
            if ns.sameName(x.from, sender) then rows[#rows+1] = {at = tostring(x.at or ""), key = id, drop = function() db.questions[id] = nil end} end
        end
        ns.newestStay(rows, ns.QUESTIONS_MOST)
        return "question", record.id
    elseif record.schema == "udl.answer" then
        if not ns.sameName(record.from, sender) or type(record.id) ~= "string" or record.id == "" or #record.id > 60 or type(record.text) ~= "string" or record.text == "" then
            return nil, "invalid answer"
        end
        db.questions = type(db.questions) == "table" and db.questions or {}
        local q = db.questions[record.id]
        if not q then return nil, "unknown question" end
        -- 0.256.0: the three of a member that were written first stay, here and on every other addon. A fourth is refused.
        -- One written before those three takes the place of the last of them, also on a question that is full.
        local text = utf8Cut(record.text, 200, 800)
        if text == "" then return nil, "invalid answer" end
        local with = ns.answersKept(q.answers)
        for _, a in ipairs(with) do if a.from == ns.shortName(sender) and a.text == text then return "answer", record.id end end
        local new = {from = ns.shortName(sender), text = text, at = type(record.at) == "string" and record.at:sub(1, 40) or nil}
        with[#with+1] = new
        local kept, stays = ns.answersKept(with), false
        for _, a in ipairs(kept) do if a == new then stays = true end end
        if not stays then return nil, "a member gives one question three answers" end
        if #kept > ns.ANSWERS_MOST then return nil, "the question has enough answers" end
        q.answers = kept
        return "answer", record.id
    elseif record.schema == "udl.thanks" then
        if not ns.sameName(record.from, sender) then return nil, "thanks come from the sender" end
        if not ns.sameName(record.to, me) then return nil, "not for this character" end
        if ns.sameName(record.from, me) then return nil, "no thanking yourself" end
        -- 0.253.0: a real week, not older than the thanks one can still be told of. A made-up week gave three more.
        local week, first = type(record.week) == "string" and record.week or "?", ns.weekKey(now - ns.THANKS_WEEKS * 7 * DAY)
        local start = ns.stampTime(week .. "T00:00:00")
        if not start or ns.weekKey(start) ~= week or week < first or week > ns.weekKey(now + DAY) then return nil, "not a week of late" end
        db.thanked = type(db.thanked) == "table" and db.thanked or {}
        for w in pairs(db.thanked) do if type(w) ~= "string" or w < first then db.thanked[w] = nil end end
        db.thanked[week] = db.thanked[week] or {}
        local from = ns.shortName(sender)
        if (db.thanked[week][from] or 0) >= 3 then return nil, "three thanks a week from one member" end
        db.thanked[week][from] = (db.thanked[week][from] or 0) + 1
        db.thanksLog = db.thanksLog or {}
        table.insert(db.thanksLog, 1, {from = from, reason = tostring(record.reason or ""):sub(1, 120), at = record.at})
        while #db.thanksLog > 50 do table.remove(db.thanksLog) end
        db.thanksTotal = (db.thanksTotal or 0) + 1
        return "thanks", from
    end
    return nil, "unknown"
end

-- The week's board: for each category the top five and this character's place; and the guild goal.
-- Decide 362. Review only, never cap or remove a score. A kill every minute for a whole week.
local function weekCheck(key, value, council)
    return council and key == "kills" and value > 7 * 24 * 60 or nil
end
function ns.leaderboard(db, me, myStats, now, iAmRanked, council)
    local week = ns.weekKey(now)
    local rows = {}
    for name, stats in pairs((db.board or {})[week] or {}) do rows[name] = stats end
    myStats.ranked = iAmRanked and true or false
    rows[ns.shortName(me)] = myStats
    local out = {week = week, categories = {}}
    for _, b in ipairs(ns.BOARD) do
        local list = {}
        for name, stats in pairs(rows) do
            if stats.ranked and (stats[b.key] or 0) > 0 then list[#list+1] = {name = name, value = stats[b.key], check = weekCheck(b.key, stats[b.key], council)} end
        end
        table.sort(list, function(x, y) if x.value ~= y.value then return x.value > y.value end return x.name < y.name end)
        local mine
        for i, r in ipairs(list) do if ns.sameName(r.name, me) then mine = i end end
        local top = {}
        for i = 1, math.min(5, #list) do top[i] = list[i] end
        out.categories[#out.categories+1] = {key = b.key, name = b.name, top = top, mine = mine, count = #list,
            myValue = myStats[b.key] or 0}
    end
    -- Run of the week: the run that brought the most newer members along. Everyone counts, ranked or not.
    local run, runBy
    for name, stats in pairs(rows) do
        local r = stats.run
        if type(r) == "table" and r.newer and r.newer > 0 then
            local score = r.newer * 100 + #(r.with or {})
            if not run or score > run.score or (score == run.score and name < runBy) then run, runBy = {score = score, place = r.place, with = r.with, newer = r.newer}, name end
        end
    end
    out.run = run and {by = runBy, place = run.place, with = run.with, newer = run.newer} or nil
    local goal = (db.goals or {})[week]
    local kind = goalKind(goal and goal.kind or "kills")
    local target = goal and goal.target or kind.default
    local total, check = 0, nil
    for _, stats in pairs(rows) do
        local value = stats[kind.key] or 0
        total = total + value
        check = check or weekCheck(kind.key, value, council)
    end
    out.goal = {check = check, kind = kind.key, name = kind.name, target = target, total = total, setBy = goal and goal.setBy}
    return out
end

-- A session's summary: kept when the character logs out, shown once at the next login.
function ns.sessionSummary(db, from, to)
    local s = ns.logStats(db.log, from, to)
    local deaths = 0
    for _, d in ipairs((db.war or {}).deaths or {}) do if d.at >= from and d.at <= to and d.pvp then deaths = deaths + 1 end end
    return {from = from, to = to, kills = s.kills or 0, deaths = deaths, battlegrounds = s.battlegrounds or 0, wins = s.wins or 0,
        bosses = s.bosses or 0, groupRuns = s.groupRuns or 0}
end
function ns.sessionText(s)
    local mins = math.max(1, math.floor((s.to - s.from) / 60))
    local length = mins >= 60 and ("%d h %d min"):format(math.floor(mins / 60), mins % 60) or (mins .. " min")
    local parts = {}
    local function add(n, one, many) if n > 0 then parts[#parts+1] = n .. " " .. (n == 1 and one or many) end end
    add(s.kills, "honorable kill", "honorable kills")
    add(s.deaths, "death to enemy players", "deaths to enemy players")
    add(s.battlegrounds, "battleground", "battlegrounds")
    add(s.wins, "win", "wins")
    add(s.bosses, "boss", "bosses")
    add(s.groupRuns, "run with guildmates", "runs with guildmates")
    return ("Last time (%s, %s): %s."):format(ns.displayDate(s.from), length, #parts > 0 and table.concat(parts, ", ") or "a quiet session")
end

-- Guildmates coming back after a long time away. away: what this character last saw of each member's days
-- away while offline. Returns the names back after at least minDays, and updates away.
function ns.returningMembers(away, roster, me, minDays)
    local back = {}
    for name, r in pairs(roster) do
        if not ns.sameName(name, me) then
            if not r.online then
                away[name] = tonumber(r.daysAway) or away[name]
            else
                if away[name] and away[name] >= (minDays or 7) then back[#back+1] = {name = name, days = away[name]} end
                away[name] = 0
            end
        end
    end
    table.sort(back, function(a, b) return a.name < b.name end)
    return back
end

-- 0.268.0 (owner, Decide 274 and 275): no day and no week turns at another moment than before. Each text names the moment
-- on the member's own clock, and this is the one place that words it.
local WEEKDAYS = {"Sunday", "Monday", "Tuesday", "Wednesday", "Thursday", "Friday", "Saturday"}
local WEEK = 7 * DAY
-- A moment on the member's own clock: the day's name and the hour, as "Monday" and "01:00".
function ns.ownClock(t)
    t = tonumber(t) or 0
    local own = t + (tonumber(ns.ownOffset and ns.ownOffset(t)) or 0)
    return WEEKDAYS[(math.floor(own / DAY) + 4) % 7 + 1], ("%02d:%02d"):format(math.floor(own % DAY / 3600), math.floor(own % 3600 / 60))
end
-- Decide 275: daily limits turn at 00:00 UTC. The hour that is on the member's clock: "19:00 your time".
function ns.dayTurn(now)
    now = tonumber(now) or time()
    local _, hour = ns.ownClock((math.floor(now / DAY) + 1) * DAY)
    return hour .. " your time"
end
function ns.backAt(now) return "Back at " .. ns.dayTurn(now) end
function ns.localMoment(at)
    local day, hour = ns.ownClock(at)
    return day .. " " .. hour .. " your time"
end
-- The Oath suggestion turns with the realm date, not with the daily Souls limit.
function ns.nextOathTime(realm, now)
    now = tonumber(now) or time()
    local h, m = tostring(realm or ""):match(" (%d%d):(%d%d)")
    if not h then return ns.localMoment((math.floor(now / DAY) + 1) * DAY) end
    return ns.localMoment(now - now % 60 + (1440 - tonumber(h) * 60 - tonumber(m)) * 60)
end
function ns.dailyHint(text)
    if type(text) == "string" and text:find("once a day", 1, true) then
        return text:gsub("%.$", "") .. ". " .. ns.backAt()
    end
    return text
end
-- Decide 274: what turns each week, and when. A number is the days after Thursday 00:00 UTC (Monday 4, Tuesday 5),
-- "game" follows the game's weekly reset, "own" is Monday by the member's own clock.
ns.WEEK_TURN = {standings = 4, thanks = 4, draft = 4, saga = 4, reaping = 4, crown = 4, rite = 5, bingo = 5, omens = 0,
    cityraid = "game", grounds = "game", zone = "game", season = "game", warchronicle = "game", helpinghand = "game", chronicle = "own"}
-- The line a screen shows: "Resets Monday 01:00 your time".
function ns.weekReset(what, now)
    local turn = ns.WEEK_TURN[what]
    if turn == "game" then
        local day, hour = ns.ownClock(ns.resetWeekStart(tonumber(now) or time()) + ns.WEEK)
        return (what == "season" and "Week resets " or "Resets ") .. day .. " " .. hour .. " your time"
    end
    if turn == "own" then return "Resets Monday 00:00 your time" end
    if type(turn) ~= "number" then return "" end
    now = tonumber(now) or time()
    local first = turn * DAY
    local day, hour = ns.ownClock(first + (math.floor((now - first) / WEEK) + 1) * WEEK)
    return ("Resets %s %s your time"):format(day, hour)
end

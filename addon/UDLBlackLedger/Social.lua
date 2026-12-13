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
    local s = {kills = 0, battlegrounds = 0, wins = 0, bosses = 0, runs = 0, groupRuns = 0, levels = 0, skills = 0,
        grouped = 0, greeted = 0, thanks = 0, mates = {}}
    for _, e in ipairs(log or {}) do
        if type(e.t) == "number" and e.t >= from and e.t < to then
            if e.kind == "kills" then s.kills = s.kills + killGain(e)
            elseif e.kind == "battleground" and tostring(e.detail):find("^Battleground finished") then
                s.battlegrounds = s.battlegrounds + 1
                if type(e.data) == "table" and e.data.won then s.wins = s.wins + 1 end
            elseif e.kind == "boss" then s.bosses = s.bosses + 1
            elseif e.kind == "instance" or (e.kind == "battleground" and tostring(e.detail):find("^Entered")) then
                s.runs = s.runs + 1
                if withGuildmate(e) then s.groupRuns = s.groupRuns + 1 end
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
    {id = "grouprun", social = true, text = "Do a dungeon or battleground with a guildmate", done = function(s) return s.groupRuns > 0 end},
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

-- Today's tasks with whether each is done, and the streak of days with all three done.
function ns.dailyStatus(db, now)
    local day = ns.dayKey(now)
    local s = ns.logStats(db.log, dayStart(now), dayStart(now) + DAY)
    local tasks, all = {}, true
    for _, t in ipairs(ns.dailyTasks(day)) do
        local done = t.done(s) and true or false
        all = all and done
        tasks[#tasks+1] = {id = t.id, text = t.text, done = done, progress = t.value and math.min(s[t.value], t.goal) or nil, goal = t.goal}
    end
    db.daily = type(db.daily) == "table" and db.daily or {}
    db.daily.days = db.daily.days or {}
    if all then db.daily.days[day] = true end
    local streak, t = 0, now
    if not db.daily.days[day] then t = now - DAY end   -- today still open: the streak runs to yesterday
    while db.daily.days[ns.dayKey(t)] do streak = streak + 1; t = t - DAY end
    if streak > (db.daily.best or 0) then db.daily.best = streak end
    return {day = day, tasks = tasks, complete = all, streak = streak, best = db.daily.best or 0}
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
function ns.weekStats(db, now)
    local from = weekStart(now)
    local s = ns.logStats(db.log, from, from + 7 * DAY)
    local tasks = 0
    for d = 0, 6 do
        local t = from + d * DAY
        if t <= now then
            local ds = ns.logStats(db.log, t, t + DAY)
            for _, task in ipairs(ns.dailyTasks(ns.dayKey(t))) do if task.done(ds) then tasks = tasks + 1 end end
        end
    end
    local thanked = 0
    for _, n in pairs((db.thanked or {})[ns.weekKey(now)] or {}) do thanked = thanked + n end
    local status = ns.dailyStatus(db, now)
    return {kills = s.kills, battlegrounds = s.battlegrounds, wins = s.wins, bosses = s.bosses, groupRuns = s.groupRuns,
        tasks = tasks, thanked = thanked, streak = status.streak}
end

-- ranked: whether this member chose to appear on the Leaderboard. Everyone's numbers count toward the
-- guild goal; only those who chose to appear are ranked.
function ns.buildWeekStats(me, stats, now, ranked)
    local parts = {}
    for _, b in ipairs(ns.BOARD) do parts[#parts+1] = ('"%s":%d'):format(b.key, stats[b.key] or 0) end
    parts[#parts+1] = ('"wins":%d,"streak":%d,"ranked":%s'):format(stats.wins or 0, stats.streak or 0, ranked and "true" or "false")
    return '{"schema":"udl.week-stats","version":1,"character":' .. ns.quote(me) .. ',"week":' .. ns.quote(ns.weekKey(now))
        .. ',"stats":{' .. table.concat(parts, ",") .. '},"at":' .. ns.quote(ns.timestamp(now)) .. "}"
end

function ns.buildGoal(me, kind, target, now)
    return '{"schema":"udl.guild-goal","version":1,"week":' .. ns.quote(ns.weekKey(now)) .. ',"kind":' .. ns.quote(kind)
        .. ',"target":' .. math.floor(target) .. ',"setBy":' .. ns.quote(me) .. "}"
end

function ns.buildThanks(me, to, reason, now)
    return '{"schema":"udl.thanks","version":1,"from":' .. ns.quote(me) .. ',"to":' .. ns.quote(to)
        .. ',"reason":' .. ns.quote(reason or "") .. ',"week":' .. ns.quote(ns.weekKey(now)) .. ',"at":' .. ns.quote(ns.timestamp(now)) .. "}"
end

local function goalKind(key)
    for _, g in ipairs(ns.GOAL_KINDS) do if g.key == key then return g end end
end

-- Shared summaries, goals and thanks from other members.
function ns.receiveSocial(db, json, record, sender, me, roster)
    local member = roster[sender]
    if not member then return nil, "not a guild member" end
    db.board = type(db.board) == "table" and db.board or {}
    if record.schema == "udl.week-stats" then
        if not ns.sameName(record.character, sender) then return nil, "a member shares only their own numbers" end
        if type(record.week) ~= "string" or type(record.stats) ~= "table" then return nil, "invalid summary" end
        local stats = {}
        for _, b in ipairs(ns.BOARD) do stats[b.key] = math.max(0, math.min(100000, math.floor(tonumber(record.stats[b.key]) or 0))) end
        stats.wins = math.max(0, math.floor(tonumber(record.stats.wins) or 0))
        stats.streak = math.max(0, math.floor(tonumber(record.stats.streak) or 0))
        stats.ranked = record.stats.ranked == true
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
        if not goalKind(record.kind) or target < 1 or target > 1000000 or type(record.week) ~= "string" then return nil, "invalid goal" end
        db.goals = type(db.goals) == "table" and db.goals or {}
        db.goals[record.week] = {kind = record.kind, target = target, setBy = sender}
        return "guild-goal", record.week
    elseif record.schema == "udl.thanks" then
        if not ns.sameName(record.from, sender) then return nil, "thanks come from the sender" end
        if not ns.sameName(record.to, me) then return nil, "not for this character" end
        if ns.sameName(record.from, me) then return nil, "no thanking yourself" end
        local week = type(record.week) == "string" and record.week or "?"
        db.thanked = type(db.thanked) == "table" and db.thanked or {}
        db.thanked[week] = db.thanked[week] or {}
        local from = ns.shortName(sender)
        db.thanked[week][from] = math.min(3, (db.thanked[week][from] or 0) + 1)   -- at most three a week from one member
        db.thanksLog = db.thanksLog or {}
        table.insert(db.thanksLog, 1, {from = from, reason = tostring(record.reason or ""):sub(1, 120), at = record.at})
        while #db.thanksLog > 50 do table.remove(db.thanksLog) end
        db.thanksTotal = (db.thanksTotal or 0) + 1
        return "thanks", from
    end
    return nil, "unknown"
end

-- The week's board: for each category the top five and this character's place; and the guild goal.
function ns.leaderboard(db, me, myStats, now, iAmRanked)
    local week = ns.weekKey(now)
    local rows = {}
    for name, stats in pairs((db.board or {})[week] or {}) do rows[name] = stats end
    myStats.ranked = iAmRanked and true or false
    rows[ns.shortName(me)] = myStats
    local out = {week = week, categories = {}}
    for _, b in ipairs(ns.BOARD) do
        local list = {}
        for name, stats in pairs(rows) do
            if stats.ranked and (stats[b.key] or 0) > 0 then list[#list+1] = {name = name, value = stats[b.key]} end
        end
        table.sort(list, function(x, y) if x.value ~= y.value then return x.value > y.value end return x.name < y.name end)
        local mine
        for i, r in ipairs(list) do if ns.sameName(r.name, me) then mine = i end end
        local top = {}
        for i = 1, math.min(5, #list) do top[i] = list[i] end
        out.categories[#out.categories+1] = {key = b.key, name = b.name, top = top, mine = mine, count = #list,
            myValue = myStats[b.key] or 0}
    end
    local goal = (db.goals or {})[week]
    local kind = goalKind(goal and goal.kind or "kills")
    local target = goal and goal.target or kind.default
    local total = 0
    for _, stats in pairs(rows) do total = total + (stats[kind.key] or 0) end
    out.goal = {kind = kind.key, name = kind.name, target = target, total = total, setBy = goal and goal.setBy}
    return out
end

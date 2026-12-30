local _, ns = ...

-- Between pulls (0.185.0): Hold the pull, Getting closer and the Wipe breather. All three need something from the game inside
-- a dungeon or raid: a group message that arrives, or the start and end of a boss fight. The game tests below ask for both,
-- and a member is told in plain words when one cannot work. Built on GameTest.lua, Group.lua and RaidReady.lua.
local plain = ns.plainName

ns.HOLD_SECONDS = 120          -- a hold clears by itself
ns.HOLD_ECHO = 4               -- seconds the group has to hand your own hold back
ns.PULL_LEAST = 10             -- a shorter fight is a reset, not a pull
ns.BREATHS = {{name = "Keep going", said = "Keep going"}, {name = "Change plan", said = "Change the plan"}, {name = "Another boss", said = "Another boss"}, {name = "Stop", said = "Stop for tonight"}}
ns.HOLD_WHO = {{key = "tank", name = "When I tank"}, {key = "always", name = "Always"}}
ns.PULL_WAYS = {{key = "auto", name = "Automatic"}, {key = "target", name = "By my target"}}

-- Two more game tests. Both count by themselves; /bl gametest pulls runs the message ones for you.
for _, t in ipairs({
    {key = "bosstalk", name = "Group messages in a boss fight", how = "In a dungeon group, type /bl gametest pulls, then fight a boss", no = "A hold waits until the fight is over"},
    {key = "bossevents", name = "Boss fights starting and ending", how = "Fight any dungeon or raid boss", no = "Pulls are counted while you target the boss"},
}) do ns.GAME_TESTS[#ns.GAME_TESTS+1] = t; ns.GAME_TEST_BY[t.key] = t end
-- What each of the three can do here, in one plain line. true, false or nil: works, blocked, not known yet.
function ns.pullsAnswers(db)
    local talk, boss, count = ns.gameTestAnswer(db, "group"), ns.gameTestAnswer(db, "bosstalk"), ns.gameTestAnswer(db, "bossevents")
    return {
        {name = "Hold the pull", ok = talk, line = talk == false and "group messages do not arrive in here. Say hold by voice"
            or talk and (boss == false and "works between pulls, not in a boss fight" or "works") or "not tried. In a dungeon group, type /bl gametest pulls"},
        {name = "Getting closer", ok = count, line = count == false and "the game does not say when a boss fight starts. Pulls count while you target the boss"
            or count and "works" or "not tried. It counts from your next boss"},
        {name = "Wipe breather", ok = talk, line = talk == false and "votes do not arrive in here. You still see your own pulls"
            or talk and "works" or "not tried. In a dungeon group, type /bl gametest pulls"},
    }
end

-- Hold the pull. "O:when:1" asks to hold, "O:when:0" lets go. ----------------------------------------------------------------
function ns.holdText(on, at) return ("O:%d:%d"):format(at, on and 1 or 0) end
function ns.holdRead(text)
    local at, on = tostring(text):match("^O:(%d+):([01])$")
    return at and {at = tonumber(at), on = on == "1"} or nil
end
-- holds: {[name] = {name, at}}. One member's hold, and a late one is no longer true.
-- Ready clears the visible hold, but an earlier message may still arrive.
-- Remember releases only for this group and only within the delivery window.
local released = setmetatable({}, {__mode = "k"})
function ns.holdTake(holds, name, rec, now)
    if math.abs(now - rec.at) > ns.CALL_LATE then return nil end
    local key = ns.lowName(name)
    local old = holds[key]
    local ready = released[holds]
    if old and old.at > rec.at or ready and ready[key] and ready[key] > rec.at then return nil end
    if not rec.on then
        if not ready then ready = {}; released[holds] = ready end
        for k, at in pairs(ready) do if now - at > ns.CALL_LATE then ready[k] = nil end end
        ready[key] = rec.at
    end
    holds[key] = rec.on and {name = ns.shortName(name), at = rec.at} or nil
    return rec.on and "hold" or "go"
end
-- Who holds now, the first who asked on top, and the seconds left on the longest.
function ns.holdNow(holds, now)
    local out, left = {}, 0
    for k, h in pairs(holds or {}) do
        local rest = h.at + ns.HOLD_SECONDS - now
        if rest <= 0 then holds[k] = nil else out[#out+1] = h; left = math.max(left, rest) end
    end
    table.sort(out, function(a, b) if a.at ~= b.at then return a.at < b.at end return a.name < b.name end)
    for i, h in ipairs(out) do out[i] = h.name end
    return out, left
end

-- Getting closer. One run's pulls on each boss, and this character's longest on it. Never the boss's health. ------------------
function ns.pullClock(secs) return ("%d:%02d"):format(math.floor(secs / 60), math.floor(secs % 60)) end
function ns.pullsHere(db, run)
    local x = ns.pvePart(db, "closer")
    if run and (x.run ~= run.start or x.place ~= run.place) then
        -- 0.228.0: the same run, left and entered again, keeps its pulls and wipes.
        if x.place == run.place and x.list and ns.runContinues and ns.runContinues(db, run.place, run.start, run.bosses) then x.run = run.start
        else for k in pairs(x) do x[k] = nil end x.run, x.place, x.list = run.start, run.place, {} end
    end
    x.list = x.list or {}
    return x.list
end
-- All nights together: {n = pulls, best = longest in seconds, first = pulls up to the first kill}.
function ns.pullTotal(db, place, boss) return ns.pvePart(db, "pulltotal")[plain(place) .. "|" .. plain(boss)] end
function ns.pullDone(db, run, boss, secs, won, now)
    if secs < ns.PULL_LEAST or secs > 3600 then return nil end
    local list, all, key = ns.pullsHere(db, run), ns.pvePart(db, "pulltotal"), plain(run.place) .. "|" .. plain(boss)
    local x, t = list[plain(boss)] or {boss = boss, n = 0, wipes = 0}, all[key] or {n = 0, best = 0}
    list[plain(boss)], all[key] = x, t
    x.further = not won and t.n > 0 and secs > t.best or nil
    x.n, x.last, x.at, x.won = x.n + 1, secs, now, won or nil
    x.wipes = won and 0 or x.wipes + 1
    t.n, t.best, t.boss, t.at = t.n + 1, math.max(t.best, secs), boss, now
    if won and not t.first then t.first = t.n end
    x.best = t.best
    return x
end
-- pull: {boss, at} while you fight. x: the last boss pulled in this run.
function ns.closerLine(db, run, pull, now)
    if pull then
        local x, t = ns.pullsHere(db, run)[plain(pull.boss)], ns.pullTotal(db, run.place, pull.boss)
        local secs = math.max(0, now - pull.at)
        local ahead = t and secs > t.best
        return ("Pull %d on %s: %s%s"):format((x and x.n or 0) + 1, pull.boss, ns.pullClock(secs), t and (ahead and ", the longest yet" or ". Longest " .. ns.pullClock(t.best)) or ""), ahead and "gold" or nil
    end
    local x
    for _, y in pairs(ns.pullsHere(db, run)) do if not x or y.at > x.at then x = y end end
    if not x or x.won then return nil end
    return ("%s: %s, last %s, %s"):format(x.boss, ns.plural(x.n, "pull"), ns.pullClock(x.last), x.further and "the longest yet" or "longest " .. ns.pullClock(x.best)), x.further and "gold" or nil
end

-- The Wipe breather. One private vote after so many wipes on one boss, in the box of What went wrong. "W:number:answer" -------
ns.addPveSet({key = "breatherwipes", name = "Wipe breather: wipes", line = "Wipes on one boss before the group is asked what now", choices = {3, 4, 5, 6, 8, 10}, default = 5, feature = "breather"})
function ns.breathDue(db, x) local n = ns.pveNum(db, "breatherwipes"); return x ~= nil and not x.won and x.wipes >= n and x.wipes % n == 0 end
function ns.breathText(token, answer) return ("W:%d:%d"):format(token, answer) end
function ns.breathRead(text)
    local token, value = tostring(text):match("^W:(%d+):(%d)$")
    value = tonumber(value)
    return value and ns.BREATHS[value] and {token = tonumber(token), value = value} or nil
end
function ns.breathTop(votes)
    local top, why, n = ns.wipeTop(votes, ns.BREATHS)
    return top and top.said, why, n
end
function ns.breathLine(votes)
    local top, why, n = ns.breathTop(votes)
    if top then return "What now: " .. top end
    if why == "split" then return "What now: the votes are split" end
    return ("What now: %d of %d votes"):format(n, ns.WIPE_VOTES)
end

ns.PRACTICE_HOLD = {"heal", "go", "tank", "clear", "inside"}
ns.PRACTICE_BREATHER = {"pull", "wipe", "further", "vote", "kill"}

ns.addFeature({key = "holdpull", name = "Hold the pull", line = "One key for healers shows HOLD large to the tank, 2 minutes at most", group = "PvE", head = "Raid night"})
ns.addFeature({key = "breather", name = "Wipe breather", line = "Your pulls on a boss and the longest one. After many wipes, a private vote", group = "PvE", head = "Raid night"})
ns.addAlert({key = "hold", name = "Hold the pull: HOLD on the tank's screen", feature = "holdpull", group = "PvE", sound = "horn", cooldown = 0, banner = false})
ns.addAlert({key = "breather", name = "What now: the vote after many wipes, and its answer", feature = "breather", group = "PvE", sound = "rush", cooldown = 0})

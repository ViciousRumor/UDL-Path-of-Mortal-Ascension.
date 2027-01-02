-- Regression tests for PvP, Souls, Myrkul, Missions, Oracle, and Daily task edge cases.
-- Synthetic guild data only. Plain ASCII only.

local h = assert(io.open("tests/addon/panel.lua", "rb"))
local source = h:read("*a"):gsub("\r\n", "\n")
h:close()
local cut = assert(source:find("local vigil, morth, rumor = newClient", 1, true))
local newClient = assert(loadstring(source:sub(1, cut - 1) .. "return newClient"))()

local failures = {}
local passed = 0

local function check(ok, msg)
    if not ok then error(tostring(msg or "check failed"), 2) end
end

local function runCheck(name, fn)
    local ok, err = pcall(fn)
    if ok then
        passed = passed + 1
        io.write(string.format("%-58s PASS\n", name))
    else
        failures[#failures + 1] = name .. ": " .. tostring(err)
        io.write(string.format("%-58s FAIL: %s\n", name, tostring(err)))
    end
end

local function makeClient(who)
    local c = newClient(who or "Vigil")
    local ns, env = c.ns, c.env
    local pe = ns.panelEnv
    local G = ns.panel
    local db = pe.db
    local clock = 1800000000
    env.time = function() return clock end
    env.GetTime = function() return clock end
    env.GetServerTime = function() return clock end
    G.serverNow = function() return clock end
    G.realmNow = function() return ns.timestamp(clock):sub(1, 16) end
    G.today = function() return ns.timestamp(clock):sub(1, 10) end
    if pe.startObserver then pe.startObserver() end
    local function setClock(t) clock = t end
    local function advance(dt) clock = clock + dt end
    local function getClock() return clock end
    return {c = c, ns = ns, env = env, pe = pe, G = G, db = db, setClock = setClock, advance = advance, getClock = getClock}
end

local function utcEpoch(y, m, d, H, M, S)
    local yr = y - (m <= 2 and 1 or 0)
    local era = math.floor(yr / 400)
    local yoe = yr - era * 400
    local doy = math.floor((153 * (m + (m > 2 and -3 or 9)) + 2) / 5) + d - 1
    local doe = yoe * 365 + math.floor(yoe / 4) - math.floor(yoe / 100) + doy
    local days = era * 146097 + doe - 719468
    return days * 86400 + H * 3600 + M * 60 + (S or 0)
end

-- 1. Bloodrush elapsed time guard against backward PC clock corrections
runCheck("bloodrush_negative_elapsed_guard", function()
    local ctx = makeClient("Vigil")
    local ns, db = ctx.ns, ctx.db
    local s = ns.souls(db)
    local srv = 1765400000

    local n1 = ns.rushKill(s, srv + 3600)
    check(n1 == 1, "first kill starts Bloodrush at 1")

    -- Clock jumps backward by 3000s (e.g. PC clock correction)
    local left = ns.rushLeft(s, srv + 600)
    check(left == 0, "negative elapsed must yield 0s left, got " .. tostring(left))

    local n2 = ns.rushKill(s, srv + 600)
    check(n2 == 1, "kill after backward clock correction must reset Bloodrush to 1, got " .. tostring(n2))

    -- Normal forward progress within RUSH_WINDOW still climbs and caps at RUSH_WINDOW
    check(ns.rushLeft(s, srv + 600) <= ns.RUSH_WINDOW, "rushLeft must never exceed RUSH_WINDOW")
    check(ns.rushLeft(s, srv + 620) == ns.RUSH_WINDOW - 20, "normal elapsed should drain linearly")
    local n3, name3 = ns.rushKill(s, srv + 620)
    check(n3 == 2 and name3 == "Double", "kill within 60s forward must climb to Double, got " .. tostring(n3))
end)

-- 2. After the fight: 30-min rematch stays distinct while single-query window stays deduplicated
runCheck("after_fight_rematch_30min_distinct", function()
    local ctx = makeClient("Alden")
    local ns, db, roster = ctx.ns, ctx.db, ctx.pe.roster
    roster.Bram = {rank = "Squire", class = "WARRIOR", online = true}
    roster.Alden = {rank = "Knight", class = "MAGE", online = true}
    local t0 = 1800000000
    ctx.setClock(t0 + 2000)

    local j1 = ns.toJson({schema = "udl.after", version = 1, by = "Bram", at = t0 + 10,
        pid = "Player-1-BRAM", place = "Warsong Gulch", ended = t0, well = 1, wrong = 1})
    local j2 = ns.toJson({schema = "udl.after", version = 1, by = "Bram", at = t0 + 1810,
        pid = "Player-1-BRAM", place = "Warsong Gulch", ended = t0 + 1800, well = 2, wrong = 3})

    check(ns.receive(db, j1, "Bram", "Alden", roster) == "pve", "first match vote accepted")
    check(ns.receive(db, j2, "Bram", "Alden", roster) == "pve", "second match vote 30m later accepted")

    local m1 = ns.afterTally(db, "Warsong Gulch", t0)
    local m2 = ns.afterTally(db, "Warsong Gulch", t0 + 1800)
    local wk = ns.afterWeek(db, t0 + 2000, 7)
    check(m1.n == 1 and m1.well[1] == 1, "first match vote must remain intact, got n=" .. tostring(m1.n))
    check(m2.n == 1 and m2.well[2] == 1, "second match vote must count in its own bucket, got n=" .. tostring(m2.n))
    check(wk.n == 2, "weekly total must include both matches, got n=" .. tostring(wk.n))

    -- T-1200 and T+1200 around query T still reports n=1 for single-fight tally
    local db2 = {}
    local T = 1798761600
    ctx.setClock(T + 2000)
    local jA = ns.toJson({schema = "udl.after", version = 1, by = "Bram", at = T - 1190,
        pid = "n:bram", place = "Arathi Basin", ended = T - 1200, well = 1, wrong = 2})
    local jB = ns.toJson({schema = "udl.after", version = 1, by = "Bram", at = T + 1210,
        pid = "n:bram", place = "Arathi Basin", ended = T + 1200, well = 2, wrong = 3})
    ns.receive(db2, jA, "Bram", "Alden", roster)
    ns.receive(db2, jB, "Bram", "Alden", roster)
    check(ns.afterTally(db2, "Arathi Basin", T).n == 1, "single-query tally around T must stay 1")
end)

-- 3. Five-enemy seen Whisper deduplicates repeated sightings of the same enemy
runCheck("whispers_seen_dedups_enemy_names", function()
    local ctx = makeClient("Vigil")
    local ns, G, db = ctx.ns, ctx.G, ctx.db
    ns.setFeature(db.ui, "whispers", true)
    db.ui.intelOff = nil

    local now = ctx.getClock()
    ns.whisperDeal(db, G.localDay(now), now, function() return 1 end, G.dayStart(now))
    local w = ns.whispers(db)
    w.list[1] = {slot = "easy", on = "seen", need = 5, have = 0, text = "Lay eyes on 5 enemies. I want their names."}

    local beforeSouls = ns.souls(db).held
    for i = 1, 5 do
        ctx.env.game.target = (i % 2 == 0) and "Hawthorn-Forever" or "Hawthorn"
        G.intelScan()
        ctx.advance(ns.INTEL_EXPIRE + 5)
        ctx.env.game.target = nil
        G.intelScan()
    end
    check(w.list[1].have == 1 and not w.list[1].done,
        "seeing the same enemy 5 times must count as 1, got have=" .. tostring(w.list[1].have))
    check(ns.souls(db).held == beforeSouls, "no Souls paid before 5 distinct enemies are seen")

    for _, foe in ipairs({"Briar", "Thorn", "Nettle", "Bramble"}) do
        ctx.env.game.target = foe
        G.intelScan()
        ctx.advance(2)
    end
    check(w.list[1].have == 5 and w.list[1].done ~= nil,
        "5 distinct enemies must complete the Whisper, got have=" .. tostring(w.list[1].have))
    check(ns.souls(db).held > beforeSouls, "completing with 5 distinct enemies pays Souls")

    -- Empty-info sighting still functions when need == 1
    local w2 = {whispers = {day = 9, streak = 1, lastDone = 9, list = {{slot = "easy", on = "seen", text = "spot"}}}}
    local res = ns.whisperEvent(w2, "seen", {}, now)
    check(#res == 1, "unnamed sighting with need=1 still hits")
end)

-- 4. Omen forecast ignores expired class sightings older than OMEN_WEEKS
runCheck("omen_forecast_ignores_expired_class_sightings", function()
    local ctx = makeClient("Vigil")
    local ns, db = ctx.ns, ctx.db
    local t0 = 1700000000 - (1700000000 % 604800) + 3600
    for i = 1, 40 do
        ns.omenNote(db, {kind = "seen", enemy = "Rogue" .. i, class = "ROGUE", zone = "Tanaris"}, t0)
    end
    local tRecent = t0 + 6 * 604800
    for i = 1, 20 do
        ns.omenNote(db, {kind = "seen", enemy = "Hunter" .. i, class = "HUNTER", zone = "Tanaris"}, tRecent)
    end
    local now = tRecent + 604800

    -- Even before omenTrim runs, omenAt must ignore expired class weeks
    local omBeforeTrim = ns.omenAt(db, "Tanaris", now)
    check(omBeforeTrim.raw == 20 and omBeforeTrim.class == "HUNTER",
        "omenAt must ignore expired class weeks before trim, got " .. tostring(omBeforeTrim.class))

    ns.omenTrim(db, now)
    local om = ns.omenAt(db, "Tanaris", now)
    check(om.raw == 20 and om.class == "HUNTER", "expected HUNTER after trim, got " .. tostring(om.class))
    check((ns.omens(db).classes["Tanaris"].ROGUE or 0) == 0,
        "expired ROGUE count must be removed on trim")
    check(ns.omenText(om, "Thu 1 am"):find("mostly Hunters", 1, true) ~= nil,
        "forecast text must reflect active Hunters, got " .. ns.omenText(om, "Thu 1 am"))
end)

-- 5. Daily group and greet dedup use local midnight so actions after local midnight count
runCheck("observer_local_midnight_group_and_greet", function()
    local realDate = os.date
    local function makeLocalMinus6()
        local ctx = makeClient("Vigil")
        ctx.env.date = function(fmt, t)
            if fmt == "*t" then return realDate("!*t", (t or ctx.env.time()) - 6 * 3600) end
            return realDate(fmt, t)
        end
        ctx.ns.panel.offsetKept = nil
        return ctx
    end

    local probe = makeLocalMinus6()
    local base = utcEpoch(2027, 2, 1, 23, 59) + 6 * 3600
    local function findDay(taskId)
        for d = 1, 60 do
            local t = base + (d - 1) * 86400
            local localDay = realDate("!%Y-%m-%d", (t + 120) - 6 * 3600)
            for _, tk in ipairs(probe.ns.dailyTasks(localDay)) do
                if tk.id == taskId then return t end
            end
        end
    end

    for _, taskId in ipairs({"greet", "group"}) do
        local tBefore = findDay(taskId)
        check(tBefore ~= nil, "found day for " .. taskId)
        local tAfterLocal = tBefore + 120
        local tAfterUtc = tBefore + 19 * 3600
        local ctx = makeLocalMinus6()
        local ns, db = ctx.ns, ctx.db

        ctx.setClock(tBefore - 86400)
        ns.dailyStatus(db, ctx.getClock())

        local function trigger()
            if taskId == "greet" then
                ctx.c.event("CHAT_MSG_GUILD", "hi", "Vigil-Forever")
            else
                ctx.env.game.party = {"Morth"}
                ctx.c.event("GROUP_ROSTER_UPDATE")
            end
        end

        ctx.setClock(tBefore)
        ns.dailyStatus(db, ctx.getClock())
        trigger()

        ctx.setClock(tAfterLocal)
        local stBefore = ns.dailyStatus(db, ctx.getClock())
        check(stBefore.tasks[1].done == false, taskId .. " must start fresh after local midnight")
        local nBefore = #db.log
        trigger()
        check(#db.log > nBefore, taskId .. " after local midnight must log even before UTC midnight")
        check(ns.dailyStatus(db, ctx.getClock()).tasks[1].done == true,
            taskId .. " after local midnight must complete today's task")

        ctx.setClock(tAfterUtc)
        local nBeforeUtc = #db.log
        trigger()
        check(#db.log == nBeforeUtc, taskId .. " later on same local day must not log a duplicate")
    end
end)

-- 6. Log rollover past MAX_ENTRIES does not undo completed daily tasks or weekly count
runCheck("daily_tasks_survive_log_rollover", function()
    local ctx = makeClient("Vigil")
    local ns, G, db = ctx.ns, ctx.G, ctx.db
    local now = ctx.getClock()
    local st0 = ns.dailyStatus(db, now)

    local function completeTask(id)
        if id == "greet" then G.observer.add("greet", "Spoke in guild chat", {})
        elseif id == "group" then G.observer.add("group", "Grouped with Morth", {name = "Morth"})
        elseif id == "grouprun" then
            local e = G.observer.add("instance", "Entered dungeon: Deadmines", {name = "Deadmines", type = "party"})
            e.with = {"Morth", "Vigil"}
        elseif id == "thank" then G.observer.add("thanks", "Thanked Morth", {name = "Morth"})
        elseif id == "kills" then G.observer.add("kills", "Honorable kills: 10 (+10)", {total = 10, gain = 10})
        elseif id == "battleground" then G.observer.add("battleground", "Battleground finished: WSG", {name = "WSG"})
        elseif id == "boss" then G.observer.add("boss", "Boss defeated: VanCleef", {name = "VanCleef"})
        elseif id == "run" then G.observer.add("instance", "Entered dungeon: Deadmines", {name = "Deadmines", type = "party"})
        elseif id == "grow" then G.observer.add("level", "Reached level 2", {level = 2})
        end
    end

    for _, t in ipairs(st0.tasks) do completeTask(t.id) end
    local st1 = ns.dailyStatus(db, now)
    local wk1 = ns.weekStats(db, now, {})
    check(st1.complete == true and st1.streak == 1 and wk1.tasks >= 3, "all 3 tasks initially complete")

    for i = 1, 3005 do
        G.observer.add("zone", "Entered zone: Zone" .. i, {name = "Zone" .. i})
    end

    local st2 = ns.dailyStatus(db, now)
    local wk2 = ns.weekStats(db, now, {})
    check(st2.complete == true, "dailyStatus complete must stay true after log rollover")
    check(st2.streak == 1, "dailyStatus streak must stay 1 after log rollover")
    check(wk2.tasks == wk1.tasks, "weekly task count must not drop after log rollover")

    -- Partial completion without opening dailyStatus before rollover also persists
    local ctx2 = makeClient("Morth")
    local ns2, G2, db2 = ctx2.ns, ctx2.G, ctx2.db
    local firstId = ns2.dailyTasks(ns2.dayKey(now))[1].id
    if firstId == "greet" then G2.observer.add("greet", "Spoke in guild chat", {})
    elseif firstId == "group" then G2.observer.add("group", "Grouped with Vigil", {name = "Vigil"})
    elseif firstId == "grouprun" then
        local e = G2.observer.add("instance", "Entered dungeon: Deadmines", {name = "Deadmines", type = "party"})
        e.with = {"Morth", "Vigil"}
    elseif firstId == "thank" then G2.observer.add("thanks", "Thanked Vigil", {name = "Vigil"})
    end
    for i = 1, 3005 do
        G2.observer.add("zone", "Entered zone: Zone" .. i, {name = "Zone" .. i})
    end
    local stPartial = ns2.dailyStatus(db2, now)
    check(stPartial.tasks[1].done == true, "partial daily task must survive rollover even before dailyStatus was read")
end)

-- 7. Entering a raid with guildmates does not complete the dungeon or battleground daily
runCheck("raid_entry_does_not_complete_grouprun_daily", function()
    local ctx = makeClient("Vigil")
    local ns, db = ctx.ns, ctx.db
    local now = ctx.getClock()
    db.log = {
        {t = now - 10, kind = "instance", detail = "Entered raid: Molten Core", data = {name = "Molten Core", type = "raid"}, with = {"Vigil", "Morth"}},
    }
    local s = ns.logStats(db.log, now - 100, now + 100)
    local grouprunDone, runDone
    for _, t in ipairs(ns.DAILY_TASKS) do
        if t.id == "grouprun" then grouprunDone = t.done(s)
        elseif t.id == "run" then runDone = t.done(s) end
    end
    check(s.groupRuns == 1, "leaderboard groupRuns still counts raid entry")
    check(runDone == true, "general run task still counts raid entry")
    check(grouprunDone == false, "grouprun daily must NOT complete on raid entry")

    -- Dungeon and battleground entries with a guildmate still complete grouprun
    db.log = {
        {t = now - 10, kind = "instance", detail = "Entered dungeon: The Deadmines", data = {name = "The Deadmines", type = "party"}, with = {"Vigil", "Morth"}},
    }
    local sDun = ns.logStats(db.log, now - 100, now + 100)
    local dunDone
    for _, t in ipairs(ns.DAILY_TASKS) do if t.id == "grouprun" then dunDone = t.done(sDun) end end
    check(dunDone == true, "dungeon entry with guildmate must complete grouprun daily")
end)

-- 8. Match goal allows kills and honor goals to resolve when deaths column is nil
runCheck("match_goal_kills_and_honor_allow_nil_deaths", function()
    local function playGoal(goal, kb, hk, deaths)
        local ctx = makeClient("Vigil")
        local ns, G, db = ctx.ns, ctx.G, ctx.db
        ns.setFeature(db.ui, "matchgoal", true)
        ns.setFeature(db.ui, "handsfree", false)
        for _, k in ipairs({"soulsday", "killsday", "bonusday", "runsday"}) do
            ns.PVE_SET_BY[k].default = ns.PVE_SET_BY[k].real
        end
        G.mgPick(goal)
        ctx.env.game.inInstance, ctx.env.game.kind, ctx.env.game.zone = true, "pvp", "Warsong Gulch"
        G.inCombat = true
        for _ = 1, 65 do
            ctx.advance(1)
            G.mgTick()
        end
        G.inCombat = false
        ctx.env.C_PvP = {
            GetScoreInfo = function(i)
                if i == 1 then
                    return {name = "Vigil", killingBlows = kb, honorableKills = hk, deaths = deaths, honorGained = 100, faction = 0}
                end
            end
        }
        G.matchOver = true
        G.recapDone = nil
        local before = ns.souls(db).held
        G.mgTick()
        ctx.advance(1)
        G.mgTick()
        local g = ns.matchGoal(db)
        local over = g.run and g.run.over
        ctx.env.game.inInstance, ctx.env.game.kind = false, "none"
        G.matchOver = nil
        G.mgTick()
        return over, ns.souls(db).held - before
    end

    local overK, paidK = playGoal("kills", 5, 5, nil)
    check(overK == true and paidK == 3, "kills goal with nil deaths must resolve and pay 3 Souls, got " .. tostring(paidK))

    local overH, paidH = playGoal("honor", nil, 10, nil)
    check(overH == true and paidH == 3, "honor goal with nil deaths must resolve and pay 3 Souls, got " .. tostring(paidH))

    local overD, paidD = playGoal("deaths", 0, 5, nil)
    check(not overD and paidD == 0, "deaths goal must wait when deaths is nil")
end)

-- 9. Trespass clears clock when leaving an enemy town alive so dying outside does not close it
runCheck("trespass_clear_clock_on_leaving_town_alive", function()
    local ctx = makeClient("Vigil")
    local ns, G, db = ctx.ns, ctx.G, ctx.db
    ns.setFeature(db.ui, "trespass", true)
    ctx.env.game.inInstance, ctx.env.game.kind = false, "none"
    ctx.env.game.pvp = true
    local dead = false
    ctx.env.UnitIsDeadOrGhost = function(u) return u == "player" and dead end

    local step = 0
    local function tick2s()
        ctx.advance(2)
        step = step + 1
        ctx.env.game.pos = {x = 0.5 + (step % 2) * 0.005, y = 0.5}
        G.tpTick()
    end

    ctx.env.game.zone = "Stormwind City"
    for _ = 1, 10 do tick2s() end
    check(ns.trespass(db, G.serverNow()).clock ~= nil, "clock active inside enemy town")

    ctx.env.game.zone = "Elwynn Forest"
    for _ = 1, 5 do tick2s() end
    local tOut = ns.trespass(db, G.serverNow())
    local row1 = G.tpRows()[1]
    local rowText = type(row1) == "table" and row1[1] or tostring(row1)
    check(tOut.clock == nil, "clock must clear when leaving enemy town alive")
    check(not rowText:find("In Stormwind City", 1, true), "rows must not show In Stormwind City outside town")

    dead = true
    tick2s()
    check(tOut.fell["Stormwind City"] == nil, "dying outside within 30s must NOT close Stormwind City")

    -- Dying inside an enemy town still closes that town
    dead = false
    ctx.env.game.zone = "Ironforge"
    for _ = 1, 5 do tick2s() end
    dead = true
    tick2s()
    check(ns.trespass(db, G.serverNow()).fell["Ironforge"] == true, "dying inside enemy town still closes it")
end)

-- 10. Oracle line after deadline does not promise an answer in 1 min
runCheck("oracle_closed_message_after_deadline", function()
    local ctx = makeClient("Vigil")
    local ns, G, db, roster = ctx.ns, ctx.G, ctx.db, ctx.pe.roster
    roster.Rumor = {rank = "Inner Council", class = "WARLOCK", online = true}
    local now = G.serverNow()
    local pJson = ns.buildGame("Rumor", "prophecy", {id = "Rumor-" .. now, type = "ask", subject = "Will we win?", closes = now + 7200}, now)
    local rec = ns.decode(pJson)
    ns.receiveGame(db, rec, "Rumor", roster, now, "Vigil")
    local p = ns.games(db).oracle[rec.id]

    local atClose = ns.oracleLine(p, p.closes)
    local dayLater = ns.oracleLine(p, p.closes + 86400)
    check(not atClose:find("Answer in 1 min", 1, true), "at close must not say Answer in 1 min: " .. atClose)
    check(not dayLater:find("Answer in 1 min", 1, true), "day after close must not say Answer in 1 min: " .. dayLater)
    local lowerDay = dayLater:lower()
    check(lowerDay:find("closed", 1, true) and lowerDay:find("awaiting answer", 1, true),
        "overdue line must indicate closed and awaiting answer: " .. dayLater)
end)

io.write(string.format("\nSummary: %d passed, %d failed\n", passed, #failures))
if #failures > 0 then os.exit(1) end

-- Regression audit for capped and paused Soul rewards.
-- Every case tests a reward meeting daily/weekly Soul caps or Souls switched off.

local h = assert(io.open("tests/addon/panel.lua", "rb"))
local source = h:read("*a"):gsub("\r\n", "\n")
h:close()
local cut = assert(source:find("local vigil, morth, rumor = newClient", 1, true))
local newClient = assert(loadstring(source:sub(1, cut - 1) .. "return newClient"))()

local failures = {}
local passed = 0

local function check(ok, msg)
    if not ok then error(msg, 2) end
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

local function withDayCap(env, dayCap, weekCap, runsCap, fn)
    local ns = env.ns
    local db = env.env.UDLBlackLedgerCharDB
    local G = env.ns.panelEnv.G
    local s = ns.souls(db)
    local keep = {
        soulsday = ns.PVE_SET_BY.soulsday.default,
        soulsweek = ns.PVE_SET_BY.soulsweek.default,
        runsday = ns.PVE_SET_BY.runsday.default,
        room = s.room, owed = s.owed, times = s.times, log = s.log,
        held = s.held, earned = s.earned,
        soulsOff = db.ui.soulsOff,
        pvePaid = db.pve and db.pve.paid,
    }
    ns.PVE_SET_BY.soulsday.default = dayCap
    ns.PVE_SET_BY.soulsweek.default = weekCap or 0
    ns.PVE_SET_BY.runsday.default = runsCap or 0
    if db.pve and db.pve.set then
        db.pve.set.soulsday, db.pve.set.soulsweek, db.pve.set.runsday = nil, nil, nil
    end
    s.room, s.owed, s.times, s.log = nil, nil, nil, {}
    db.ui.soulsOff = nil
    local ok, err = pcall(fn, ns, G, db, s)
    ns.PVE_SET_BY.soulsday.default = keep.soulsday
    ns.PVE_SET_BY.soulsweek.default = keep.soulsweek
    ns.PVE_SET_BY.runsday.default = keep.runsday
    s.room, s.owed, s.times, s.log = keep.room, keep.owed, keep.times, keep.log
    s.held, s.earned = keep.held, keep.earned
    db.ui.soulsOff = keep.soulsOff
    if db.pve then db.pve.paid = keep.pvePaid end
    if not ok then error(err, 0) end
end

local panel = newClient("Rumor")

-- 1. Rested Souls does not consume r.got when daily/weekly cap blocks bonus Souls
runCheck("rested_souls_keeps_quota_when_cap_blocks", function()
    withDayCap(panel, 10, 0, 0, function(ns, G, db, s)
        local now = G.serverNow()
        local r = ns.rested(db)
        r.from, r.till, r.got, r.last = now - 10, now + 3600, 0, nil
        ns.setFeature(db.ui, "restedsouls", true)
        -- Fill 9 of 10 daily cap, then earn 5 (only 1 fits; rested bonus gets 0 room)
        ns.unrested(G.addSouls, 9)
        local got = G.addSouls(5)
        check(got == 1, "1 base Soul fit before cap")
        check((r.got or 0) == 0, "rested r.got must stay 0 when 0 rested Souls fit, got " .. tostring(r.got))
        -- Next day: rested bonus still pays cleanly and only consumes actual credited Souls
        s.room.day = "2000-01-01"
        r.last = nil
        local before = s.held
        G.addSouls(2)
        check(s.held == before + 3 and r.got == 1, "next day rested bonus pays 1 and sets r.got=1")
    end)
end)

-- 2. Zone Trophy: full day, partial day, reload survival, and Souls off
runCheck("zone_trophy_full_partial_reload_and_off", function()
    withDayCap(panel, 10, 0, 0, function(ns, G, db, s)
        ns.setFeature(db.ui, "chartworld", true)
        local map = "9901"
        ns.pvePart(db, "rarelist")[map] = {at = G.serverNow() - 100, names = {"RareAlpha"}}
        ns.pvePart(db, "rarekills")[map] = {rarealpha = G.serverNow() - 50}
        ns.pvePart(db, "trophies")[map] = nil
        -- Souls off: trophy still records while Souls wait in owed
        db.ui.soulsOff = true
        G.ztCheck(map)
        check(ns.pvePart(db, "trophies")[map] ~= nil and ns.soulsOwed(s) == ns.pveNum(db, "trophySouls"),
            "trophy records while Souls are off and queues its Souls")
        s.owed = nil
        ns.pvePart(db, "trophies")[map] = nil
        -- Souls on, partial room (4 of 10 trophy Souls fit)
        db.ui.soulsOff = nil
        ns.unrested(G.addSouls, 6)
        local before = s.held
        G.ztCheck(map)
        check(s.held == before + 4, "partial room pays 4 immediately, got " .. tostring(s.held - before))
        check(ns.soulsOwed(s) == 6, "remaining 6 Souls must stay open in owed, got " .. tostring(ns.soulsOwed(s)))
        -- Survives reload (mendSaved)
        ns.mendSaved(db)
        check(ns.soulsOwed(s) == 6, "owed trophy Souls must survive mendSaved")
        -- Next day with only 3 room -> partial settle pays 3, keeps 3 open
        s.room.day = "2000-01-01"
        ns.unrested(G.addSouls, 7)
        local paid1 = G.soulsSettle()
        check(paid1 == 3 and ns.soulsOwed(s) == 3, "partial settle pays 3 and keeps 3 open: " .. tostring(paid1) .. "/" .. tostring(ns.soulsOwed(s)))
        -- Following day -> pays final 3 once only
        s.room.day = "2000-01-01"
        local paid2 = G.soulsSettle()
        check(paid2 == 3 and ns.soulsOwed(s) == 0 and G.soulsSettle() == 0, "final settle pays 3 once only")
    end)
end)

-- 3. PvE features: daily/weekly cap queues shortfall, Souls off does not burn quota
runCheck("pve_features_queue_under_cap_and_preserve_when_off", function()
    withDayCap(panel, 10, 0, 10, function(ns, G, db, s)
        local now = G.serverNow()
        ns.setFeature(db.ui, "zoneweek", true)
        ns.setFeature(db.ui, "guildcamp", true)
        ns.setFeature(db.ui, "reaping", true)
        ns.setFeature(db.ui, "helping", true)
        ns.setFeature(db.ui, "learnrun", true)
        ns.setFeature(db.ui, "bossquiz", true)
        ns.setFeature(db.ui, "firstrun", true)
        -- (a) Bone Deck: Souls off queues the reward in s.owed; full cap also queues
        local lvl = G.mdLevel; G.mdLevel = function() return 20 end
        db.ui.soulsOff = true
        G.riteReward({id = "r_off", place = "The Deadmines", cards = {"chain"}, kept = {"chain"}, with = {"Rumor", "Morth"}, bosses = 6, minutes = 30, deaths = 0, souls = 8})
        check(ns.soulsOwed(s) == 8, "Bone Deck must queue 8 Souls while Souls are off, got " .. tostring(ns.soulsOwed(s)))
        s.owed = nil
        db.ui.soulsOff = nil
        ns.unrested(G.addRunSouls, 10) -- fill runs cap
        G.riteReward({id = "r_full", place = "The Deadmines", cards = {"chain"}, kept = {"chain"}, with = {"Rumor", "Morth"}, bosses = 6, minutes = 30, deaths = 0, souls = 8})
        check(ns.soulsOwed(s) == 8, "Bone Deck must queue 8 Souls when cap is full, got " .. tostring(ns.soulsOwed(s)))
        G.mdLevel = lvl
        s.owed = nil

        -- (b) Boss Quiz: Souls off must NOT burn quizday or boss completion; full cap must queue
        ns.pvePart(db, "quiz")[ns.bossKey("Deadmines", "Mr. Smite")] = nil
        ns.pvePart(db, "paid").quiz = nil
        db.ui.soulsOff = true
        G.bbQuizPay("Deadmines", "Mr. Smite", 3, 3)
        check(not ns.quizDone(db, "Deadmines", "Mr. Smite") and ns.pvePaid(db, ns.QUIZ_PAY, now) == 0,
            "Boss Quiz must not use up boss or daily quota while Souls are off")
        db.ui.soulsOff = nil
        G.bbQuizPay("Deadmines", "Mr. Smite", 3, 3)
        check(ns.soulsOwed(s) == ns.pveNum(db, "quizsouls"), "Boss Quiz must queue Souls when cap is full, got " .. tostring(ns.soulsOwed(s)))
        s.owed = nil

        -- (c) Campfire, Zone of the Week, Reaping: full cap must queue shortfall
        ns.pvePart(db, "paid").camp = nil
        G.ldCampPay("Morth")
        check(ns.soulsOwed(s) == ns.pveNum(db, "campSouls"), "Campfire must queue Souls when cap is full, got " .. tostring(ns.soulsOwed(s)))
        s.owed = nil

        ns.pvePart(db, "paid").reaping = nil
        local rb = ns.reaping(db)
        rb.best = 5
        rb.now = {start = now - 100, ends = now + 100, score = 12, n = {quest = 12, kill = 0, rare = 0, boss = 0}, ids = {}}
        G.reapOver(true)
        check(ns.soulsOwed(s) == ns.pveNum(db, "reap-souls"), "Reaping must queue Souls when cap is full, got " .. tostring(ns.soulsOwed(s)))
        s.owed = nil

        -- (d) First Run: Souls off records completion, preserves daily firstrun quota, and queues Souls
        db.firstRuns = {}
        s.times = nil
        local lvlFirst = G.mdLevel; G.mdLevel = function() return 20 end
        db.ui.soulsOff = true
        ns.runs(db).active = {place = "Deadmines", kind = "party", start = now - 500, bosses = {"Edwin VanCleef"}}
        G.gp = {done = {place = "Deadmines", at = now, start = now - 500, began = now - 500, with = {morth = true}}, myFirst = {kind = "here", role = "Damage", place = "Deadmines"}, first = {}}
        G.firstPayAll()
        G.mdLevel = lvlFirst
        check(next(db.firstRuns) ~= nil and ns.soulTimesUsed(s, "firstrun", now) == 0 and ns.soulsOwed(s) == ns.FIRST_SOULS,
            "First Run records progress, preserves daily quota, and queues Souls while Souls are off")
        s.owed = nil
        G.gp = nil; ns.runs(db).active = nil
    end)
end)

-- 4. Draft, Oracle, Phylactery, Whispers, PvP Cards, Past the Cap
runCheck("draft_oracle_phyl_whispers_vows_cap_queue_and_off", function()
    withDayCap(panel, 10, 0, 0, function(ns, G, db, s)
        local now = G.serverNow()
        ns.setFeature(db.ui, "draft", true)
        ns.setFeature(db.ui, "oracle", true)
        ns.setFeature(db.ui, "whispers", true)
        ns.setFeature(db.ui, "pvpcards", true)
        ns.setFeature(db.ui, "pastcap", true)

        -- (a) Draft: Souls off still runs champion mark/alert once and queues Souls; full cap also queues
        local wk = ns.mondayWeek(now) - 1
        local d = ns.draftOf(db, wk)
        d.final = {champion = "Rumor", points = 20}
        d.paid = nil
        db.ui.soulsOff = true
        G.draftPayout(wk)
        check(d.paid == true and ns.soulsOwed(s) == ns.DRAFT_CHAMPION_SOULS,
            "Draft completes once and queues Souls while Souls are off")
        s.owed = nil
        d.paid = nil
        db.ui.soulsOff = nil
        ns.unrested(G.addSouls, 10) -- fill daily cap
        G.draftPayout(wk)
        check(ns.soulsOwed(s) == ns.DRAFT_CHAMPION_SOULS, "Draft must queue champion Souls when cap is full, got " .. tostring(ns.soulsOwed(s)))
        s.owed = nil

        -- (b) Oracle winnings: full cap queues winnings (not stake), unrested
        local p = {id = "p_cap", text = "Test?", result = "yes", stakes = {Rumor = {side = "yes", souls = 10, mult = 150, paid = true}}}
        local before = s.held
        G.onGameHeard("game-seal", {p = p, won = true, staked = 10, souls = 15}, false)
        check(s.held == before + 10, "Oracle stake must return immediately")
        check(ns.soulsOwed(s) == 5, "Oracle profit (5) must queue when cap is full, got " .. tostring(ns.soulsOwed(s)))
        check(s.owed["oracle|p_cap"] and s.owed["oracle|p_cap"].kind == "unrested", "Oracle queued profit must be unrested")
        s.owed = nil

        -- (c) Phylactery bonus: Souls off returns stake and queues bonus; full cap also queues bonus
        local ph = ns.phylactery(db)
        ph.paid = {}
        local acc = {}
        ph.now = {id = "ph_off", stake = 10, state = "done", mates = {morth = "Morth"}, words = {morth = {word = "ok", at = now}}}
        db.ui.soulsOff = true
        local beforeOff = s.held
        ns.phylPay(db, acc, "Rumor", now)
        check(s.held == beforeOff + 10 and ns.soulsOwed(s) == ns.phylBonus(10), "Phylactery with Souls off returns stake and queues bonus")
        s.owed = nil
        ph.paid, ph.paidAt = {}, nil
        acc = {}
        db.ui.soulsOff = nil
        ph.now = {id = "ph_cap", stake = 10, state = "done", mates = {morth = "Morth"}, words = {morth = {word = "ok", at = now}}}
        local beforePh = s.held
        ns.phylPay(db, acc, "Rumor", now)
        check(s.held == beforePh + 10, "Phylactery stake returns immediately")
        check(ns.soulsOwed(s) == ns.phylBonus(10), "Phylactery bonus must queue when cap is full, got " .. tostring(ns.soulsOwed(s)))
        s.owed = nil

        -- (d) Whispers / Seventh Whisper: Souls off completes whisper/streak and queues Souls; full cap also queues
        local w = ns.whispers(db)
        w.day = G.localDay(now)
        w.streak = 6
        w.lastDone = w.day - 1
        w.list = {{slot = "seventh", on = "kill", need = 1, have = 0, text = "Seventh test"}}
        db.ui.soulsOff = true
        G.whisperEvent("kill", {enemy = "Foe", zone = "Ashenvale"})
        check(w.list[1].done ~= nil and ns.soulsOwed(s) >= ns.WHISPER_SOULS.seventh,
            "Whisper completes and queues Souls while Souls are off")
        s.owed = nil
        w.list = {{slot = "seventh", on = "kill", need = 1, have = 0, text = "Seventh test 2"}}
        db.ui.soulsOff = nil
        G.whisperEvent("kill", {enemy = "Foe", zone = "Ashenvale"})
        check(ns.soulsOwed(s) >= ns.WHISPER_SOULS.seventh, "Seventh Whisper must queue when cap is full, got " .. tostring(ns.soulsOwed(s)))
        s.owed = nil

        -- (e) PvP Cards: Souls off queues hand Souls in s.owed; full cap also queues
        local vb = ns.vowBook(db)
        s.times = nil
        local h = ns.vowStart(db, {"above"}, now)
        h.kills, h.souls = 5, 400
        db.ui.soulsOff = true
        G.vwEnd()
        check(ns.soulsOwed(s) == 20, "PvP Cards must queue 20 Souls while Souls are off, got " .. tostring(ns.soulsOwed(s)))
        s.owed = nil
        s.times = nil
        db.ui.soulsOff = nil
        h = ns.vowStart(db, {"above"}, now + 20)
        h.kills, h.souls = 5, 400
        G.vwEnd()
        check(ns.soulsOwed(s) == 20, "PvP Cards must queue 20 Souls when cap is full, got " .. tostring(ns.soulsOwed(s)))
        s.owed = nil

        -- (f) Past the Cap: Souls off runs helper match and queues Souls; full cap also queues
        local cb = ns.capBook(db)
        cb.bonus = nil
        cb.members = {morth = {name = "Morth", at = now, have = 10, cap = 100, ends = now + 3600}}
        G.capSample = db
        G.capPaid = nil; G.capAsked = true
        db.ui.soulsOff = true
        G.capMatch({"Morth"})
        check(ns.soulsOwed(s) == ns.pveNum(db, "capsouls"), "Past the Cap queues Souls while Souls are off")
        s.owed = nil
        cb.bonus = nil
        db.ui.soulsOff = nil
        G.capPaid = nil
        G.capMatch({"Morth"})
        check(ns.soulsOwed(s) == ns.pveNum(db, "capsouls"), "Past the Cap must queue Souls when cap is full, got " .. tostring(ns.soulsOwed(s)))
        G.capSample = nil
        s.owed = nil
    end)
end)

-- 5. Weekly Soul limit blocks payout, keeps reward open, and settles after weekly reset
runCheck("weekly_soul_limit_defers_and_settles_once", function()
    withDayCap(panel, 50, 10, 0, function(ns, G, db, s)
        local now = G.serverNow()
        ns.unrested(G.addSouls, 10) -- weekly limit 10 is now full, daily limit 50 is NOT full
        local wk = ns.mondayWeek(now) - 2
        local d = ns.draftOf(db, wk)
        d.final = {champion = "Rumor", points = 30}
        d.paid = nil
        G.draftPayout(wk)
        check(ns.soulsOwed(s) == ns.DRAFT_CHAMPION_SOULS, "weekly cap must defer Draft payout: " .. tostring(ns.soulsOwed(s)))
        check(G.soulsSettle() == 0, "cannot settle while weekly cap is still full")
        -- Simulate next week (clear weekly log) -> settle pays up to weekly cap (10) and keeps remainder open
        s.log = {}
        local p1 = G.soulsSettle()
        check(p1 == 10 and ns.soulsOwed(s) == ns.DRAFT_CHAMPION_SOULS - 10,
            "weekly cap settles 10 and keeps remainder open: " .. tostring(p1) .. "/" .. tostring(ns.soulsOwed(s)))
        -- Subsequent weeks pay the remaining owed Souls cleanly once only
        local totalPaid = p1
        while ns.soulsOwed(s) > 0 do
            s.log = {}
            local p = G.soulsSettle()
            check(p > 0, "must make progress each week")
            totalPaid = totalPaid + p
        end
        check(totalPaid == ns.DRAFT_CHAMPION_SOULS and ns.soulsOwed(s) == 0 and G.soulsSettle() == 0,
            "remaining owed Souls settle cleanly once only: " .. tostring(totalPaid))
    end)
end)

if #failures > 0 then
    io.write(string.format("\nSouls queue audit FAILED (%d passed, %d failed):\n", passed, #failures))
    for _, f in ipairs(failures) do io.write("  - " .. f .. "\n") end
    os.exit(1)
end
io.write(string.format("\nSouls queue audit passed: %d checks.\n", passed))

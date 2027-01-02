-- Souls payout and cap audit
local _orig_exit = os.exit
local _total_failures = 0
local function _run_section(name, fn)
    local section_failed = false
    os.exit = function(code) if code and code ~= 0 then section_failed = true end end
    local ok, err = pcall(fn)
    os.exit = _orig_exit
    if not ok then
        section_failed = true
        io.write("SECTION ERROR [" .. name .. "]: " .. tostring(err) .. "\n")
    end
    if section_failed then _total_failures = _total_failures + 1 end
end

_run_section("core", function()
-- (B1) Souls payout, cap, quota, and wording verification suite.
-- Run from an addon repo root with Lua 5.1:
--   lua5.1 .../check.lua [--all]

local h = assert(io.open("tests/addon/panel.lua", "rb"), "run from repository root containing tests/addon/panel.lua")
local source = h:read("*a"):gsub("\r\n", "\n")
h:close()
local cut = assert(source:find("local vigil, morth, rumor = newClient", 1, true), "newClient cut point not found")
local newClient = assert(loadstring(source:sub(1, cut - 1) .. "return newClient"))()

local function check(ok, msg)
    if not ok then error(msg or "assertion failed", 2) end
end

local function setPve(ns, db, key, val)
    ns.pvePart(db, "set")[key] = {v = val}
end

local function setupClient(me, myRank, extras, saved)
    local c = newClient(me)
    local pe = c.ns.panelEnv
    if saved then
        c.ns.mendSaved(saved)
        pe.db = saved
        c.env.UDLBlackLedgerDB = saved
    end
    local ro = pe.roster
    for k in pairs(ro) do ro[k] = nil end
    ro[me] = {
        rank = myRank or "Squire",
        seat = (myRank == "Inner Council" and "Officer" or nil),
        online = true,
        full = me .. "-Forever",
        class = "WARRIOR",
        level = 60,
    }
    for name, info in pairs(extras or {}) do ro[name] = info end
    c.env.IsInGuild = function() return true end
    c.env.GetGuildInfo = function(u) if u == "player" then return "Undead Lords" end end
    c.env.game.inInstance, c.env.game.kind, c.env.game.instanceName = false, "none", nil
    c.ns.panel.inCombat = nil
    local ns, G, db, env = c.ns, c.ns.panel, pe.db, c.env
    db.ui = db.ui or {}
    db.ui.soulsOff = false
    setPve(ns, db, "soulsday", 50)
    setPve(ns, db, "soulsweek", 200)
    return c, ns, G, db, env, ro
end

local function makeClock(env, startT)
    local t = startT or 1770000000
    env.time = function() return t end
    env.GetServerTime = function() return t end
    return function(dt) t = t + (dt or 0); return t end
end

local function setDailyCap(ns, db, cap, used, now)
    setPve(ns, db, "soulsday", cap)
    local s = ns.souls(db)
    s.room = {day = ns.dayKey(now), n = {all = used}}
end

local function totalOwed(ns, db)
    return ns.soulsOwed(ns.souls(db)) or 0
end

local tests = {}
local function addCheck(name, fn) tests[#tests + 1] = {name = name, fn = fn} end

-- 1. Escort Duty: full cap, partial cap, Souls off, normal, and reload+settle once via ns.receive.
addCheck("escort_done_cap_partial_off_and_reload_settle", function()
    -- Case A: partial cap (2 room left for 5-Soul escort) -> pays 2, queues 3, settles once after reload.
    do
        local _, ns, G, db, env, ro = setupClient("Vigil", "Squire", {
            Bone = {rank = "Recruit", online = true, full = "Bone-Forever", class = "MAGE", level = 15},
        })
        local step = makeClock(env, 1770000000)
        ns.setFeature(db.ui, "escorts", true)
        setDailyCap(ns, db, 50, 48, step(0))
        local t0 = step(0)
        local eid = ("ES-%s-%d"):format("bone", t0)
        check(ns.receive(db, ns.buildEscort("Bone", "Crossroads", "Orgrimmar", 15, t0), "Bone", "Vigil", ro) ~= nil, "escort ask")
        check(ns.receive(db, ns.buildEscortMove("Vigil", eid, "take", {"Vigil"}, 0), "Vigil", "Vigil", ro) ~= nil, "escort take")
        local e = ns.escorts(db)[eid]
        e.taken.Vigil = t0 - 200
        e.zones.Vigil = "Crossroads"
        env.game.party = {"Bone"}
        env.GetZoneText = function() return "Orgrimmar" end
        env.GetRealZoneText = function() return "Orgrimmar" end
        local kind, reason = ns.receive(db, ns.buildEscortMove("Bone", eid, "arrived", {"Vigil"}, 0), "Bone", "Vigil", ro)
        check(kind == "escort-done", "escort-done via ns.receive")
        G.warReceived(kind, reason)
        check(ns.souls(db).held == 2, "partial cap pays 2 now, got " .. ns.souls(db).held)
        check(totalOwed(ns, db) == 3, "partial cap queues 3 owed, got " .. totalOwed(ns, db))

        -- Reload next day and settle once.
        local _, ns2, G2, db2, env2 = setupClient("Vigil", "Squire", nil, db)
        makeClock(env2, t0 + 86400)
        local paid = G2.soulsSettle()
        check(paid == 3 and ns2.souls(db2).held == 5 and totalOwed(ns2, db2) == 0,
            "reload+settle pays 3 once, got paid=" .. tostring(paid) .. " held=" .. ns2.souls(db2).held)
        check(G2.soulsSettle() == 0 and ns2.souls(db2).held == 5, "second settle pays 0")
    end

    -- Case B: Souls off -> queues full 5, settles once when Souls turned back on.
    do
        local _, ns, G, db, env, ro = setupClient("Vigil", "Squire", {
            Bone = {rank = "Recruit", online = true, full = "Bone-Forever", class = "MAGE", level = 15},
        })
        local step = makeClock(env, 1770000000)
        ns.setFeature(db.ui, "escorts", true)
        db.ui.soulsOff = true
        local t0 = step(0)
        local eid = ("ES-%s-%d"):format("bone", t0)
        ns.receive(db, ns.buildEscort("Bone", "Crossroads", "Orgrimmar", 15, t0), "Bone", "Vigil", ro)
        ns.receive(db, ns.buildEscortMove("Vigil", eid, "take", {"Vigil"}, 0), "Vigil", "Vigil", ro)
        local e = ns.escorts(db)[eid]
        e.taken.Vigil = t0 - 200
        e.zones.Vigil = "Crossroads"
        env.game.party = {"Bone"}
        env.GetZoneText = function() return "Orgrimmar" end
        env.GetRealZoneText = function() return "Orgrimmar" end
        local kind, reason = ns.receive(db, ns.buildEscortMove("Bone", eid, "arrived", {"Vigil"}, 0), "Bone", "Vigil", ro)
        G.warReceived(kind, reason)
        check(ns.souls(db).held == 0 and totalOwed(ns, db) == 5, "Souls off queues full 5, got owed=" .. totalOwed(ns, db))
        db.ui.soulsOff = false
        check(G.soulsSettle() == 5 and ns.souls(db).held == 5 and totalOwed(ns, db) == 0, "turning Souls back on settles 5")
    end
end)

-- 2. Last Word payout: partial cap, full cap, Souls off, reload+settle once via ns.receive.
addCheck("last_word_payout_cap_partial_off_and_reload_settle", function()
    -- Case A: partial cap (5 room left for 20 stake) -> pays 5, queues 15 unrested, settles once after reload.
    do
        local _, ns, G, db, env, ro = setupClient("Morth", "Knight", {
            Vigil = {rank = "Squire", online = true, full = "Vigil-Forever", class = "MAGE", level = 60},
        })
        local step = makeClock(env, 1770000000)
        ns.setFeature(db.ui, "lastword", true)
        setDailyCap(ns, db, 50, 45, step(0))
        local id = "Vigil-" .. step(0)
        check(ns.receive(db, ns.buildLastWord("stake", "Vigil", {id = id, enemy = "FoeTarget", stake = 20}, step(0)), "Vigil", "Morth", ro) ~= nil, "lw stake")
        check(ns.receive(db, ns.buildLastWord("claim", "Morth", {id = id}, step(1)), "Morth", "Morth", ro) ~= nil, "lw claim")
        ns.lastWords(db).all[id].payAt = step(0)
        G.lwPayDue()
        check(ns.souls(db).held == 5 and totalOwed(ns, db) == 15,
            "partial-cap Last Word must pay 5 and queue 15, got held=" .. ns.souls(db).held .. " owed=" .. totalOwed(ns, db))

        local _, ns2, G2, db2, env2 = setupClient("Morth", "Knight", nil, db)
        makeClock(env2, step(0) + 86400)
        check(G2.soulsSettle() == 15 and ns2.souls(db2).held == 20 and totalOwed(ns2, db2) == 0, "reload+settle pays 15 once")
    end

    -- Case B: Souls turned off between claim and payAt -> queues full 20, settles when Souls back on.
    do
        local _, ns, G, db, env, ro = setupClient("Morth", "Knight", {
            Vigil = {rank = "Squire", online = true, full = "Vigil-Forever", class = "MAGE", level = 60},
        })
        local step = makeClock(env, 1770000000)
        ns.setFeature(db.ui, "lastword", true)
        local id = "Vigil-" .. step(0)
        ns.receive(db, ns.buildLastWord("stake", "Vigil", {id = id, enemy = "FoeTarget", stake = 20}, step(0)), "Vigil", "Morth", ro)
        ns.receive(db, ns.buildLastWord("claim", "Morth", {id = id}, step(1)), "Morth", "Morth", ro)
        ns.lastWords(db).all[id].payAt = step(0)
        db.ui.soulsOff = true
        G.lwPayDue()
        check(ns.souls(db).held == 0 and totalOwed(ns, db) == 20, "Souls-off Last Word queues 20, got " .. totalOwed(ns, db))
        db.ui.soulsOff = false
        check(G.soulsSettle() == 20 and ns.souls(db).held == 20, "Souls back on settles 20")
    end
end)

-- 3. Crown glory does not burn crownday quota when daily/weekly Soul cap is full, and pays normally when room exists.
addCheck("crown_glory_quota_at_full_cap_and_normal", function()
    local _, ns, G, db, env = setupClient("Vigil", "Squire")
    local step = makeClock(env, 1770000000)
    ns.setFeature(db.ui, "crown", true)
    setPve(ns, db, "crownday", 1)
    setDailyCap(ns, db, 50, 50, step(0))
    local cr = ns.crown(db)
    cr.holder = "Vigil"
    cr.mine.riskAt = step(0) - 65
    G.lastActive = step(0)
    G.crownEnemyAt = step(0)
    env.game.zone = "Hillsbrad Foothills"
    env.UnitIsPVP = function() return true end
    env.IsResting = function() return false end
    env.UnitIsDeadOrGhost = function() return false end
    env.UnitIsAFK = function() return false end
    env.UnitOnTaxi = function() return false end
    env.GetZonePVPInfo = function() return "contested" end
    G.crownTick()
    local used = ns.soulTimesUsed(ns.souls(db), "glory", step(0))
    check(used == 0, "crown glory must not consume crownday quota at full cap, used=" .. tostring(used))

    -- Next day with room: pays CROWN_SOULS and consumes 1 crownday.
    local tNext = step(86400)
    cr.mine.riskAt = tNext - 65
    G.lastActive = tNext
    G.crownEnemyAt = tNext
    G.crownTick()
    check(ns.souls(db).held == ns.CROWN_SOULS, "crown glory pays normally with room, got " .. ns.souls(db).held)
    check(ns.soulTimesUsed(ns.souls(db), "glory", tNext) == 1, "crown glory records 1 crownday when paid")
end)

-- 4. ns.soulRoomUsed matches ns.soulRoom when s.room.day is ahead of today, and handles old 0.285.0 saves.
addCheck("soul_room_used_day_ahead_and_old_save", function()
    local oldSave = {version = "0.285.0", ui = {}, souls = {held = 12, earned = 12, log = {}}}
    local _, ns, G, db, env = setupClient("Vigil", "Squire", nil, oldSave)
    local step = makeClock(env, 1770000000)
    setPve(ns, db, "soulsday", 50)
    check(ns.soulRoomUsed(ns.souls(db), "all", step(0)) == 0, "old save with no s.room returns 0")
    local tomorrow = ns.dayKey(step(0) + 86400)
    ns.souls(db).room = {day = tomorrow, n = {all = 50}}
    local used = ns.soulRoomUsed(ns.souls(db), "all", step(0))
    check(used == 50 and G.soulsFull() == true,
        "soulRoomUsed must return 50 and soulsFull true when room.day is ahead, got used=" .. tostring(used))
end)

-- 5. G.oracleStake reports Souls off instead of balance when Souls are off, and works normally when on.
addCheck("oracle_stake_souls_off_message_and_normal", function()
    local _, ns, G, db, env = setupClient("Vigil", "Squire")
    local step = makeClock(env, 1770000000)
    ns.setFeature(db.ui, "oracle", true)
    ns.souls(db).held = 100
    db.ui.soulsOff = true
    local p = {id = "P1", text = "Test prophecy", type = "custom", at = step(0) - 60, opens = step(0) - 60, closes = step(0) + 3600, stakes = {}}
    local ok, err = pcall(G.oracleStake, p, "yes", 10)
    check(not ok and tostring(err):lower():find("souls are off", 1, true) ~= nil,
        "oracleStake with Souls off must say Souls are off, got: " .. tostring(err))

    db.ui.soulsOff = false
    ns.souls(db).held = 5
    local ok2, err2 = pcall(G.oracleStake, p, "yes", 10)
    check(not ok2 and tostring(err2):find("You need 10 Souls", 1, true) ~= nil,
        "oracleStake with Souls on and low balance still says You need 10 Souls, got: " .. tostring(err2))
end)

-- 6. G.soulsWait says weekly wording when only weekly cap blocks, daily wording when daily cap blocks, empty when Souls off.
addCheck("souls_wait_weekly_vs_daily_and_souls_off", function()
    local _, ns, G, db, env = setupClient("Vigil", "Squire")
    local step = makeClock(env, 1770000000)
    setPve(ns, db, "soulsday", 150)
    setPve(ns, db, "soulsweek", 100)
    local s = ns.souls(db)
    local mon = ns.mondayStart(ns.mondayWeek(step(0)))
    s.room = {day = ns.dayKey(step(0)), n = {all = 30}}
    s.log = {{at = mon + 3600, amount = 70}, {at = step(0) - (step(0) % 3600), amount = 30}}
    local msgW = G.soulsWait("test|weekly", 25, 0, "Weekly Test", "all")
    check(msgW:lower():find("week", 1, true) ~= nil and not msgW:lower():find("today's are earned", 1, true),
        "weekly-capped soulsWait must mention week, got: " .. tostring(msgW))

    -- Daily cap full (weekly cap has room) -> still says today's are earned.
    s.log = {}
    s.room = {day = ns.dayKey(step(0)), n = {all = 150}}
    local msgD = G.soulsWait("test|daily", 10, 0, "Daily Test", "all")
    check(msgD:find("today's are earned", 1, true) ~= nil, "daily-capped soulsWait keeps daily wording, got: " .. tostring(msgD))

    -- Souls off -> queues in s.owed, returns "".
    db.ui.soulsOff = true
    local msgO = G.soulsWait("test|off", 7, 0, "Off Test", "all")
    check(msgO == "" and s.owed["test|off"] and s.owed["test|off"].n == 7,
        "Souls-off soulsWait queues owed and returns empty string")
end)

-- 7. Sibling: PvP Cards (Vows.lua / G.vwEnd) queues owed Souls when Souls are off instead of zeroing.
addCheck("sibling_pvp_cards_souls_off_queues_owed", function()
    local _, ns, G, db, env = setupClient("Vigil", "Squire")
    local step = makeClock(env, 1770000000)
    ns.setFeature(db.ui, "pvpcards", true)
    local h = ns.vowStart(db, {"alone"}, step(0))
    h.kills = ns.VOW_MIN
    h.souls = 20
    db.ui.soulsOff = true
    G.vwEnd()
    check(totalOwed(ns, db) > 0, "PvP cards ended with Souls off must queue owed Souls, got 0")
    local expected = totalOwed(ns, db)
    db.ui.soulsOff = false
    check(G.soulsSettle() == expected and ns.souls(db).held == expected, "PvP cards owed Souls settle once")
end)

-- 8. Sibling: Shield of the Fallen fallen share queues unpaid Souls on cap/Souls-off via ns.receive.
addCheck("sibling_shield_fallen_cap_and_off_via_receive", function()
    local _, ns, G, db, env, ro = setupClient("Vigil", "Squire", {
        Morth = {rank = "Knight", online = true, full = "Morth-Forever", class = "WARRIOR", level = 60},
    })
    local step = makeClock(env, 1770000000)
    ns.setFeature(db.ui, "shield", true)
    setPve(ns, db, "shieldfallen", 3)
    setDailyCap(ns, db, 50, 49, step(0)) -- 1 room left for 3-Soul fallen share
    table.insert(ns.warRecord(db).deaths, 1, {killer = "FoeTarget", at = step(0) - 30, serverAt = step(0) - 30})
    local msg = ns.buildAvenged("Morth", "Vigil", "FoeTarget", step(0))
    local kind, reason = ns.receive(db, msg, "Morth", "Vigil", ro)
    check(kind == "avenged", "avenged received via ns.receive")
    local paid = G.shieldFallen(reason)
    check(paid == 1 and totalOwed(ns, db) == 2,
        "partial-cap shieldFallen must pay 1 and queue 2, got paid=" .. tostring(paid) .. " owed=" .. totalOwed(ns, db))
end)

-- 9. Sibling: Hunted bonus / Shield check / Wraith assist do not burn bonusday room when daily cap is full.
addCheck("sibling_bonus_room_not_burned_at_full_daily_cap", function()
    local _, ns, G, db, env = setupClient("Vigil", "Squire")
    local step = makeClock(env, 1770000000)
    ns.setFeature(db.ui, "hunted", true)
    ns.setFeature(db.ui, "wraith", true)
    setPve(ns, db, "bonusday", 20)
    setDailyCap(ns, db, 50, 50, step(0))
    G.huntedBonus("FoeTarget", 3)
    check(ns.soulRoomUsed(ns.souls(db), "bonus", step(0)) == 0,
        "huntedBonus must not burn bonus room when daily cap is full, got " .. ns.soulRoomUsed(ns.souls(db), "bonus", step(0)))
    G.crownHook({kind = "assist", enemy = "FoeTarget", by = "Morth", at = step(0)}, "Morth")
    check(ns.soulRoomUsed(ns.souls(db), "bonus", step(0)) == 0,
        "wraith assist must not burn bonus room when daily cap is full, got " .. ns.soulRoomUsed(ns.souls(db), "bonus", step(0)))
end)

local pass, fail = 0, 0
for i, t in ipairs(tests) do
    local ok, err = pcall(t.fn)
    if ok then
        pass = pass + 1
        print(string.format("%2d. %-52s PASS", i, t.name))
    else
        fail = fail + 1
        print(string.format("%2d. %-52s FAIL: %s", i, t.name, tostring(err)))
    end
end
print(string.format("SUMMARY: %d passed, %d failed", pass, fail))
os.exit(fail == 0 and 0 or 1)
end)

_run_section("medals", function()
-- Souls payout checks for Medals, Rise again, Guild Nights, Guild Bingo, and Phylactery.
-- Run from addon repository root:
--   lua5.1 check.lua
-- Exits non-zero if any check fails.

local h = assert(io.open("tests/addon/panel.lua", "rb"), "run from repository root containing tests/addon/panel.lua")
local source = h:read("*a"):gsub("\r\n", "\n")
h:close()
local cut = assert(source:find("local vigil, morth, rumor = newClient", 1, true), "newClient cut point not found")
local newClient = assert(loadstring(source:sub(1, cut - 1) .. "return newClient"))()

local function setupClient(name, rank, extraRoster, saved)
    local c = newClient(name)
    local pe = c.ns.panelEnv
    if saved then
        for k in pairs(pe.db) do pe.db[k] = nil end
        for k, v in pairs(saved) do pe.db[k] = v end
        c.ns.mendSaved(pe.db)
    end
    local ro = pe.roster
    for k in pairs(ro) do ro[k] = nil end
    ro[name] = {
        rank = rank or "Squire",
        seat = (rank == "Inner Council" and "Officer" or nil),
        full = name .. "-Forever",
        online = true,
        class = "WARRIOR",
        level = 60,
    }
    for k, v in pairs(extraRoster or {}) do ro[k] = v end
    c.env.IsInGuild = function() return true end
    c.env.GetGuildInfo = function(u) if u == "player" then return "Undead Lords" end end
    c.env.game.inInstance, c.env.game.kind, c.env.game.instanceName = false, "none", nil
    c.ns.panel.inCombat = nil
    return c, c.ns, c.ns.panel, pe.db, c.env, ro
end

local function makeClock(env, startT)
    local t = startT or 1770000000
    env.time = function() return t end
    env.GetServerTime = function() return t end
    env.GetTime = function() return t end
    return function(dt) t = t + (dt or 0); return t end, function(v) t = v; return t end
end

local function setDailyCap(ns, db, cap, fillTo, now)
    ns.pvePart(db, "set").soulsday = {v = cap}
    local s = ns.souls(db)
    s.room = nil
    if fillTo > 0 then
        local got = ns.earnSouls(s, fillTo, now)
        assert(got == fillTo, "pre-fill daily cap failed: got " .. tostring(got))
    end
end

local function totalOwed(ns, db)
    local sum = 0
    for _, o in pairs(ns.souls(db).owed or {}) do
        sum = sum + (type(o) == "table" and tonumber(o.n) or 0)
    end
    return sum
end

local function deepCopy(v, seen)
    if type(v) ~= "table" then return v end
    seen = seen or {}
    if seen[v] then return seen[v] end
    local out = {}
    seen[v] = out
    for k, val in pairs(v) do out[deepCopy(k, seen)] = deepCopy(val, seen) end
    return out
end

local function buildPveJson(ns, schema, sender, fields, at)
    local rec = deepCopy(fields)
    rec.schema, rec.version, rec.by, rec.at = schema, 1, sender, at
    return ns.toJson(rec)
end

local function check(cond, msg)
    if not cond then error(msg or "check failed", 2) end
end

local tests = {}
local function addCheck(name, fn)
    tests[#tests + 1] = {name = name, fn = fn}
end

-- 1. Medals (First try / Nobody fell / New best): normal, full cap, partial cap, Souls off, reload + settle once.
addCheck("medals_cap_partial_souls_off_and_reload", function()
    local mate = {Morth = {rank = "Knight", online = true, full = "Morth-Forever", class = "WARRIOR", level = 22}}
    -- Normal case
    do
        local _, ns, G, db, env = setupClient("Vigil", "Squire", mate)
        local step = makeClock(env, 1770000000)
        env.UnitLevel = function() return 22 end
        ns.setFeature(db.ui, "medals", true)
        setDailyCap(ns, db, 25, 0, step(0))
        local run = ns.runStart(db, step(0), "Deadmines", "party", {"Morth"})
        local paid = G.mdAward("first", run, "Rhahk'Zor died on the first pull", "deadmines|rhahkzor")
        check(paid == ns.pveNum(db, "medalFirst") and totalOwed(ns, db) == 0,
            "normal First try must pay full Souls with 0 owed")
    end
    -- Full cap + reload + settle once next day
    do
        local _, ns, G, db, env = setupClient("Vigil", "Squire", mate)
        local step = makeClock(env, 1770000000)
        env.UnitLevel = function() return 22 end
        ns.setFeature(db.ui, "medals", true)
        setDailyCap(ns, db, 25, 25, step(0))
        local run = ns.runStart(db, step(0), "Deadmines", "party", {"Morth"})
        local paid = G.mdAward("first", run, "Rhahk'Zor died on the first pull", "deadmines|rhahkzor")
        local want = ns.pveNum(db, "medalFirst")
        check(paid == 0 and totalOwed(ns, db) == want,
            "full-cap First try must queue " .. want .. " owed Souls, got " .. totalOwed(ns, db))
        -- Reload next day and settle once
        local saved = deepCopy(db)
        local _, ns2, G2, db2, env2 = setupClient("Vigil", "Squire", mate, saved)
        makeClock(env2, 1770000000 + 86400)
        local before = ns2.souls(db2).held
        local settled = G2.soulsSettle()
        check(settled == want and ns2.souls(db2).held == before + want and totalOwed(ns2, db2) == 0,
            "full-cap First try must settle once after reload, settled=" .. tostring(settled))
        check(G2.soulsSettle() == 0, "second settle must pay 0")
    end
    -- Partial cap (1 room left for 3-Soul medal)
    do
        local _, ns, G, db, env = setupClient("Vigil", "Squire", mate)
        local step = makeClock(env, 1770000000)
        env.UnitLevel = function() return 22 end
        ns.setFeature(db.ui, "medals", true)
        setDailyCap(ns, db, 25, 24, step(0))
        local run = ns.runStart(db, step(0), "Deadmines", "party", {"Morth"})
        local paid = G.mdAward("first", run, "Sneed died on the first pull", "deadmines|sneed")
        check(paid == 1 and totalOwed(ns, db) == 2,
            "partial-cap First try must pay 1 and queue 2, got paid=" .. tostring(paid) .. " owed=" .. totalOwed(ns, db))
    end
    -- Souls off -> medal still counts, Souls queue, settle once when Souls turn back on
    do
        local _, ns, G, db, env = setupClient("Vigil", "Squire", mate)
        local step = makeClock(env, 1770000000)
        env.UnitLevel = function() return 22 end
        ns.setFeature(db.ui, "medals", true)
        db.ui.soulsOff = true
        ns.runStart(db, step(0), "Deadmines", "party", {"Morth"})
        G.bpPull = {boss = "Rhahk'Zor", at = step(0)}
        step(45)
        G.bpPullEnd(true, step(0))
        local want = ns.pveNum(db, "medalFirst")
        check(ns.medals(db).n.first == 1, "First try count must increment while Souls are off")
        check(totalOwed(ns, db) == want,
            "Souls-off First try must queue " .. want .. " owed Souls, got " .. totalOwed(ns, db))
        db.ui.soulsOff = false
        local settled = G.soulsSettle()
        check(settled == want and totalOwed(ns, db) == 0,
            "Souls-off First try must settle once when Souls return, settled=" .. tostring(settled))
    end
end)

-- 2. Rise again: normal, full cap, partial cap, Souls off, reload + settle once.
addCheck("rise_again_cap_partial_souls_off_and_reload", function()
    local mate = {Morth = {rank = "Knight", online = true, full = "Morth-Forever", class = "WARRIOR", level = 22}}
    -- Full cap + reload settle
    do
        local _, ns, G, db, env = setupClient("Vigil", "Squire", mate)
        local step = makeClock(env, 1770000000)
        env.UnitLevel = function() return 22 end
        ns.setFeature(db.ui, "riseagain", true)
        ns.runStart(db, step(0), "Deadmines", "party", {"Morth"})
        for _ = 1, 3 do
            G.bpPull = {boss = "Edwin VanCleef", at = step(0)}
            step(60)
            G.bpPullEnd(false, step(0))
        end
        setDailyCap(ns, db, 25, 25, step(0))
        G.bpPull = {boss = "Edwin VanCleef", at = step(0)}
        step(60)
        G.bpPullEnd(true, step(0))
        check(totalOwed(ns, db) == 3, "full-cap Rise again must queue 3 owed Souls, got " .. totalOwed(ns, db))
        local saved = deepCopy(db)
        local _, ns2, G2, db2, env2 = setupClient("Vigil", "Squire", mate, saved)
        makeClock(env2, 1770000000 + 86400)
        local settled = G2.soulsSettle()
        check(settled == 3 and totalOwed(ns2, db2) == 0,
            "full-cap Rise again must settle 3 after reload, got " .. tostring(settled))
    end
    -- Partial cap (1 room left for 3-Soul Rise again)
    do
        local _, ns, G, db, env = setupClient("Vigil", "Squire", mate)
        local step = makeClock(env, 1770000000)
        env.UnitLevel = function() return 22 end
        ns.setFeature(db.ui, "riseagain", true)
        ns.runStart(db, step(0), "Deadmines", "party", {"Morth"})
        for _ = 1, 3 do
            G.bpPull = {boss = "Edwin VanCleef", at = step(0)}
            step(60)
            G.bpPullEnd(false, step(0))
        end
        setDailyCap(ns, db, 25, 24, step(0))
        G.bpPull = {boss = "Edwin VanCleef", at = step(0)}
        step(60)
        G.bpPullEnd(true, step(0))
        check(totalOwed(ns, db) == 2, "partial-cap Rise again must queue remaining 2 Souls, got " .. totalOwed(ns, db))
    end
    -- Souls off -> queues owed Souls and settles when Souls turn back on
    do
        local _, ns, G, db, env = setupClient("Vigil", "Squire", mate)
        local step = makeClock(env, 1770000000)
        env.UnitLevel = function() return 22 end
        ns.setFeature(db.ui, "riseagain", true)
        db.ui.soulsOff = true
        ns.runStart(db, step(0), "Deadmines", "party", {"Morth"})
        G.bpPull = {boss = "Edwin VanCleef", at = step(0)}
        step(60)
        G.bpPullEnd(false, step(0))
        G.bpPull = {boss = "Edwin VanCleef", at = step(0)}
        step(60)
        G.bpPullEnd(true, step(0))
        check(totalOwed(ns, db) == 1, "Souls-off Rise again must queue 1 owed Soul, got " .. totalOwed(ns, db))
        db.ui.soulsOff = false
        check(G.soulsSettle() == 1 and totalOwed(ns, db) == 0, "Souls-off Rise again must settle once when Souls return")
    end
end)

-- 3. Race night & Guild contest payout (G.ntPay): normal, full cap, partial cap, Souls off, reload + settle once.
addCheck("night_payout_race_and_contest_cap_souls_off_and_reload", function()
    -- Normal case
    do
        local _, ns, G, db, env = setupClient("Vigil", "Squire")
        local step = makeClock(env, 1770000000)
        setDailyCap(ns, db, 50, 0, step(0))
        local said = G.ntPay(ns.RACE_PAY, "EV-race-norm")
        check(said:find("10 Souls for you", 1, true) ~= nil and totalOwed(ns, db) == 0,
            "normal ntPay must pay 10 Souls with 0 owed, got: " .. tostring(said))
    end
    -- Full cap + reload + settle once
    do
        local _, ns, G, db, env = setupClient("Vigil", "Squire")
        local step = makeClock(env, 1770000000)
        setDailyCap(ns, db, 50, 50, step(0))
        local said = G.ntPay(ns.RACE_PAY, "EV-race-full")
        local want = ns.pveNum(db, "race-souls")
        check(totalOwed(ns, db) == want and said:find("wait", 1, true) ~= nil,
            "full-cap ntPay must queue " .. want .. " owed Souls, got owed=" .. totalOwed(ns, db))
        local saved = deepCopy(db)
        local _, ns2, G2, db2, env2 = setupClient("Vigil", "Squire", nil, saved)
        makeClock(env2, 1770000000 + 86400)
        check(G2.soulsSettle() == want and totalOwed(ns2, db2) == 0, "full-cap ntPay must settle once after reload")
        check(G2.soulsSettle() == 0, "second settle must pay 0")
    end
    -- Partial cap (3 of 10 paid, 7 queued)
    do
        local _, ns, G, db, env = setupClient("Vigil", "Squire")
        local step = makeClock(env, 1770000000)
        setDailyCap(ns, db, 50, 47, step(0))
        local said = G.ntPay(ns.RACE_PAY, "EV-race-part")
        check(totalOwed(ns, db) == 7 and said:find("3 Souls for you", 1, true) ~= nil and said:find("7 Souls wait", 1, true) ~= nil,
            "partial-cap ntPay must pay 3 and queue 7, got owed=" .. totalOwed(ns, db) .. " said=" .. tostring(said))
    end
    -- Souls off (contest payout queues and settles when Souls return)
    do
        local _, ns, G, db, env = setupClient("Vigil", "Squire")
        local step = makeClock(env, 1770000000)
        db.ui.soulsOff = true
        local said = G.ntPay(ns.CONTEST_PAY, "EV-contest-off")
        local want = ns.pveNum(db, "contest-souls")
        check(said == "" and totalOwed(ns, db) == want,
            "Souls-off contest ntPay must stay silent and queue " .. want .. ", got owed=" .. totalOwed(ns, db))
        db.ui.soulsOff = false
        check(G.soulsSettle() == want and totalOwed(ns, db) == 0, "Souls-off contest ntPay must settle once")
    end
end)

-- 4. Phylactery with Souls off: keeps running, loss still counts, win returns stake + queues bonus (unrested) and settles once after reload;
--    turning off Phylactery switch still breaks it; no active Phylactery keeps G.phylOn() false while Souls are off.
addCheck("phylactery_souls_off_runs_losses_and_owed_bonus", function()
    local mateRoster = {Morth = {rank = "Knight", online = true, full = "Morth-Forever", class = "WARRIOR", level = 24}}
    local function prepPhyl(startT)
        local c, ns, G, db, env, ro = setupClient("Vigil", "Squire", mateRoster)
        local step = makeClock(env, startT or 1770000000)
        ns.setFeature(db.ui, "phylactery", true)
        ns.souls(db).held = 100
        db.hellos = db.hellos or {}
        db.hellos.morth = {addon = ns.ADDON_VERSION or "0.287.0", at = step(0)}
        env.GetNumGroupMembers = function() return 2 end
        env.UnitExists = function(u) return u == "party1" end
        env.UnitName = function(u) return u == "party1" and "Morth" or "Vigil" end
        env.UnitLevel = function() return 24 end
        env.UnitIsDeadOrGhost = function() return false end
        return c, ns, G, db, env, ro, step
    end

    -- (a) No active Phylactery + Souls off => G.phylOn() stays false
    do
        local _, ns, G, db = prepPhyl(1770000000)
        db.ui.soulsOff = true
        check(G.phylOn() == false, "G.phylOn() must stay false when Souls are off and no Phylactery is active")
    end

    -- (b) In-play Phylactery + Souls off => keeps running; win via ns.receive witness returns stake and queues unrested bonus; settles once after reload
    do
        local _, ns, G, db, env, ro, step = prepPhyl(1770000000)
        G.phylMake(20)
        local n = ns.phylactery(db).now
        check(n ~= nil and ns.souls(db).held == 80, "stake of 20 must be held")
        env.game.inInstance, env.game.kind, env.game.instanceName = true, "party", "Shadowfang Keep"
        ns.phylBind(n, {kind = "party", place = "Shadowfang Keep"}, step(0))
        n.first = step(0)
        n.fightAt = step(0)
        n.bosses = 8
        -- Turn Souls off mid-run
        db.ui.soulsOff = true
        G.phylTick()
        check(ns.phylactery(db).now ~= nil and ns.phylactery(db).now.state == "in",
            "turning Souls off must not break an in-play Phylactery")
        -- Boss kill finishes the Phylactery while Souls are still off
        G.phylEnd("Archmage Arugal")
        check(ns.phylactery(db).now ~= nil and ns.phylactery(db).now.state == "done",
            "winning while Souls are off must move Phylactery to done")
        -- Witness word arrives via ns.receive (wire path)
        local wordJson = buildPveJson(ns, "udl.phyl", "Morth", {what = "word", id = n.id, to = "Vigil", word = "ok"}, step(5))
        local rk = ns.receive(db, wordJson, "Morth", "Vigil", ro)
        check(rk ~= nil, "witness word must be accepted via ns.receive")
        -- Leave dungeon and settle
        env.game.inInstance, env.game.kind, env.game.instanceName = false, "none", nil
        step(10)
        G.phylTick()
        local p = ns.phylactery(db)
        check(p.now == nil and p.last and p.last.how == "paid", "won Phylactery with Souls off must settle as paid")
        check(ns.souls(db).held == 100, "stake of 20 must be returned immediately, got held=" .. ns.souls(db).held)
        local owedEntry = ns.souls(db).owed and ns.souls(db).owed["phyl|" .. tostring(n.id)]
        check(owedEntry and owedEntry.n == 10 and owedEntry.kind == "unrested",
            "bonus of 10 must wait in s.owed with kind=unrested")
        -- Reload, turn Souls back on, settle once
        local saved = deepCopy(db)
        local _, ns2, G2, db2, env2 = setupClient("Vigil", "Squire", mateRoster, saved)
        makeClock(env2, step(60))
        db2.ui.soulsOff = false
        local settled = G2.soulsSettle()
        check(settled == 10 and ns2.souls(db2).held == 110 and totalOwed(ns2, db2) == 0,
            "owed Phylactery bonus must settle once after reload, settled=" .. tostring(settled))
        check(G2.soulsSettle() == 0, "second settle must pay 0")
    end

    -- (c) In-play Phylactery + Souls off + player dies => loss still counts
    do
        local _, ns, G, db, env, _, step = prepPhyl(1770050000)
        G.phylMake(20)
        local n = ns.phylactery(db).now
        env.game.inInstance, env.game.kind, env.game.instanceName = true, "party", "Shadowfang Keep"
        ns.phylBind(n, {kind = "party", place = "Shadowfang Keep"}, step(0))
        db.ui.soulsOff = true
        env.UnitIsDeadOrGhost = function(u) return u == "player" end
        G.phylTick()
        local p = ns.phylactery(db)
        check(p.now == nil and p.broken == 1 and p.last and p.last.how == "broke" and ns.souls(db).held == 80,
            "death while Souls are off must still break the Phylactery and lose the stake")
    end

    -- (d) Turning off the Phylactery feature switch still breaks an in-play Phylactery as today
    do
        local _, ns, G, db, env, _, step = prepPhyl(1770100000)
        G.phylMake(20)
        local n = ns.phylactery(db).now
        env.game.inInstance, env.game.kind, env.game.instanceName = true, "party", "Shadowfang Keep"
        ns.phylBind(n, {kind = "party", place = "Shadowfang Keep"}, step(0))
        ns.setFeature(db.ui, "phylactery", false)
        G.phylTick()
        local p = ns.phylactery(db)
        check(p.now == nil and p.broken == 1 and p.last and p.last.how == "broke",
            "turning off the Phylactery feature switch must still break an in-play Phylactery")
    end
end)

-- 5. Guild bingo: partial cap, full cap, Souls off, wire sync via ns.receive, old 0.285.0 save, reload + settle once.
addCheck("guild_bingo_partial_full_cap_souls_off_and_reload", function()
    local mateRoster = {Morth = {rank = "Knight", online = true, full = "Morth-Forever", class = "WARRIOR", level = 60}}
    local function fillLineViaReceive(ns, G, db, ro, now, lineIdx, helperName)
        local week = ns.bingoWeek(now)
        local card = ns.bingoCard(week)
        local line = ns.BINGO_LINES[lineIdx]
        local list = {}
        for idx, sqIdx in ipairs(line) do
            local sq = card[sqIdx]
            if idx == 1 then ns.bingoMark(db, week, sq.key, "Vigil") end
            list[#list + 1] = sq.key
            for n = 2, (sq.need or 1) do
                ns.bingoMark(db, week, sq.key, "Mate" .. n)
            end
        end
        local rec = buildPveJson(ns, "udl.bingo", helperName or "Morth", {week = week, list = list}, now)
        local rk = ns.receive(db, rec, helperName or "Morth", "Vigil", ro)
        check(rk ~= nil, "udl.bingo record must be accepted via ns.receive")
        G.ntBingoCheck()
    end

    -- Partial cap (2 of 5 paid, 3 queued) + Full cap (5 queued) + reload settle next day
    do
        local _, ns, G, db, env, ro = setupClient("Vigil", "Squire", mateRoster)
        local step = makeClock(env, 1770000000)
        ns.setFeature(db.ui, "bingo", true)
        setDailyCap(ns, db, 50, 48, step(0))
        fillLineViaReceive(ns, G, db, ro, step(0), 1, "Morth")
        check(totalOwed(ns, db) == 3,
            "partial-cap Guild bingo line must pay 2 and queue 3, got owed=" .. totalOwed(ns, db))
        fillLineViaReceive(ns, G, db, ro, step(10), 2, "Morth")
        check(totalOwed(ns, db) == 8,
            "full-cap second Guild bingo line must queue 5 more (total 8), got owed=" .. totalOwed(ns, db))
        local saved = deepCopy(db)
        local _, ns2, G2, db2, env2 = setupClient("Vigil", "Squire", mateRoster, saved)
        makeClock(env2, 1770000000 + 86400)
        local settled = G2.soulsSettle()
        check(settled == 8 and totalOwed(ns2, db2) == 0,
            "Guild bingo owed Souls must settle once after reload, settled=" .. tostring(settled))
        check(G2.soulsSettle() == 0, "second settle must pay 0")
    end

    -- Souls off + old 0.285.0-style save (no b.paid table, no s.owed table)
    do
        local _, ns, G, db, env, ro = setupClient("Vigil", "Squire", mateRoster)
        local step = makeClock(env, 1770000000)
        ns.setFeature(db.ui, "bingo", true)
        ns.souls(db).owed = nil
        local week = ns.bingoWeek(step(0))
        local b = ns.bingoBook(db, week)
        b.paid = nil
        db.ui.soulsOff = true
        fillLineViaReceive(ns, G, db, ro, step(0), 1, "Morth")
        local want = ns.pveNum(db, "bingo-souls")
        check(b.paid and b.paid[1] == true, "Souls-off Guild bingo line must mark b.paid[1] once queued")
        check(totalOwed(ns, db) == want,
            "Souls-off Guild bingo line must queue " .. want .. " owed Souls, got " .. totalOwed(ns, db))
        db.ui.soulsOff = false
        check(G.soulsSettle() == want and totalOwed(ns, db) == 0,
            "Souls-off Guild bingo line must settle once when Souls return")
    end
end)

local passed, failed = 0, 0
for _, t in ipairs(tests) do
    local ok, err = pcall(t.fn)
    if ok then
        passed = passed + 1
        print("[PASS] " .. t.name)
    else
        failed = failed + 1
        print("[FAIL] " .. t.name .. " :: " .. tostring(err))
    end
end
print(("SUMMARY: %d passed, %d failed"):format(passed, failed))
if failed > 0 then os.exit(1) end
end)

_run_section("pve", function()
-- 3 Souls payout verification suite (strictly ASCII, public-repo safe)
-- Run from repo root: lua5.1 check.lua

local h = assert(io.open("tests/addon/panel.lua", "rb"), "run from repo root containing tests/addon/panel.lua")
local source = h:read("*a"):gsub("\r\n", "\n")
h:close()
local cut = assert(source:find("local vigil, morth, rumor = newClient", 1, true), "cannot locate newClient cut point")
local newClient = assert(loadstring(source:sub(1, cut - 1) .. "return newClient"))()

local passed, failed = 0, {}
local function check(cond, msg)
    if not cond then error(msg or "assertion failed", 2) end
end
local function test(name, fn)
    local ok, err = pcall(fn)
    if ok then
        passed = passed + 1
        io.write("[PASS] " .. name .. "\n")
    else
        failed[#failed + 1] = {name = name, err = tostring(err)}
        io.write("[FAIL] " .. name .. " -> " .. tostring(err) .. "\n")
    end
end

local function owedTotal(ns, db)
    local s = ns.souls(db)
    local sum = 0
    for _, o in pairs(s.owed or {}) do
        sum = sum + (tonumber(o.n) or tonumber(o.souls) or 0)
    end
    return sum
end

local function cloneSaved(ns, db)
    local packed = ns.packRecords(db)
    local copy = ns.unpackRecords(packed)
    local mended = ns.mendSaved(copy)
    return mended
end

local function makeClient(name)
    local c = newClient(name or "Grave")
    local e = c.env
    e.C_Map.GetBestMapForUnit = function() return 1424 end
    e.C_Map.GetPlayerMapPosition = function() return {x = 0.5, y = 0.5} end
    e.C_Map.GetMapWorldSize = function() return 2500, 1666 end
    e.C_Map.GetMapInfo = function() return {name = "Hillsbrad Foothills"} end
    e.GetRealZoneText = function() return "Hillsbrad Foothills" end
    e.GetSubZoneText = function() return "Tarren Mill" end
    e.game.zone = "Hillsbrad Foothills"
    return c
end

local function replaceDb(dst, src)
    for k in pairs(dst) do dst[k] = nil end
    for k, v in pairs(src) do dst[k] = v end
end

local function fillDailyCap(c, leaveRoom)
    local ns, G, db = c.ns, c.ns.panel, c.ns.panelEnv.db
    local now = G.serverNow()
    ns.pvePart(db, "set").soulsday = {v = 50, at = now, by = "Grave"}
    local s = ns.souls(db)
    local cap = ns.soulMost("soulsday")
    local target = math.max(0, cap - (leaveRoom or 0))
    ns.soulRoom(s, "all", target, cap, now)
    return s, now
end

-- 1. The Reaping: beating personal best with Souls off queues owed Souls and settles once after reload
test("reaping_souls_off_queues_and_settles_after_reload", function()
    local c = makeClient("Grave")
    local ns, G, db = c.ns, c.ns.panel, c.ns.panelEnv.db
    local now = G.serverNow()
    ns.setFeature(db.ui, "reaping", true)
    local b = ns.reaping(db)
    b.best = 10
    db.ui.soulsOff = true
    ns.reapStart(db, now)
    b.now.score = 15
    local out = G.reapOver(true)
    check(out and out.beat == true and b.best == 15, "personal best did not update")
    local want = ns.pveNum(db, "reap-souls")
    check(owedTotal(ns, db) == want, "Reaping with Souls off must queue " .. want .. " owed Souls, got " .. owedTotal(ns, db))

    -- Reload persistence + settle once when Souls turn back on
    local cloned = cloneSaved(ns, db)
    check(owedTotal(ns, cloned) == want, "Reaping owed Souls lost across reload")
    replaceDb(db, cloned)
    db.ui.soulsOff = nil
    local before = ns.souls(db).held
    G.soulsSettle()
    check(ns.souls(db).held == before + want, "Reaping owed Souls did not settle on re-enable")
    check(owedTotal(ns, db) == 0, "Reaping owed Souls not cleared after settle")
    G.soulsSettle()
    check(ns.souls(db).held == before + want, "Reaping owed Souls double-settled")
end)

-- 2. Bone Deck Rite: completed with Souls off queues owed Souls (runs kind) and settles once
test("bonedeck_rite_souls_off_queues_and_settles", function()
    local c = makeClient("Grave")
    local ns, G, db = c.ns, c.ns.panel, c.ns.panelEnv.db
    db.ui.soulsOff = true
    c.env.UnitLevel = function() return 22 end
    local rec = {
        id = "rite-test-1",
        place = "Deadmines",
        with = {"Grave", "Morth"},
        kept = {"chain"},
        cards = {"chain"},
        souls = 6,
        cleared = true,
        deaths = 0,
        bosses = 5,
        minutes = 15,
    }
    G.riteReward(rec)
    check(rec.souls == 0, "Rite should pay 0 immediately while Souls are off")
    check(owedTotal(ns, db) == 6, "Bone Deck Rite with Souls off must queue 6 owed Souls, got " .. owedTotal(ns, db))

    -- Reload + settle once
    local cloned = cloneSaved(ns, db)
    check(owedTotal(ns, cloned) == 6, "Rite owed Souls lost across reload")
    replaceDb(db, cloned)
    db.ui.soulsOff = nil
    local before = ns.souls(db).held
    G.soulsSettle()
    check(ns.souls(db).held == before + 6, "Rite owed Souls did not settle")
    check(owedTotal(ns, db) == 0, "Rite owed Souls not cleared")
end)

-- 3. Zone of the Week & Guild Campfire: Souls off queues owed Souls (also after reload)
test("zone_week_and_campfire_souls_off_queue_owed", function()
    local c = makeClient("Grave")
    local ns, G, db = c.ns, c.ns.panel, c.ns.panelEnv.db
    local now = G.serverNow()
    ns.setFeature(db.ui, "zoneweek", true)
    ns.setFeature(db.ui, "guildcamp", true)
    c.env.UnitLevel = function() return 30 end
    -- Deliver Zone of the Week pick through ns.receive
    local roster = {
        Grave = {rank = "Inner Council", seat = "Arch Lich", level = 30, online = true},
        Morth = {rank = "Knight", level = 30, online = true},
    }
    local range = ns.rangeOf(30)
    local pickJson = ('{"schema":"udl.zone-week","version":1,"by":"Grave","week":%d,"range":%d,"map":1424,"zone":"Hillsbrad Foothills","at":%d}'):format(
        ns.resetWeekStart(now), range, now)
    ns.receive(db, pickJson, "Grave", "Grave", roster)

    db.ui.soulsOff = true
    local gotQ = G.ldQuest(55501, 1424, "Hillsbrad Foothills")
    local wantQ = ns.pveNum(db, "zoneSouls")
    check(gotQ == 0, "ldQuest should pay 0 while Souls off")
    check(owedTotal(ns, db) == wantQ, "Zone of the Week quest with Souls off must queue " .. wantQ .. " Souls, got " .. owedTotal(ns, db))

    local gotC = G.ldCampPay("Morth")
    local wantC = ns.pveNum(db, "campSouls")
    check(gotC == 0, "ldCampPay should pay 0 while Souls off")
    check(owedTotal(ns, db) == wantQ + wantC, "Guild Campfire with Souls off must queue " .. wantC .. " Souls, got total " .. owedTotal(ns, db))

    -- Reload + settle once
    local cloned = cloneSaved(ns, db)
    check(owedTotal(ns, cloned) == wantQ + wantC, "Zone/Camp owed Souls lost across reload")
    replaceDb(db, cloned)
    db.ui.soulsOff = nil
    local before = ns.souls(db).held
    G.soulsSettle()
    check(ns.souls(db).held == before + wantQ + wantC, "Zone/Camp owed Souls did not settle")
    check(owedTotal(ns, db) == 0, "Zone/Camp owed Souls not cleared")
end)

-- 4. War Missions: missionsouls == 0 marks day done so mission cannot repeat endlessly
test("war_mission_zero_souls_marks_day_done", function()
    local c = makeClient("Grave")
    local ns, G, db = c.ns, c.ns.panel, c.ns.panelEnv.db
    local now = G.serverNow()
    ns.setFeature(db.ui, "warmissions", true)
    ns.pvePart(db, "set").missionsouls = {v = 0, at = now, by = "Grave"}
    ns.pvePart(db, "set").missionkills = {v = 1, at = now, by = "Grave"}
    local okPick = ns.missionPick(db, "strike", "Hillsbrad Foothills", now)
    check(okPick, "missionPick failed")
    G.miAdd("strike", "Hillsbrad Foothills", "Skarlok")
    check(ns.missionDone(db, now) == true, "completing a War mission with missionsouls=0 must still mark missionDone true")
    local okAgain = ns.missionPick(db, "strike", "Hillsbrad Foothills", now)
    check(not okAgain, "missionPick must refuse a second mission once daily limit is done")
end)

-- 5. War Missions sibling: full cap & partial cap queue unpaid Souls
test("war_mission_cap_and_partial_queue_owed", function()
    local c = makeClient("Grave")
    local ns, G, db = c.ns, c.ns.panel, c.ns.panelEnv.db
    ns.setFeature(db.ui, "warmissions", true)
    local s, now = fillDailyCap(c, 3)
    ns.pvePart(db, "set").missionkills = {v = 1, at = now, by = "Grave"}
    ns.missionPick(db, "strike", "Hillsbrad Foothills", now)
    local _, _, got = G.miAdd("strike", "Hillsbrad Foothills", "Skarlok")
    local want = ns.pveNum(db, "missionsouls")
    check(got == 3, "partial-cap War mission should pay 3 immediately, got " .. tostring(got))
    check(owedTotal(ns, db) == want - 3, "partial-cap War mission must queue remaining " .. (want - 3) .. " Souls, got " .. owedTotal(ns, db))
end)

-- 6. Match Goal: goalsouls == 0 does not say 'today's matches are all paid' on match 1
test("match_goal_zero_souls_wording_on_first_match", function()
    local c = makeClient("Grave")
    local ns, G, db = c.ns, c.ns.panel, c.ns.panelEnv.db
    local now = G.serverNow()
    ns.setFeature(db.ui, "matchgoal", true)
    ns.pvePart(db, "set").goalsouls = {v = 0, at = now, by = "Grave"}
    local g = ns.matchGoal(db)
    g.pick = "kills"
    ns.matchSecond(db, "Warsong Gulch", now - 90, true, false)
    ns.matchSecond(db, "Warsong Gulch", now, true, false)
    g.run.fight = ns.MATCH_FIGHT
    local souls, line = ns.matchOver(db, {kb = 10, hk = 10, deaths = 0}, now, false)
    check(souls == 0, "expected 0 souls when goalsouls=0")
    check(line and not line:find("all paid", 1, true), "match 1 with goalsouls=0 must not say today's matches are all paid: " .. tostring(line))
end)

-- 7. Match Goal sibling: partial cap queues remaining Souls
test("match_goal_partial_cap_queues_owed", function()
    local c = makeClient("Grave")
    local ns, G, db = c.ns, c.ns.panel, c.ns.panelEnv.db
    ns.setFeature(db.ui, "matchgoal", true)
    local _, now = fillDailyCap(c, 1)
    local g = ns.matchGoal(db)
    g.pick = "kills"
    ns.matchSecond(db, "Warsong Gulch", now - 90, true, false)
    g.run.fight = ns.MATCH_FIGHT
    local souls, line = ns.matchOver(db, {kb = 10, hk = 10, deaths = 0}, now, false)
    check(souls == 3, "expected 3 match goal souls, got " .. tostring(souls))
    G.mgTell(souls, line)
    check(owedTotal(ns, db) == 2, "partial-cap Match goal must queue remaining 2 Souls, got " .. owedTotal(ns, db))
end)

-- 8. Trespass sibling: full cap queues town Souls
test("trespass_full_cap_queues_owed", function()
    local c = makeClient("Grave")
    local ns, G, db = c.ns, c.ns.panel, c.ns.panelEnv.db
    ns.setFeature(db.ui, "trespass", true)
    fillDailyCap(c, 0)
    G.tpHear("done", "Southshore", 2)
    check(owedTotal(ns, db) == 2, "full-cap Trespass must queue 2 Souls, got " .. owedTotal(ns, db))
end)

-- 9. Learning Run sibling: Souls off queues owed Souls instead of dropping
test("learning_run_souls_off_queues_owed", function()
    local c = makeClient("Grave")
    local ns, G, db = c.ns, c.ns.panel, c.ns.panelEnv.db
    local now = G.serverNow()
    ns.setFeature(db.ui, "learnrun", true)
    c.env.UnitLevel = function() return 22 end
    db.ui.soulsOff = true
    ns.runs(db).active = {place = "Deadmines", start = now - 600, bosses = {}, with = {"Morth"}, deaths = 0}
    G.gp = {slow = {answers = {Grave = 1, Morth = 1}}, slowMine = true}
    G.groupGuildmates = function() return {"Morth"} end
    G.cwLearnNow = function() return {who = "Morth", role = "Tank", at = now - 500}, {who = "Grave", runs = 3} end
    G.cwAgreed = function() return 2, 2 end
    local got = G.cwLearnDone("Edwin VanCleef")
    local want = ns.pveNum(db, "learnSouls")
    check(got == 0, "Learning run should pay 0 while Souls off")
    check(owedTotal(ns, db) == want, "Learning run with Souls off must queue " .. want .. " Souls, got " .. owedTotal(ns, db))
end)

-- 10. Helping Hand sibling: Souls off queues owed Souls instead of dropping
test("helping_hand_souls_off_queues_owed", function()
    local c = makeClient("Grave")
    local ns, G, db = c.ns, c.ns.panel, c.ns.panelEnv.db
    local now = G.serverNow()
    ns.setFeature(db.ui, "helpinghand", true)
    db.ui.soulsOff = true
    ns.runs(db).active = {place = "Deadmines", start = now - 600, bosses = {"Rhahk'Zor"}, with = {"Morth"}, deaths = 0}
    G.rsHelp = function() return {who = {"Morth"}, own = false} end
    local got = G.rsBoss("Edwin VanCleef")
    local want = ns.pveNum(db, "helpsouls")
    check(got == 0, "Helping hand should pay 0 while Souls off")
    check(owedTotal(ns, db) == want, "Helping hand with Souls off must queue " .. want .. " Souls, got " .. owedTotal(ns, db))
end)

-- 11. Old 0.285.0 save compatibility: mendSaved preserves owed Souls and settles cleanly
test("old_0285_save_and_normal_case", function()
    local c = makeClient("Grave")
    local ns, G = c.ns, c.ns.panel
    local oldDb = {
        version = "0.285.0",
        ui = {notices = {}},
        souls = {held = 12, owed = {["reap|1760000000"] = {n = 10, label = "The Reaping", kind = "all"}}},
    }
    local mended = ns.mendSaved(oldDb)
    check(owedTotal(ns, mended) == 10, "old 0.285.0 save owed Souls dropped by mendSaved")
    local db = c.ns.panelEnv.db
    replaceDb(db, mended)
    G.soulsSettle()
    check(ns.souls(db).held == 22, "old 0.285.0 owed Souls did not settle, held=" .. tostring(ns.souls(db).held))
    check(owedTotal(ns, db) == 0, "old 0.285.0 owed Souls not cleared after settle")
end)

io.write(string.format("\nSUMMARY: %d passed, %d failed\n", passed, #failed))
if #failed > 0 then os.exit(1) end
end)

if _total_failures > 0 then
    error("Souls payout and cap audit: " .. _total_failures .. " section(s) failed")
end
print("Souls payout and cap audit: all sections passed.")

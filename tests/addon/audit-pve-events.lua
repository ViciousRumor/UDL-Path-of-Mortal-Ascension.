-- Regression audit for Learning/First Run level and guildmate rules, Race Night agreement
-- and post-start lock, Guild Hunt result authority and early-arrival queue, and Dungeon Mastery.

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
        io.write(string.format("%-60s PASS\n", name))
    else
        failures[#failures + 1] = name .. ": " .. tostring(err)
        io.write(string.format("%-60s FAIL: %s\n", name, tostring(err)))
    end
end

local panel = newClient("Rumor")

-- 1. Learning Run and First Run require a guildmate in the group and a dungeon near the member's level
runCheck("learning_and_first_run_require_guildmate_and_level", function()
    local ns = panel.ns
    local G = ns.panelEnv.G
    local db = panel.env.UDLBlackLedgerCharDB
    local s = ns.souls(db)
    local now = G.serverNow()
    local keepLvl = G.mdLevel
    local keepRoom, keepOwed, keepTimes, keepOff = s.room, s.owed, s.times, db.ui.soulsOff
    s.room, s.owed, s.times, db.ui.soulsOff = nil, nil, nil, nil
    ns.setFeature(db.ui, "firstrun", true)
    ns.setFeature(db.ui, "learnrun", true)

    -- (a) First Run: level 60 in Deadmines with guildmate must pay 0
    G.mdLevel = function() return 60 end
    db.firstRuns = {}
    ns.runs(db).active = {place = "Deadmines", kind = "party", start = now - 500, bosses = {"Edwin VanCleef"}}
    G.gp = {done = {place = "Deadmines", at = now, start = now - 500, began = now - 500, with = {morth = true}}, myFirst = {kind = "here", role = "Damage", place = "Deadmines"}, first = {}}
    local heldBefore = s.held
    local paidHigh = G.firstPayAll()
    check(paidHigh == 0 and s.held == heldBefore, "First Run at level 60 in Deadmines must not pay, got " .. tostring(paidHigh))

    -- (b) First Run: level 20 in Deadmines solo (0 guildmates) must pay 0
    G.mdLevel = function() return 20 end
    db.firstRuns = {}
    G.gp = {done = {place = "Deadmines", at = now, start = now - 500, began = now - 500, with = {}}, myFirst = {kind = "here", role = "Damage", place = "Deadmines"}, first = {}}
    local paidSolo = G.firstPayAll()
    check(paidSolo == 0 and s.held == heldBefore, "First Run solo with no guildmate must not pay, got " .. tostring(paidSolo))

    -- (c) First Run: level 20 in Deadmines with guildmate pays
    G.gp = {done = {place = "Deadmines", at = now, start = now - 500, began = now - 500, with = {morth = true}}, myFirst = {kind = "here", role = "Damage", place = "Deadmines"}, first = {}}
    local paidOk = G.firstPayAll()
    check(paidOk == 1 and s.held > heldBefore, "First Run at level 20 in Deadmines with guildmate must pay")

    -- (d) Learning Run: level 60 in Deadmines with guildmate must pay 0
    G.mdLevel = function() return 60 end
    local keepNames, keepMates, keepParty = G.cwNames, G.groupMates, panel.env.game.party
    panel.env.game.party = {"Morth"}
    G.cwNames = function() return {"Rumor", "Morth"} end
    G.groupMates = function() return {"Morth"} end
    ns.pvePart(db, "learn").rumor = {who = "Rumor", role = "Healer", place = "Deadmines", at = now - 600, ends = now + 3600, helpers = {morth = {who = "Morth", how = "teach", runs = 2, at = now - 500}}}
    ns.runs(db).active = {place = "Deadmines", kind = "party", start = now - 400, bosses = {"Edwin VanCleef"}}
    G.gp = {slow = {a = 1, b = 1}, slowMine = true}
    ns.pvePart(db, "paid").learnrun = nil
    local learnLow = G.cwLearnDone("Edwin VanCleef")
    check(learnLow == 0, "Learning Run at level 60 in Deadmines must pay 0, got " .. tostring(learnLow))

    -- (e) Learning Run: level 60 in Scholomance with guildmate pays
    local schFinal = G.cwFinal("Scholomance")
    ns.pvePart(db, "learn").rumor = {who = "Rumor", role = "Healer", place = "Scholomance", at = now - 600, ends = now + 3600, helpers = {morth = {who = "Morth", how = "teach", runs = 2, at = now - 500}}}
    ns.runs(db).active = {place = "Scholomance", kind = "party", start = now - 300, bosses = {}}
    G.gp = {slow = {a = 1, b = 1}, slowMine = true}
    local learnOk = G.cwLearnDone(schFinal)
    check(learnOk > 0, "Learning Run at level 60 in Scholomance with guildmate must pay, got " .. tostring(learnOk) .. " final=" .. tostring(schFinal))

    panel.env.game.party = keepParty
    G.cwNames, G.groupMates, G.mdLevel = keepNames, keepMates, keepLvl
    G.gp, ns.runs(db).active = nil, nil
    s.room, s.owed, s.times, db.ui.soulsOff = keepRoom, keepOwed, keepTimes, keepOff
end)

-- 2. Race Night requires a second group member's addon to agree, and nobody withdraws after start
runCheck("race_night_agreement_and_no_withdrawal_after_start", function()
    local ns = panel.ns
    local T0 = 1800000000
    local crew = {Rumor = {rank = "Inner Council", seat = "Officer"}, Morth = {rank = "Knight"}, Vigil = {rank = "Squire"}, Bone = {rank = "Recruit"}, Grim = {rank = "Recruit"}, Hollow = {rank = "Recruit"}}
    local function fresh()
        local d = {ui = {}, events = {}, signups = {}}
        local rj = ns.buildEvent({id = "R1", organizer = "Morth", kind = "Race night", place = "Scarlet Monastery: Library", title = "", startsAt = "2027-01-01 20:00", size = 40, ends = "2027-01-01 22:00", from = T0, to = T0 + 7200})
        local cj = ns.buildEvent({id = "C1", organizer = "Morth", kind = "Guild contest", place = "Anywhere", title = "", startsAt = "2027-01-01 20:00", size = 40, ends = "2027-01-01 21:00", from = T0, to = T0 + 3600, count = "ore"})
        ns.receiveCalendar(d, rj, ns.decode(rj), "Morth", "Vigil", crew)
        ns.receiveCalendar(d, cj, ns.decode(cj), "Morth", "Vigil", crew)
        for _, id in ipairs({"R1", "C1"}) do
            d.signups[id] = {}
            for _, who in ipairs({"Vigil", "Bone", "Grim", "Hollow", "Morth"}) do
                d.signups[id][who:lower()] = {status = "Coming", character = who, role = "Damage", signedAt = ns.timestamp(T0 - 600)}
            end
        end
        return d
    end
    local function send(d, who, schema, f, at)
        f.schema, f.version, f.by, f.at = schema, 1, who, at
        return ns.receivePve(d, "", ns.decode(ns.toJson(f)), who, "Vigil", crew, at)
    end

    -- Solo / 1-member race report must not count
    local d1 = fresh()
    send(d1, "Vigil", "udl.race-run", {event = "R1", secs = 60, n = 2, clear = 1, who = {"Vigil"}}, T0 + 100)
    check(#ns.raceTeams(ns.raceBook(d1, d1.events.R1)) == 0, "solo race report must not produce a counting team")
    send(d1, "Grim", "udl.race-run", {event = "R1", secs = 120, n = 2, clear = 1, who = {"Grim", "Hollow"}}, T0 + 200)
    check(#ns.raceTeams(ns.raceBook(d1, d1.events.R1)) == 0, "unconfirmed 1-of-2 race report must not count")

    -- Both orders of two agreeing group members yield identical counting team
    local dA, dB = fresh(), fresh()
    send(dA, "Vigil", "udl.race-run", {event = "R1", secs = 900, n = 2, clear = 1, who = {"Vigil", "Bone"}}, T0 + 1000)
    send(dA, "Bone", "udl.race-run", {event = "R1", secs = 905, n = 2, clear = 1, who = {"Bone", "Vigil"}}, T0 + 1005)
    send(dB, "Bone", "udl.race-run", {event = "R1", secs = 905, n = 2, clear = 1, who = {"Bone", "Vigil"}}, T0 + 1005)
    send(dB, "Vigil", "udl.race-run", {event = "R1", secs = 900, n = 2, clear = 1, who = {"Vigil", "Bone"}}, T0 + 1000)
    local tA, tB = ns.raceTeams(ns.raceBook(dA, dA.events.R1)), ns.raceTeams(ns.raceBook(dB, dB.events.R1))
    check(#tA == 1 and #tB == 1 and ns.raceLine(tA[1]) == ns.raceLine(tB[1]) and tA[1].secs == 905,
        "two agreeing group members must count identically in either order")

    -- Post-start withdrawal via Calendar signup is refused
    local dW = fresh()
    local dec = ns.buildSignup(dW.events.R1, "Bone", "Damage", "Declined", "", T0 + 60)
    local kDec = ns.receiveCalendar(dW, dec, ns.decode(dec), "Bone", "Vigil", crew)
    check(kDec == nil and dW.signups.R1.bone.status == "Coming", "withdrawing Race Night signup after start must be refused")
    local decC = ns.buildSignup(dW.events.C1, "Bone", "Damage", "Declined", "", T0 + 60)
    local kDecC = ns.receiveCalendar(dW, decC, ns.decode(decC), "Bone", "Vigil", crew)
    check(kDecC == nil and dW.signups.C1.bone.status == "Coming", "withdrawing Guild Contest signup after start must be refused")

    -- Post-start off=1 griefing by a non-organizer non-Officer participant is refused and cannot suppress winner
    local ended = dW.events.C1.to
    local bC = ns.contestBook(dW, dW.events.C1)
    send(dW, "Bone", "udl.contest", {event = "C1", n = 5}, ended)
    send(dW, "Vigil", "udl.contest", {event = "C1", n = 9}, ended)
    local kOff = send(dW, "Bone", "udl.contest-held", {event = "C1", off = 1, since = ended}, ended + 1750)
    check(kOff == nil, "non-organizer participant cannot send off=1 after contest start")
    local ready, sure = ns.nightReady(bC, "Vigil", ended + ns.NIGHT_SETTLE, ended)
    check(ready == true and sure == true, "contest winner must not be suppressed by a participant off=1")
end)

-- 3. Guild Hunt result authority (maker or Officer only) and early-arrival waiting queue
runCheck("guild_hunt_result_authority_and_early_wait", function()
    local ns = panel.ns
    local T0 = 1800000000
    local crew = {Rumor = {rank = "Inner Council", seat = "Officer"}, Morth = {rank = "Knight"}, Vigil = {rank = "Squire"}, Bone = {rank = "Recruit"}}
    local evJson = ns.buildEvent({id = "EV-H1", organizer = "Morth", kind = "Guild hunt", place = "Ashenvale", title = "Guild hunt: Ashenvale", startsAt = "2027-01-01 20:00", size = 40, ends = "2027-01-01 22:00", from = T0, to = T0 + 7200})

    -- (a) Result for a hunt on file: Squire/Recruit refused, maker and Officer accepted
    local db1 = {events = {}, signups = {}}
    ns.receiveCalendar(db1, evJson, ns.decode(evJson), "Morth", "Vigil", crew)
    ns.huntSync(db1, T0 + 7300)
    local fakeRes = ns.decode(ns.toJson({schema = "udl.hunt-result", version = 1, id = "EV-H1", by = "Bone", place = "Ashenvale", title = "Guild hunt: Ashenvale", from = T0, to = T0 + 7200, at = T0 + 7400, kills = 999, hunters = 50, top = "Bone:999"}))
    local kBad = ns.receiveHunt(db1, fakeRes, "Bone", crew, T0 + 7400)
    check(kBad == nil and db1.guildHunts["EV-H1"].res == nil, "non-maker non-Officer hunt result must be refused")

    local makerRes = ns.decode(ns.toJson({schema = "udl.hunt-result", version = 1, id = "EV-H1", by = "Morth", place = "Ashenvale", title = "Guild hunt: Ashenvale", from = T0, to = T0 + 7200, at = T0 + 7400, kills = 7, hunters = 2, top = "Morth:4;Vigil:3"}))
    check(ns.receiveHunt(db1, makerRes, "Morth", crew, T0 + 7400) == "hunt" and db1.guildHunts["EV-H1"].res.kills == 7, "hunt maker result accepted")

    local offRes = ns.decode(ns.toJson({schema = "udl.hunt-result", version = 1, id = "EV-H1", by = "Rumor", place = "Ashenvale", title = "Guild hunt: Ashenvale", from = T0, to = T0 + 7200, at = T0 + 7410, kills = 9, hunters = 3, top = "Morth:5;Vigil:3;Bone:1"}))
    check(ns.receiveHunt(db1, offRes, "Rumor", crew, T0 + 7410) == "hunt" and db1.guildHunts["EV-H1"].res.kills == 9, "Officer result accepted")

    -- (b) Early result before hunt event arrives waits (not in guildHunts or chronicle), survives reload, replays on event arrival
    local db2 = {events = {}, signups = {}}
    local kWait = ns.receiveHunt(db2, makerRes, "Morth", crew, T0 + 7400)
    local kWaitBad = ns.receiveHunt(db2, fakeRes, "Bone", crew, T0 + 7400)
    check(kWait == "hunt-waiting" and kWaitBad == "hunt-waiting", "early hunt results wait until hunt event arrives, got " .. tostring(kWait))
    check(db2.guildHunts == nil or db2.guildHunts["EV-H1"] == nil, "waiting hunt result must not appear in guildHunts")
    check(#ns.huntChronicle(db2, T0 - 100, T0 + 86400, T0 + 7500) == 0, "waiting hunt result must not appear in War Chronicle")
    -- Survives reload (mendSaved)
    ns.mendSaved(db2)
    check(db2.waitingHuntResults and next(db2.waitingHuntResults) ~= nil, "waitingHuntResults must survive mendSaved")
    -- Event arrives -> valid maker result applied, invalid Bone result dropped
    ns.receiveCalendar(db2, evJson, ns.decode(evJson), "Morth", "Vigil", crew)
    ns.huntSync(db2, T0 + 7450)
    check(db2.guildHunts["EV-H1"] and db2.guildHunts["EV-H1"].res and db2.guildHunts["EV-H1"].res.kills == 7,
        "valid waiting hunt result must apply once hunt arrives (and bogus Bone result dropped)")

    -- (c) huntSpeaker picks only maker or Officer, never a non-maker Squire
    local h1 = db1.guildHunts["EV-H1"]
    h1.lists = {vigil = {by = "Vigil", kills = {{e = "foe", t = T0 + 10}}}}
    check(ns.huntSpeaker(h1, "Vigil", function() return true end, crew) == false, "non-maker Squire must not be huntSpeaker")
    check(ns.huntSpeaker(h1, "Morth", function() return true end, crew) == true, "online hunt maker is huntSpeaker")
    check(ns.huntSpeaker(h1, "Rumor", function(n) return n ~= "Morth" end, crew) == true, "online Officer is huntSpeaker when maker offline")
end)

-- 4. Dungeon Mastery grows only from confirmed guildmate runs; existing saved counts stay
runCheck("dungeon_mastery_confirmed_runs_only", function()
    local ns = panel.ns
    local T0 = 1800000000
    local crew = {Rumor = {rank = "Inner Council", seat = "Officer"}, Morth = {rank = "Knight"}, Vigil = {rank = "Squire"}, Bone = {rank = "Recruit"}}
    local d = {ui = {}, pve = {mastery = {seeded = true, list = {Deadmines = {n = 4, starts = {T0 - 50000}}}}}}
    -- Existing saved count stays
    check(ns.masteryBook(d).Deadmines.n == 4, "existing mastery count stays")
    -- Self-reported udl.mastery cannot grow count (and causes no error)
    local kind = ns.receivePve(d, "", ns.decode(ns.toJson({schema = "udl.mastery", version = 1, by = "Bone", at = T0, list = {"Deadmines~60~" .. T0, "Scholomance~15~" .. T0}})), "Bone", "Rumor", crew, T0)
    check(kind == "pve", "legacy udl.mastery accepted without error")
    check(ns.masteryBook(d).Deadmines.n == 4 and ns.masteryBook(d).Scholomance == nil,
        "udl.mastery must not raise mastery counts: Deadmines=" .. tostring(ns.masteryBook(d).Deadmines.n))
    -- Single unconfirmed run does not raise mastery
    ns.receiveRun(d, {by = "Bone", place = "The Deadmines", kind = "party", minutes = 40, bosses = {"Edwin VanCleef"}, with = {"Vigil"}, start = T0}, "Bone", crew, T0 + 10)
    check(ns.masteryBook(d).Deadmines.n == 4, "unconfirmed single-member run must not raise mastery")
    -- Second guildmate confirming the run raises mastery by 1
    ns.receiveRun(d, {by = "Vigil", place = "The Deadmines", kind = "party", minutes = 41, bosses = {"Edwin VanCleef"}, with = {"Bone"}, start = T0 + 5}, "Vigil", crew, T0 + 20)
    check(ns.masteryBook(d).Deadmines.n == 5, "confirmed 2-member guild run raises mastery to 5")
end)

if #failures > 0 then
    io.write(string.format("\nPvE and events audit FAILED (%d passed, %d failed):\n", passed, #failures))
    for _, f in ipairs(failures) do io.write("  - " .. f .. "\n") end
    os.exit(1)
end
io.write(string.format("\nPvE and events audit passed: %d checks.\n", passed))

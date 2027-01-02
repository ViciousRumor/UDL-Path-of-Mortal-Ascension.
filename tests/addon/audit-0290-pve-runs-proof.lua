-- Regression suite for PvE runs, dungeon mastery, Draft clears, medals, proof matching, and witness matching.
-- Run from repository root: lua5.1 tests/addon/audit-0290-pve-runs-proof.lua
-- Synthetic guild data only.

local h = assert(io.open("tests/addon/panel.lua", "rb"), "run from repository root")
local src = h:read("*a"):gsub("\r\n", "\n")
h:close()
local cut = assert(src:find("local vigil, morth, rumor = newClient", 1, true), "panel client factory missing")
local newClient = assert(loadstring(src:sub(1, cut - 1) .. "return newClient"))()

local passed, failed = 0, {}
local function check(cond, msg)
    if not cond then error(msg or "check failed", 2) end
end
local function test(name, fn)
    local ok, err = pcall(fn)
    if ok then
        passed = passed + 1
        io.write(string.format("[PASS] %s\n", name))
    else
        failed[#failed + 1] = {name = name, err = tostring(err)}
        io.write(string.format("[FAIL] %s -> %s\n", name, tostring(err)))
    end
    io.flush()
end

local function makeRoster(names)
    local r = {}
    for _, n in ipairs(names) do
        r[n] = {rank = "Squire", online = true}
    end
    return r
end

local function setEnvClock(env, nowRef)
    env.time = function() return nowRef.t end
    env.GetServerTime = function() return nowRef.t end
end

local function makeRunReport(ns, by, place, bosses, with, start, minutes, now, bossAt)
    local rc = {
        place = place,
        kind = "party",
        start = start,
        ended = start + minutes * 60,
        minutes = minutes,
        deaths = 0,
        bosses = bosses,
        bossAt = bossAt,
        with = with,
    }
    return ns.decode(ns.buildRun(by, rc, now))
end

-- 1. Continuing run must carry deaths from 0-boss intermediate visits and prevent Nobody fell.
test("continued_run_middle_visit_death", function()
    local c = newClient("Alpha")
    local env, ns, pe, G = c.env, c.ns, c.ns.panelEnv, c.ns.panel
    local db = pe.db
    local clock = {t = 1765600000}
    setEnvClock(env, clock)
    ns.setFeature(db.ui, "medals", true)
    env.UnitLevel = function() return 24 end
    env.UnitExists = function(u) return u == "party1" end
    env.UnitIsDeadOrGhost = function() return false end
    env.UnitIsFeignDeath = function() return false end
    G.instanceKind = function() return "party" end
    G.inCombat = false

    -- Visit 1: kills first boss, 0 deaths
    ns.runStart(db, clock.t, "Blackfathom Deeps", "party", {"Beta"})
    ns.runBoss(db, "Ghamoo-ra", clock.t + 120)
    clock.t = clock.t + 300
    local r1 = ns.runEnd(db, clock.t)
    check(r1 and not r1.fell, "visit 1 clean")

    -- Visit 2: 0 bosses, 1 death
    clock.t = clock.t + 200
    ns.runStart(db, clock.t, "Blackfathom Deeps", "party", {"Beta"})
    ns.runDeath(db)
    clock.t = clock.t + 240
    local r2 = ns.runEnd(db, clock.t)
    check(r2 and r2.deaths == 1 and #r2.bosses == 0, "visit 2 has 0 bosses and 1 death")

    -- Visit 3: returns within 2 hours and kills final boss
    clock.t = clock.t + 200
    local run3 = ns.runStart(db, clock.t, "Blackfathom Deeps", "party", {"Beta"})
    G.mdTick()
    ns.runBoss(db, "Aku'mai", clock.t + 120)
    G.mdBoss("Aku'mai")
    clock.t = clock.t + 180
    G.mdTick()
    local fellCount = ns.medals(db).n.fell or 0
    check(fellCount == 0, "Nobody fell must not be awarded after death in 0-boss middle visit, got " .. tostring(fellCount))
    local r3 = ns.runEnd(db, clock.t)
    check(r3 and r3.fell == true, "final recap must preserve fell = true from 0-boss middle visit")

    -- Contrast: clean 3-visit run with 0 deaths in middle visit awards Nobody fell
    local c2 = newClient("Alpha")
    local env2, ns2, pe2, G2 = c2.env, c2.ns, c2.ns.panelEnv, c2.ns.panel
    local db2 = pe2.db
    local clk2 = {t = 1765700000}
    setEnvClock(env2, clk2)
    ns2.setFeature(db2.ui, "medals", true)
    env2.UnitLevel = function() return 24 end
    env2.UnitExists = function(u) return u == "party1" end
    env2.UnitIsDeadOrGhost = function() return false end
    env2.UnitIsFeignDeath = function() return false end
    G2.instanceKind = function() return "party" end
    G2.inCombat = false

    ns2.runStart(db2, clk2.t, "Blackfathom Deeps", "party", {"Beta"})
    ns2.runBoss(db2, "Ghamoo-ra", clk2.t + 120)
    clk2.t = clk2.t + 300
    ns2.runEnd(db2, clk2.t)

    clk2.t = clk2.t + 200
    ns2.runStart(db2, clk2.t, "Blackfathom Deeps", "party", {"Beta"})
    clk2.t = clk2.t + 240
    ns2.runEnd(db2, clk2.t)

    clk2.t = clk2.t + 200
    ns2.runStart(db2, clk2.t, "Blackfathom Deeps", "party", {"Beta"})
    G2.mdTick()
    ns2.runBoss(db2, "Aku'mai", clk2.t + 120)
    G2.mdBoss("Aku'mai")
    clk2.t = clk2.t + 180
    G2.mdTick()
    check((ns2.medals(db2).n.fell or 0) == 1, "clean 3-visit run must still award Nobody fell")
end)

-- 2. Immediate logout after final boss with recorded player death must not award Nobody fell.
test("nobody_fell_logout_with_death", function()
    local c = newClient("Alpha")
    local env, ns, pe, G = c.env, c.ns, c.ns.panelEnv, c.ns.panel
    local db = pe.db
    local clock = {t = 1765600000}
    setEnvClock(env, clock)
    ns.setFeature(db.ui, "medals", true)
    env.UnitLevel = function() return 20 end
    env.UnitExists = function(u) return u == "party1" end
    env.UnitIsDeadOrGhost = function() return false end
    env.UnitIsFeignDeath = function() return false end
    G.instanceKind = function() return "party" end
    G.inCombat = false

    local run = ns.runStart(db, clock.t, "Deadmines", "party", {"Beta"})
    G.mdTick() -- sets run.mdSaw = true
    check(run.mdSaw == true, "mdSaw must be recorded")
    clock.t = clock.t + 300
    ns.runBoss(db, "Edwin VanCleef", clock.t)
    G.mdBoss("Edwin VanCleef")
    ns.runDeath(db)
    clock.t = clock.t + 5
    run.ended = clock.t
    G.instanceKind = function() return nil end
    G.finishRun()
    check((ns.medals(db).n.fell or 0) == 0, "Nobody fell must not be awarded when run.deaths > 0 on immediate exit")
end)

-- 3. Two distinct guild parties clearing within 10 minutes each earn Dungeon Mastery clear credit.
test("mastery_distinct_parties", function()
    local c = newClient("Alpha")
    local env, ns, pe = c.env, c.ns, c.ns.panelEnv
    local db = pe.db
    local t0 = 1765600000
    local roster = makeRoster({"Alpha", "Beta", "Gamma", "Delta"})

    -- Party 1: Alpha + Beta
    local r1a = makeRunReport(ns, "Alpha", "Deadmines", {"Edwin VanCleef"}, {"Beta"}, t0, 20, t0 + 1200)
    local r1b = makeRunReport(ns, "Beta", "Deadmines", {"Edwin VanCleef"}, {"Alpha"}, t0 + 10, 20, t0 + 1210)
    check(ns.receiveRun(db, r1a, "Alpha", roster, t0 + 1300) == "run-waiting", "p1 first waits")
    check(ns.receiveRun(db, r1b, "Beta", roster, t0 + 1300) == "run", "p1 second confirms")

    -- Party 2: Gamma + Delta starting 120s later
    local r2a = makeRunReport(ns, "Gamma", "Deadmines", {"Edwin VanCleef"}, {"Delta"}, t0 + 120, 18, t0 + 1200)
    local r2b = makeRunReport(ns, "Delta", "Deadmines", {"Edwin VanCleef"}, {"Gamma"}, t0 + 130, 18, t0 + 1210)
    check(ns.receiveRun(db, r2a, "Gamma", roster, t0 + 1300) == "run-waiting", "p2 first waits")
    check(ns.receiveRun(db, r2b, "Delta", roster, t0 + 1300) == "run", "p2 second confirms")

    local book = ns.masteryBook(db)
    check(book["Deadmines"] and book["Deadmines"].n == 2,
        "two distinct parties within 10 minutes must earn 2 mastery clears, got " .. tostring(book["Deadmines"] and book["Deadmines"].n))

    -- Re-reporting the same party within 600s does not double-count
    ns.masteryAdd(db, "Deadmines", {"Edwin VanCleef"}, 1, t0 + 200, {Alpha = true, Beta = true})
    check(book["Deadmines"].n == 2, "same party within 600s must not double-count")

    -- Seeding from guildRuns on a fresh db preserves both distinct parties
    local dbSeed = {ui = {}, guildRuns = db.guildRuns}
    local bookSeed = ns.masteryBook(dbSeed)
    check(bookSeed["Deadmines"] and bookSeed["Deadmines"].n == 2,
        "seeding mastery from guildRuns must credit both distinct parties, got " .. tostring(bookSeed["Deadmines"] and bookSeed["Deadmines"].n))
end)

-- 4. Short empty visit must not absorb a later non-overlapping completed run.
test("non_overlapping_visit_not_merged", function()
    local c = newClient("Alpha")
    local ns, pe = c.ns, c.ns.panelEnv
    local db = pe.db
    local t0 = 1765600000
    local roster = makeRoster({"Alpha", "Beta"})

    -- Empty 4-min visit at t0 (ends at t0 + 240)
    local e1 = makeRunReport(ns, "Alpha", "Deadmines", {}, {"Beta"}, t0, 4, t0 + 240)
    local e2 = makeRunReport(ns, "Beta", "Deadmines", {}, {"Alpha"}, t0 + 5, 4, t0 + 245)
    check(ns.receiveRun(db, e1, "Alpha", roster, t0 + 300) == "run-waiting", "empty first waits")
    check(ns.receiveRun(db, e2, "Beta", roster, t0 + 300) == "run", "empty second confirms")

    -- Separate 29-min completed run starting at t0 + 420 (no time overlap)
    local bosses = {"Rhahk'Zor", "Sneed", "Gilnid", "Captain Greenskin", "Mr. Smite", "Cookie", "Edwin VanCleef"}
    local f1 = makeRunReport(ns, "Alpha", "Deadmines", bosses, {"Beta"}, t0 + 420, 29, t0 + 2160)
    local f2 = makeRunReport(ns, "Beta", "Deadmines", bosses, {"Alpha"}, t0 + 425, 29, t0 + 2165)
    check(ns.receiveRun(db, f1, "Alpha", roster, t0 + 2200) == "run-waiting", "full first must wait separately")
    check(ns.receiveRun(db, f2, "Beta", roster, t0 + 2200) == "run", "full second confirms separately")

    check(#(db.guildRuns or {}) == 2, "must have 2 separate confirmed runs, got " .. tostring(#(db.guildRuns or {})))
    local newest = db.guildRuns[1]
    check(newest.start == t0 + 420 and newest.minutes == 29 and #newest.bosses == 7,
        "completed run must keep its own start, duration, and bosses")
end)

-- 5. Partial dungeon run without final boss gives no Draft clear points; synthetic omit-place test preserved.
test("draft_requires_final_boss", function()
    local c = newClient("Alpha")
    local env, ns, pe = c.env, c.ns, c.ns.panelEnv
    local db = pe.db
    local week = ns.mondayWeek(env.time())
    local start = ns.mondayStart(week) + 3600
    local now = start + 1800
    local roster = makeRoster({"Alpha", "Beta", "Gamma"})

    -- Corroborated first-boss-only run in Deadmines
    local rA = makeRunReport(ns, "Alpha", "Deadmines", {"Rhahk'Zor"}, {"Beta"}, start, 10, now)
    local rB = makeRunReport(ns, "Beta", "Deadmines", {"Rhahk'Zor"}, {"Alpha"}, start, 10, now)
    check(ns.receiveRun(db, rA, "Alpha", roster, now) == "run-waiting", "partial first waits")
    check(ns.receiveRun(db, rB, "Beta", roster, now) == "run", "partial second confirms")
    check(ns.draftPoints(db, "Alpha", week) == 0 and ns.draftPoints(db, "Beta", week) == 0,
        "first boss alone must award 0 Draft clear points")

    -- Direct scribeNote with place/bosses missing final boss awards 0 clears
    local dbDirect = {ui = {}}
    ns.scribeNote(dbDirect, "run", {place = "Deadmines", bosses = {"Rhahk'Zor"}, with = {"Alpha", "Beta"}}, "Alpha", start)
    check(ns.draftPoints(dbDirect, "Alpha", week) == 0, "direct partial run must award 0 Draft clear points")

    -- Synthetic scribeNote omitting place/bosses still awards +3
    local dbSynth = {ui = {}}
    ns.scribeNote(dbSynth, "run", {with = {"Alpha", "Beta"}}, "Alpha", start)
    check(ns.draftPoints(dbSynth, "Alpha", week) == 3 and ns.draftPoints(dbSynth, "Beta", week) == 3,
        "synthetic run without place/bosses must still award +3 Draft points")

    -- Later corroborated final boss on the same run credits +3 once
    local rA2 = makeRunReport(ns, "Alpha", "Deadmines", {"Rhahk'Zor", "Edwin VanCleef"}, {"Beta", "Gamma"}, start, 25, now + 900)
    local rB2 = makeRunReport(ns, "Beta", "Deadmines", {"Rhahk'Zor", "Edwin VanCleef"}, {"Alpha", "Gamma"}, start, 25, now + 900)
    local rG2 = makeRunReport(ns, "Gamma", "Deadmines", {"Rhahk'Zor", "Edwin VanCleef"}, {"Alpha", "Beta"}, start, 25, now + 910)
    ns.receiveRun(db, rA2, "Alpha", roster, now + 950)
    ns.receiveRun(db, rB2, "Beta", roster, now + 950)
    ns.receiveRun(db, rG2, "Gamma", roster, now + 950)
    check(ns.draftPoints(db, "Alpha", week) == 3 and ns.draftPoints(db, "Beta", week) == 3,
        "corroborating final boss later must award +3 Draft clear points once")
end)

-- 6. Boss kill timestamps and ended time are preserved through runEnd, buildRun, and receiveRun.
test("run_boss_timestamps_preserved", function()
    local c = newClient("Alpha")
    local env, ns, pe = c.env, c.ns, c.ns.panelEnv
    local db = pe.db
    local t0 = 1765600000
    local roster = makeRoster({"Alpha", "Beta"})

    ns.runStart(db, t0, "Deadmines", "party", {"Beta"})
    ns.runBoss(db, "Rhahk'Zor", t0 + 300)
    ns.runBoss(db, "Edwin VanCleef", t0 + 1200)
    local rc = ns.runEnd(db, t0 + 1260)
    check(rc.ended == t0 + 1260, "runEnd must preserve ended timestamp")
    check(type(rc.bossAt) == "table" and rc.bossAt["Edwin VanCleef"] == t0 + 1200,
        "runEnd must preserve per-boss kill timestamps")

    local decoded = ns.decode(ns.buildRun("Alpha", rc, t0 + 1260))
    check(decoded.ended == t0 + 1260, "buildRun must serialize ended timestamp")
    check(decoded.bossAt == nil and type(decoded.bossTimes) == "table" and decoded.bossTimes["Edwin VanCleef"] == t0 + 1200,
        "buildRun must serialize bossTimes map")

    local other = ns.decode(ns.buildRun("Beta", {place = "Deadmines", kind = "party", start = t0 + 10, ended = t0 + 1260,
        minutes = 21, deaths = 0, bosses = {"Rhahk'Zor", "Edwin VanCleef"}, bossAt = {["Rhahk'Zor"] = t0 + 302, ["Edwin VanCleef"] = t0 + 1201},
        with = {"Alpha"}}, t0 + 1260))
    check(ns.receiveRun(db, decoded, "Alpha", roster, t0 + 1300) == "run-waiting", "first waits")
    check(ns.receiveRun(db, other, "Beta", roster, t0 + 1300) == "run", "second confirms")
    local g = db.guildRuns[1]
    check(g.ended == t0 + 1260 and type(g.bossAt) == "table" and g.bossAt["Edwin VanCleef"] == t0 + 1200,
        "receiveRun must keep ended and bossAt on confirmed guild run")
end)

-- 7. Run proof matching uses exact rc.ended instead of start + minutes*60 + 60.
test("run_proof_exact_ended", function()
    local c = newClient("Alpha")
    local ns = c.ns
    local db = {proofs = {}}
    local t0 = 1765600000
    ns.runStart(db, t0, "Deadmines", "party", {"Beta"})
    ns.runBoss(db, "Edwin VanCleef", t0 + 100)
    local rc = ns.runEnd(db, t0 + 155) -- 155s -> minutes = 3 (180s), ended = t0 + 155
    check(rc.minutes == 3 and rc.ended == t0 + 155, "recap has rounded minutes and exact ended")

    -- Unrelated quest screenshot 10s after rc.ended (still inside t0 + 180 + 60)
    local qShot = ns.newProof(db, {questId = "UDL-I-0002", questName = "Quest", branch = "PvE", character = "Alpha", rank = "Initiate"}, t0 + 165, "jpg", t0 + 165)
    ns.finishProof(db, qShot.id, true)
    check(ns.runProofOf(db, rc) == nil and ns.runProofWord(db, rc) == "None",
        "post-run unrelated quest screenshot must not match ended run")

    -- Explicit run-tagged screenshot still matches
    local rShot = ns.newProof(db, {questId = "run", questName = "Deadmines", branch = "PvE", character = "Alpha", rank = "Initiate", run = rc.start, place = rc.place}, t0 + 170, "jpg", t0 + 170)
    ns.finishProof(db, rShot.id, true)
    check(ns.runProofOf(db, rc) == rShot and ns.runProofWord(db, rc) == "Saved",
        "explicit run-tagged screenshot after run end must match")
end)

-- 8. ns.proofStatus respects db.path.storedAt / explicit since so old Path proofs are not marked Submitted/Verified.
test("proof_status_respects_path_stored_at", function()
    local c = newClient("Alpha")
    local env, ns, pe = c.env, c.ns, c.ns.panelEnv
    local db = pe.db
    local clock = {t = 1765600000}
    setEnvClock(env, clock)

    local qid = "UDL-I-0002"
    ns.storePath(db, {id = "Path-1", rank = "Initiate", picks = true, quests = {qid}})
    clock.t = clock.t + 10
    local oldRec = ns.newProof(db, {questId = qid, questName = "Deed", branch = "PvE", character = "Alpha", rank = "Initiate"}, clock.t, "jpg", clock.t)
    ns.finishProof(db, oldRec.id, true)

    clock.t = clock.t + 100
    ns.storePath(db, {id = "Path-2", rank = "Initiate", picks = true, quests = {qid}})
    clock.t = clock.t + 10
    local newRec = ns.newProof(db, {questId = qid, questName = "Deed", branch = "PvE", character = "Alpha", rank = "Initiate"}, clock.t, "jpg", clock.t)
    ns.finishProof(db, newRec.id, true)

    clock.t = clock.t + 10
    db.sentPetitions = {[qid] = true}
    db.sentAt = {[qid] = clock.t}
    check(ns.proofStatus(db, oldRec) == "Captured",
        "old Path proof must remain Captured after sending on new Path, got " .. tostring(ns.proofStatus(db, oldRec)))
    check(ns.proofStatus(db, newRec) == "Submitted",
        "new Path proof must become Submitted, got " .. tostring(ns.proofStatus(db, newRec)))

    db.judgments = {[qid] = {status = "Verified", storedAt = clock.t + 5}}
    check(ns.proofStatus(db, oldRec) == "Captured",
        "old Path proof must not become Verified for new Path, got " .. tostring(ns.proofStatus(db, oldRec)))
    check(ns.proofStatus(db, newRec) == "Verified",
        "new Path proof must become Verified, got " .. tostring(ns.proofStatus(db, newRec)))
    check(ns.proofStatus({judgments = db.judgments}, oldRec, db.path.storedAt) == "Captured",
        "explicit since argument must guard proofStatus even without db.path")
end)

-- 9. Whole log keeps summary lines and the newest 60 proof lines when proofs exceed 60.
test("log_lines_keeps_newest_proofs", function()
    local c = newClient("Alpha")
    local ns = c.ns
    local t0 = 1765600000
    local db = {
        path = {storedAt = t0, killsBaseline = 10},
        logState = {kills = 30},
        log = {},
        proofs = {},
    }
    for i = 1, 65 do
        local rec = ns.newProof(db, {questId = "UDL-I-0002", questName = "Deed", branch = "PvE", character = "Alpha", rank = "Initiate"}, t0 + i, "jpg", t0 + i)
        rec.file = string.format("Shot_%02d.jpg", i)
        ns.finishProof(db, rec.id, true)
    end
    local lines = ns.logLines(db, "UDL-I-0002", t0)
    local joined = table.concat(lines, "\n")
    check(#lines == 60, "logLines capped at 60 lines, got " .. tostring(#lines))
    check(joined:find("[BL-KILLS]", 1, true) ~= nil, "summary line [BL-KILLS] must be kept")
    check(joined:find("Shot_65.jpg", 1, true) ~= nil, "newest screenshot Shot_65.jpg must be kept")
    check(joined:find("Shot_01.jpg", 1, true) == nil, "oldest screenshot Shot_01.jpg must be trimmed")
end)

-- 10. ns.runText includes a single guildmate companion.
test("run_text_single_guildmate", function()
    local c = newClient("Alpha")
    local ns = c.ns
    local text = ns.runText({place = "Shadowfang Keep", minutes = 25, deaths = 0, bosses = {"Archmage Arugal"}, with = {"Beta"}})
    check(text == "Shadowfang Keep: 25 min, 1 boss, 0 deaths, with Beta",
        "single guildmate must appear in runText, got: " .. tostring(text))
end)

-- 11. Witness matching isolates distinct parties and places.
test("match_for_own_party_and_place", function()
    local c = newClient("Alpha")
    local ns, pe = c.ns, c.ns.panelEnv
    local db = pe.db
    local t0 = 1765600000
    local roster = makeRoster({"Alpha", "Beta", "Gamma", "Delta"})

    -- Party 1: Alpha + Beta in The Deadmines
    local r1a = makeRunReport(ns, "Alpha", "The Deadmines", {"Rhahk'Zor", "Edwin VanCleef"}, {"Beta"}, t0, 15, t0 + 900)
    local r1b = makeRunReport(ns, "Beta", "The Deadmines", {"Rhahk'Zor", "Edwin VanCleef"}, {"Alpha"}, t0 + 5, 15, t0 + 905)
    -- Party 2: Gamma + Delta in The Deadmines at the same time
    local r2a = makeRunReport(ns, "Gamma", "The Deadmines", {"Rhahk'Zor", "Edwin VanCleef"}, {"Delta"}, t0 + 10, 15, t0 + 910)
    local r2b = makeRunReport(ns, "Delta", "The Deadmines", {"Rhahk'Zor", "Edwin VanCleef"}, {"Gamma"}, t0 + 15, 15, t0 + 915)
    -- Different place with Alpha present
    local r3a = makeRunReport(ns, "Alpha", "Shadowfang Keep", {"Edwin VanCleef"}, {"Gamma"}, t0 + 20, 15, t0 + 920)
    local r3b = makeRunReport(ns, "Gamma", "Shadowfang Keep", {"Edwin VanCleef"}, {"Alpha"}, t0 + 25, 15, t0 + 925)

    for _, item in ipairs({
        {r1a, "Alpha"}, {r1b, "Beta"}, {r2a, "Gamma"}, {r2b, "Delta"}, {r3a, "Alpha"}, {r3b, "Gamma"}
    }) do
        ns.receiveRun(db, item[1], item[1].by, roster, t0 + 950)
    end

    local entry = {id = "b001", t = t0 + 800, kind = "boss", zone = "The Deadmines", with = {"Beta"}, data = {name = "Edwin VanCleef"}}
    local matched = ns.matchFor(db, entry, "Alpha")
    check(#matched == 1 and matched[1] == "Beta",
        "must only match Alpha's own Deadmines party (Beta), got: " .. table.concat(matched, ", "))
end)

-- 12. Witness matching excludes early leavers from later bosses across arrival orders.
test("match_for_per_boss_reporters", function()
    local c = newClient("Alpha")
    local ns = c.ns
    local t0 = 1765600000
    local roster = makeRoster({"Alpha", "Beta", "Gamma", "Delta"})

    -- Order A: full-run reports arrive before early-leaver reports
    do
        local db = {ui = {}}
        local fA = makeRunReport(ns, "Alpha", "The Deadmines", {"Rhahk'Zor", "Sneed", "Edwin VanCleef"}, {"Beta", "Gamma", "Delta"}, t0, 20, t0 + 1200)
        local fB = makeRunReport(ns, "Beta", "The Deadmines", {"Rhahk'Zor", "Sneed", "Edwin VanCleef"}, {"Alpha", "Gamma", "Delta"}, t0, 20, t0 + 1200)
        local eG = makeRunReport(ns, "Gamma", "The Deadmines", {"Rhahk'Zor", "Sneed"}, {"Alpha", "Beta", "Delta"}, t0, 10, t0 + 600)
        local eD = makeRunReport(ns, "Delta", "The Deadmines", {"Rhahk'Zor", "Sneed"}, {"Alpha", "Beta", "Gamma"}, t0, 10, t0 + 600)
        for _, r in ipairs({fA, fB, eG, eD}) do ns.receiveRun(db, r, r.by, roster, t0 + 1250) end

        local mEarly = ns.matchFor(db, {id = "b1", t = t0 + 300, kind = "boss", zone = "The Deadmines", data = {name = "Rhahk'Zor"}}, "Alpha")
        local mFinal = ns.matchFor(db, {id = "b2", t = t0 + 1100, kind = "boss", zone = "The Deadmines", data = {name = "Edwin VanCleef"}}, "Alpha")
        check(#mEarly == 3, "early boss must match all 3 companions, got " .. table.concat(mEarly, ", "))
        check(#mFinal == 1 and mFinal[1] == "Beta",
            "final boss must only match Beta (not early leavers), got " .. table.concat(mFinal, ", "))
    end

    -- Order B: early-leaver reports arrive before full-run reports
    do
        local db = {ui = {}}
        local eG = makeRunReport(ns, "Gamma", "The Deadmines", {"Rhahk'Zor", "Sneed"}, {"Alpha", "Beta", "Delta"}, t0, 10, t0 + 600)
        local eD = makeRunReport(ns, "Delta", "The Deadmines", {"Rhahk'Zor", "Sneed"}, {"Alpha", "Beta", "Gamma"}, t0, 10, t0 + 600)
        local fA = makeRunReport(ns, "Alpha", "The Deadmines", {"Rhahk'Zor", "Sneed", "Edwin VanCleef"}, {"Beta", "Gamma", "Delta"}, t0, 20, t0 + 1200)
        local fB = makeRunReport(ns, "Beta", "The Deadmines", {"Rhahk'Zor", "Sneed", "Edwin VanCleef"}, {"Alpha", "Gamma", "Delta"}, t0, 20, t0 + 1200)
        for _, r in ipairs({eG, eD, fA, fB}) do ns.receiveRun(db, r, r.by, roster, t0 + 1250) end

        local mEarly = ns.matchFor(db, {id = "b1", t = t0 + 300, kind = "boss", zone = "The Deadmines", data = {name = "Rhahk'Zor"}}, "Alpha")
        local mFinal = ns.matchFor(db, {id = "b2", t = t0 + 1100, kind = "boss", zone = "The Deadmines", data = {name = "Edwin VanCleef"}}, "Alpha")
        check(#mEarly == 3, "order B early boss must match all 3 companions, got " .. table.concat(mEarly, ", "))
        check(#mFinal == 1 and mFinal[1] == "Beta",
            "order B final boss must only match Beta, got " .. table.concat(mFinal, ", "))
    end

    -- Legacy run without bossReporters falls back to g.reporters
    do
        local db = {guildRuns = {{place = "Stratholme", by = "Beta", start = t0, minutes = 30, bosses = {"Baron Rivendare"}, reporters = {Alpha = true, Beta = true, Gamma = true}}}}
        local mLegacy = ns.matchFor(db, {id = "b3", t = t0 + 1500, kind = "boss", zone = "Stratholme", data = {name = "Baron Rivendare"}}, "Alpha")
        check(#mLegacy == 2 and mLegacy[1] == "Beta" and mLegacy[2] == "Gamma", "legacy run fallback must preserve reporters")
    end
end)

io.write(string.format("\naudit-0290-pve-runs-proof: %d passed, %d failed\n", passed, #failed))
if #failed > 0 then os.exit(1) end

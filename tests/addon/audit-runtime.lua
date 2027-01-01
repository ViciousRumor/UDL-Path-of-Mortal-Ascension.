-- Runtime checks: After the fight capacity, early withdrawal save repair,
-- single server clock for dungeon runs, Streamer mode pulse masking, and
-- Race/Contest Night alt-aware winner readiness.
-- Run from repository root: lua5.1 tests/addon/audit-runtime.lua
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

local function setClocks(c, localTs, serverTs)
    c.env.time = function() return localTs end
    c.env.GetServerTime = function() return serverTs end
    c.env.GetTime = function() return localTs end
end

local BASE = 1798761600 -- 2026-12-31 00:00:00 UTC

-- 1. After the fight: own answers never capped; guildmate >= 40 fights in 24h;
-- 1 member sending 80 fights does not evict 5 fights from another member;
-- no names or IDs stored; one vote per member per fight still holds.
test("after_fight_evening_capacity_and_fair_eviction", function()
    local c = newClient("Vigil")
    local ns, db, roster = c.ns, c.ns.panelEnv.db, c.ns.panelEnv.roster
    setClocks(c, BASE, BASE)

    -- 12 fights, 50 minutes apart, from you (own) and from a guildmate (Morth).
    for i = 1, 12 do
        local ts = BASE + (i - 1) * 3000
        setClocks(c, ts, ts)
        local ownJ = ns.toJson({schema = "udl.after", version = 1, by = "Vigil", at = ts,
            pid = "n:vigil", place = "OwnField-" .. i, ended = ts - 60, well = 1, wrong = 1})
        local okOwn, whyOwn = ns.receive(db, ownJ, "Vigil", "Vigil", roster)
        check(okOwn == "pve", "own fight " .. i .. " refused: " .. tostring(whyOwn))

        local mateJ = ns.toJson({schema = "udl.after", version = 1, by = "Morth", at = ts,
            pid = "n:morth", place = "MateField-" .. i, ended = ts - 60, well = 2, wrong = 2})
        local okMate, whyMate = ns.receive(db, mateJ, "Morth", "Vigil", roster)
        check(okMate == "pve", "guildmate fight " .. i .. " refused: " .. tostring(whyMate))
    end

    -- Guildmate can send answers for at least 40 different fights in 24 hours.
    local c40 = newClient("Vigil")
    local ns40, db40, roster40 = c40.ns, c40.ns.panelEnv.db, c40.ns.panelEnv.roster
    for i = 1, 40 do
        local ts = BASE + (i - 1) * 2000
        setClocks(c40, ts, ts)
        local j = ns40.toJson({schema = "udl.after", version = 1, by = "Morth", at = ts,
            pid = "n:morth", place = "BgDay-" .. i, ended = ts - 30, well = 1, wrong = 2})
        local ok, why = ns40.receive(db40, j, "Morth", "Vigil", roster40)
        check(ok == "pve", "guildmate fight " .. i .. " of 40 refused: " .. tostring(why))
    end

    -- One member sending 80 fights does not remove 5 fights from another member.
    local cFlood = newClient("Vigil")
    local nsF, dbF, rosterF = cFlood.ns, cFlood.ns.panelEnv.db, cFlood.ns.panelEnv.roster
    setClocks(cFlood, BASE, BASE)
    for i = 1, 5 do
        local j = nsF.toJson({schema = "udl.after", version = 1, by = "Morth", at = BASE - 10,
            pid = "n:morth", place = "RealBg-" .. i, ended = BASE - 200, well = 1, wrong = 1})
        check(nsF.receive(dbF, j, "Morth", "Vigil", rosterF) == "pve", "seed fight " .. i)
    end
    for i = 1, 80 do
        local j = nsF.toJson({schema = "udl.after", version = 1, by = "Bone", at = BASE,
            pid = "n:bone", place = "FloodBg-" .. i, ended = BASE + 100 + i, well = 1, wrong = 2})
        nsF.receive(dbF, j, "Bone", "Vigil", rosterF)
    end
    local total, realLeft = 0, 0
    for _, e in pairs(dbF.pve.after or {}) do
        total = total + 1
        check(e.pid == nil and e.name == nil and e.by == nil, "no names or IDs kept in db.pve.after")
        if tostring(e.place):find("^RealBg%-") then realLeft = realLeft + 1 end
    end
    check(total <= nsF.AFTER_MOST, "after list exceeded cap: " .. total)
    check(realLeft == 5, "all 5 fights from Morth must survive 80-fight flood, got " .. realLeft)
end)

-- 2. Saved data repair keeps early withdrawal rows in db.seals across login mendSaved,
-- so the proposal stays withdrawn when it arrives later; truly broken rows are dropped.
test("mend_saved_keeps_early_seal_withdrawal", function()
    local c = newClient("Rumor")
    local ns, db, roster = c.ns, c.ns.panelEnv.db, c.ns.panelEnv.roster
    setClocks(c, BASE, BASE)
    roster["Oath"] = {rank = "Inner Council", seat = "Officer", online = true}
    roster["Rumor"].seat = "Arch Lich"

    local prop = ns.buildConductWarning({member = "Morth", reason = "Early withdrawal test",
        reference = "REF-1", by = "Oath", clock = BASE})
    -- Oath proposes locally to obtain the real proposal JSON and its fingerprint key.
    local oathDb = {}
    local sealJson = ns.seal(oathDb, prop, {"Rumor", "Oath"}, "Oath", roster)
    local key = next(oathDb.seals)
    check(type(key) == "string" and key ~= "", "proposal key created")
    local withdraw = ns.buildWithdraw(key, "Oath", BASE)

    -- Withdrawal arrives before proposal.
    local k1, why1 = ns.receive(db, withdraw, "Oath", "Rumor", roster)
    check(k1 == "seal-withdrawn", "early withdrawal accepted, got " .. tostring(k1) .. " / " .. tostring(why1))
    check(db.seals and db.seals[key] and db.seals[key].withdrawn == "Oath", "early withdrawal stored")

    -- Add truly broken seal rows alongside it.
    db.seals["broken-empty"] = {sealers = {}}
    db.seals["broken-bad-json"] = {json = 42, sealers = {}}

    -- Simulate login repair.
    local mended = ns.mendSaved(db)
    check(mended == db, "mendSaved returned db")
    check(db.seals[key] ~= nil and type(db.seals[key].withdrawn) == "string",
        "mendSaved dropped valid early withdrawal row from db.seals")
    check(db.seals["broken-empty"] == nil, "broken empty seal row must be dropped")
    check(db.seals["broken-bad-json"] == nil, "broken non-string json seal row must be dropped")

    -- Proposal arrives after reload: must stay withdrawn.
    local k2, why2 = ns.receive(db, sealJson, "Oath", "Rumor", roster)
    check(k2 == nil and tostring(why2) == "this proposal was withdrawn"
        and db.seals[key] and db.seals[key].withdrawn == "Oath",
        "proposal arriving after mendSaved must stay withdrawn, got " .. tostring(k2) .. " / " .. tostring(why2))
end)

-- 3. Single server clock for dungeon runs: PC clock 15 min behind and 15 min ahead of realm.
test("run_single_server_clock_behind_and_ahead", function()
    for _, skew in ipairs({-900, 900}) do
        local label = skew < 0 and "behind15m" or "ahead15m"
        local c = newClient("Vigil")
        local env, ns, pe, G = c.env, c.ns, c.ns.panelEnv, c.ns.panel
        local db = pe.db
        local serverT = BASE + 3600
        setClocks(c, serverT + skew, serverT)

        -- Set up an active Race Night event on server clock starting 2 minutes before entry.
        local raceId = "EV-clock-" .. label
        local raceFrom, raceTo = serverT - 120, serverT + 3600
        db.events = db.events or {}
        db.signups = db.signups or {}
        db.events[raceId] = {
            id = raceId, kind = ns.RACE_KIND, place = "The Deadmines",
            from = raceFrom, to = raceTo, startsAt = ns.timestamp(raceFrom),
            ends = ns.timestamp(raceTo), organizer = "Rumor", size = 40
        }
        db.signups[raceId] = {vigil = {name = "Vigil", status = "Coming"}}

        -- Enter Deadmines with guildmate Morth.
        env.IsInInstance = function() return true, "party" end
        env.GetInstanceInfo = function() return "The Deadmines", "party" end
        env.GetNumGroupMembers = function() return 2 end
        env.IsInGroup = function() return true end
        env.UnitExists = function(u) return u == "player" or u == "party1" end
        env.UnitName = function(u) return u == "party1" and "Morth" or "Vigil" end
        env.UnitIsDeadOrGhost = function() return false end

        G.trackRun()
        local a = ns.runs(db).active
        check(a ~= nil, label .. ": run started")
        check(a.start == serverT, label .. ": run.start must be server time")

        -- 5 minutes later: kill first boss.
        serverT = serverT + 300
        setClocks(c, serverT + skew, serverT)
        G.onRunEvent("BOSS_KILL", 1, "Rhahk'Zor")
        check(#a.bosses == 1, label .. ": first boss recorded")
        check(a.bosses[1].at == serverT and a.bosses[1].at >= a.start,
            string.format("%s: boss.at (%s) must equal serverT (%s) >= start (%s)",
                label, tostring(a.bosses[1].at), tostring(serverT), tostring(a.start)))

        -- Minutes shown in Runs view, Start run status, and Current run tracker must all be 5 min.
        G.openWindow()
        G.openView("runs")
        G.refreshRuns()
        local runFound = false
        for _, w in ipairs(env.frames or {}) do
            if w.kind == "FontString" and type(w.text) == "string" and w.text:find("5 min so far", 1, true) then
                runFound = true
                break
            end
        end
        check(runFound, label .. ": refreshRuns must show 5 min so far")
        local stLine = G.startRunStatus() or ""
        check(stLine:find("5 min", 1, true) ~= nil,
            label .. ": startRunStatus minutes wrong: " .. tostring(stLine))
        local trDef = G.TRACKER_BY and G.TRACKER_BY.run
        local trRows = trDef and trDef.lines(db, env.time()) or {}
        check(trRows[1] and tostring(trRows[1][1]):find("5 min", 1, true) ~= nil,
            label .. ": Current run tracker minutes wrong: " .. tostring(trRows[1] and trRows[1][1]))

        -- Logout inside dungeon and come back 10 minutes later (under 30-min RUN_AWAY rule).
        G.leaveNow()
        check(a.out == serverT, label .. ": run.out must be server time, got " .. tostring(a.out) .. " expected " .. tostring(serverT))
        serverT = serverT + 600 -- 10 min away (should NOT end run)
        setClocks(c, serverT + skew, serverT)
        G.trackRun()
        check(ns.runs(db).active == a and a.out == nil,
            label .. ": 10-min logout must keep run open (30-min rule broke under clock skew)")

        -- Kill final boss 5 minutes later (15 min into run, 17 min after raceFrom = 1020s).
        serverT = serverT + 300
        setClocks(c, serverT + skew, serverT)
        G.onRunEvent("BOSS_KILL", 2, "Edwin VanCleef")
        check(#a.bosses == 2 and a.bosses[2].at == serverT,
            label .. ": final boss.at must equal server time")

        -- Leave dungeon: finishes run (20 min) and posts Race Night result (1320s, not double-shifted!).
        env.IsInInstance = function() return false, "none" end
        env.GetInstanceInfo = function() return "Westfall", "none" end
        G.trackRun()
        local rc = ns.runs(db).list[1]
        check(rc ~= nil and rc.minutes == 20,
            label .. ": recap minutes must be 20, got " .. tostring(rc and rc.minutes))
        local outRow = ns.pvePart(db, "nightout")["race" .. raceId]
        check(outRow ~= nil and type(outRow.fields) == "table", label .. ": Race Night result must be queued")
        check(outRow.fields.secs == 1320,
            string.format("%s: Race Night secs must be 1320 (no double shift), got %s",
                label, tostring(outRow.fields.secs)))

        -- Logout > 30 minutes rule: start a new run, log out, return 35 min later -> ends at logout time.
        env.IsInInstance = function() return true, "party" end
        env.GetInstanceInfo = function() return "The Deadmines", "party" end
        G.trackRun()
        local a2 = ns.runs(db).active
        serverT = serverT + 300 -- 5 min in
        setClocks(c, serverT + skew, serverT)
        G.leaveNow()
        serverT = serverT + 2100 -- 35 min away (> 1800s RUN_AWAY)
        setClocks(c, serverT + skew, serverT)
        G.trackRun()
        local rc2 = ns.runs(db).list[1]
        check(rc2 and rc2.start == a2.start and rc2.minutes == 5,
            label .. ": >30m logout must close run at 5 min, got " .. tostring(rc2 and rc2.minutes))
    end

    -- Two members with opposite PC clock skew (-15 min and +15 min) confirm the same guild run.
    local cA = newClient("Vigil")
    local cB = newClient("Morth")
    local serverStart = BASE + 10000
    setClocks(cA, serverStart - 900, serverStart)
    setClocks(cB, serverStart + 900, serverStart)

    local function simRun(c, mate, skew)
        local env, ns, pe, G = c.env, c.ns, c.ns.panelEnv, c.ns.panel
        env.IsInInstance = function() return true, "party" end
        env.GetInstanceInfo = function() return "Shadowfang Keep", "party" end
        env.GetNumGroupMembers = function() return 2 end
        env.IsInGroup = function() return true end
        env.UnitExists = function(u) return u == "player" or u == "party1" end
        env.UnitName = function(u) return u == "party1" and mate or pe.me end
        env.UnitIsDeadOrGhost = function() return false end
        G.trackRun()
        local tBoss = serverStart + 360
        setClocks(c, tBoss + skew, tBoss)
        G.onRunEvent("BOSS_KILL", 1, "Archmage Arugal")
        local tEnd = serverStart + 600
        setClocks(c, tEnd + skew, tEnd)
        local rc = ns.runEnd(pe.db, G.serverNow())
        return ns.buildRun(pe.me, rc, G.serverNow())
    end
    local jA = simRun(cA, "Morth", -900)
    local jB = simRun(cB, "Vigil", 900)

    local cObs = newClient("Rumor")
    setClocks(cObs, serverStart + 600 + 900, serverStart + 600)
    local nsO, dbO, rosterO = cObs.ns, cObs.ns.panelEnv.db, cObs.ns.panelEnv.roster
    check(nsO.receive(dbO, jA, "Vigil", "Rumor", rosterO) == "run-waiting", "first run report waits")
    check(nsO.receive(dbO, jB, "Morth", "Rumor", rosterO) == "run",
        "second member with opposite 15m PC skew must confirm the same run")
    check(#(dbO.guildRuns or {}) == 1, "confirmed guild run stored once")

    -- Upgrading an already-open 0.287.0 run (no clock field, stored on PC clock) must not break.
    local cUp = newClient("Vigil")
    local envU, nsU, peU, GU = cUp.env, cUp.ns, cUp.ns.panelEnv, cUp.ns.panel
    local srvU = BASE + 20000
    local skewU = -900
    setClocks(cUp, srvU + skewU, srvU)
    -- Old 0.287.0 run started 5 minutes ago on PC clock, no clock field.
    nsU.runs(peU.db).active = {
        place = "The Deadmines", kind = "party", start = (srvU + skewU) - 300,
        bosses = {{name = "Rhahk'Zor", at = (srvU + skewU) - 120}}, deaths = 0, loot = {}, with = {"Morth"}
    }
    envU.IsInInstance = function() return true, "party" end
    envU.GetInstanceInfo = function() return "The Deadmines", "party" end
    GU.trackRun()
    local aU = nsU.runs(peU.db).active
    check(aU and aU.clock == "server" and aU.start == srvU - 300 and aU.bosses[1].at == srvU - 120,
        "upgraded 0.287.0 open run must sync cleanly to server clock")
end)

-- 4. Streamer mode hides names in shown widgets, late-shown child widgets,
-- words added to an open window without a new frame, pop-ups, and trackers within 0.5s.
test("streamer_mode_hides_shown_and_added_text_within_half_second", function()
    local c = newClient("Rumor")
    local env, ns, pe, G = c.env, c.ns, c.ns.panelEnv, c.ns.panel
    local db = pe.db

    ns.setFeature(db.ui, "starter", false)
    ns.setFeature(db.ui, "streamer", true)
    G.openWindow()
    G.openView("roster")
    G.stSync(true)

    local pulseFn = G.stPulseFrame and G.stPulseFrame:GetScript("OnUpdate")
    check(type(pulseFn) == "function", "stPulseFrame OnUpdate missing")
    local function stepHalfSecond()
        pulseFn(G.stPulseFrame, 0.25)
        pulseFn(G.stPulseFrame, 0.25)
    end

    -- Warm pulse so G.stDirty == G.stWalkedDirty and rev matches.
    stepHalfSecond()

    -- (a) Make a child part hidden, give it a member's name, show it, wait 0.5s -> hidden.
    local hiddenPart = pe.CreateFrame("Frame", nil, env.UDLBlackLedgerFrame)
    hiddenPart:Hide()
    stepHalfSecond() -- consume G.stDirty from CreateFrame while child is hidden!
    local hiddenFs = hiddenPart:CreateFontString(nil, "OVERLAY")
    hiddenFs:SetText("Morth arrived")
    hiddenPart:Show()
    stepHalfSecond()
    check(not tostring(hiddenFs:GetText()):find("Morth", 1, true),
        "late-shown child widget leaked member name: " .. tostring(hiddenFs:GetText()))
    hiddenPart:Hide()

    -- (b) Add new words with a member's name to open window without creating a frame, wait 0.5s -> hidden.
    local addedFs = env.UDLBlackLedgerFrame:CreateFontString(nil, "OVERLAY")
    addedFs:SetText("Vigil joined the group")
    stepHalfSecond()
    check(not tostring(addedFs:GetText()):find("Vigil", 1, true),
        "words added to open window without new frame leaked: " .. tostring(addedFs:GetText()))
    addedFs:SetText("")

    -- (c) Same for a pop-up already registered as a root.
    local popup = pe.CreateFrame("Frame", nil, env.UIParent)
    popup:Show()
    stepHalfSecond()
    local popFs = popup:CreateFontString(nil, "OVERLAY")
    popFs:SetText("Vigil posted in popup")
    stepHalfSecond()
    check(not tostring(popFs:GetText()):find("Vigil", 1, true),
        "words added to open pop-up without new frame leaked: " .. tostring(popFs:GetText()))
    popup:Hide()

    -- (d) Same for a tracker frame.
    G.drawTracker("run")
    local tr = G.trackerFrames and G.trackerFrames.run
    if not tr then
        pe.db.ui.trackers.run.shown = true
        G.drawTracker("run")
        tr = G.trackerFrames and G.trackerFrames.run
    end
    check(tr ~= nil, "run tracker frame exists")
    tr:Show()
    stepHalfSecond()
    local trFs = tr:CreateFontString(nil, "OVERLAY")
    trFs:SetText("Morth in tracker")
    stepHalfSecond()
    check(not tostring(trFs:GetText()):find("Morth", 1, true),
        "words added to open tracker without new frame leaked: " .. tostring(trFs:GetText()))
    trFs:SetText("")

    ns.setFeature(db.ui, "streamer", false)
    G.stSync(true)
end)

-- 5. Race/Contest Night G.ntReady passes db so a main and its linked alt count as one person.
test("ntReady_counts_main_and_alt_as_one_person", function()
    local c = newClient("Vigil")
    local ns, pe, G = c.ns, c.ns.panelEnv, c.ns.panel
    local db = pe.db
    local now = BASE + 7200
    setClocks(c, now, now)

    -- Link Bonealt as a confirmed alt of Bone in db.hellos (what ns.mainOf reads).
    db.hellos = db.hellos or {}
    db.hellos["bone"] = {character = "Bone", alts = {bonealt = true}}
    db.hellos["bonealt"] = {character = "Bonealt", main = "Bone"}
    check(ns.mainOf(db, "Bonealt") == "Bone", "mainOf resolves confirmed alt to main")

    local b = {
        id = "EV-alt-hold",
        to = now - ns.NIGHT_SETTLE - 60,
        coming = {vigil = true, morth = true, bone = true, bonealt = true, ash = true},
        list = {
            vigil = {by = "Vigil", secs = 1200, n = 4, clear = true, who = {"Vigil"}, at = now - 2000},
            morth = {by = "Morth", secs = 1300, n = 4, clear = true, who = {"Morth"}, at = now - 2000},
        },
        -- Both Bone and Bonealt claim Ash's result is missing; no auth flag.
        -- Without db, ns.nightReady treats bone and bonealt as 2 distinct people and holds up the winner!
        -- With db, bone and bonealt map to the same person ("bone") -> only 1 person -> winner is ready!
        held = {
            bone = {since = now - 3000, list = {ash = now - 1900}},
            bonealt = {since = now - 3000, list = {ash = now - 1900}},
        },
    }
    G.ntOutAt = b.to - 600
    local ready, sure = G.ntReady(b, now)
    check(ready == true and sure == true,
        string.format("G.ntReady must count main + linked alt as one person (ready=true, sure=true), got ready=%s sure=%s",
            tostring(ready), tostring(sure)))
end)

io.write(string.format("\naudit-runtime: %d passed, %d failed\n", passed, #failed))
if #failed > 0 then os.exit(1) end

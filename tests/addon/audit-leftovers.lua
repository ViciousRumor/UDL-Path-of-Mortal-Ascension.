-- Leftovers regression suite (0.289.0 Part 3):
-- 1. Mixed PC vs server clock across First Run window, boss pull waits, practice breather, run proof, and Weekly Rite.
-- 2. After the fight weekly cap: at most 20 fights per member in ns.afterWeek using memory-only session info (no names/IDs on disk).
-- 3. Emberstrife attunement step location in DungeonData.lua.
-- 4. Gatekeeper seat preserved across temporary roster ambiguity / duplicate first name; revoked only on true demotion or departure.
-- Run from repository root: lua5.1 tests/addon/audit-leftovers.lua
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

-- Helper: shift PC clock relative to server clock by `pcOffset` seconds (positive = PC ahead, negative = PC behind).
local function setClockSkew(env, serverNow, pcOffset)
    env.GetServerTime = function() return serverNow end
    env.time = function() return serverNow + pcOffset end
end

-- 1a. First Run completion window (PanelPvE.lua:1468) with PC 15 min ahead and 15 min behind.
test("clock_first_run_window_skew", function()
    -- PC 15 min ahead: tick arrives inside FIRST_WINDOW (60s before expiry) -> must still pay.
    for _, skew in ipairs({900, -900}) do
        local c = newClient("Rumor")
        local env, ns, pe, G = c.env, c.ns, c.ns.panelEnv, c.ns.panel
        local db = pe.db
        local sNow = 1765500000
        setClockSkew(env, sNow, skew)
        ns.setFeature(db.ui, "firstrun", true)
        ns.setFeature(db.ui, "souls", true)
        env.UnitLevel = function() return 20 end
        ns.runStart(db, sNow - 600, "Deadmines", "party", {"Morth"})
        ns.runBoss(db, "Edwin VanCleef", sNow)
        G.groupReset()
        G.groupBook().done = {place = ns.placeKey("Deadmines"), at = sNow, start = sNow - 600, began = sNow - 600, with = {morth = true}}
        setClockSkew(env, sNow + ns.FIRST_WINDOW - 60, skew)
        local before = ns.souls(db).earned or 0
        G.firstHeard("Morth", {kind = "here", role = "here", place = ns.placeKey("Deadmines")})
        local after = ns.souls(db).earned or 0
        check(G.gp.done.paid == 1 and after > before,
            string.format("First Run bonus missed inside window when PC clock skew=%+ds (paid=%s before=%d after=%d)", skew, tostring(G.gp.done.paid), before, after))
    end
    -- PC 15 min behind: tick arrives 60s AFTER FIRST_WINDOW expired -> must NOT pay.
    do
        local c = newClient("Rumor")
        local env, ns, pe, G = c.env, c.ns, c.ns.panelEnv, c.ns.panel
        local db = pe.db
        local sNow = 1765500000
        setClockSkew(env, sNow, -900)
        ns.setFeature(db.ui, "firstrun", true)
        ns.setFeature(db.ui, "souls", true)
        env.UnitLevel = function() return 20 end
        ns.runStart(db, sNow - 600, "Deadmines", "party", {"Morth"})
        ns.runBoss(db, "Edwin VanCleef", sNow)
        G.groupReset()
        G.groupBook().done = {place = ns.placeKey("Deadmines"), at = sNow, start = sNow - 600, began = sNow - 600, with = {morth = true}}
        setClockSkew(env, sNow + ns.FIRST_WINDOW + 60, -900)
        G.firstHeard("Morth", {kind = "here", role = "here", place = ns.placeKey("Deadmines")})
        check(not G.gp.done.paid, "First Run bonus wrongly paid past FIRST_WINDOW when PC clock was 15 min behind")
    end
end)

-- 1b. Boss pull wait threshold (PanelPulls.lua:248) with PC 15 min behind and 15 min ahead.
test("clock_boss_pull_waits_skew", function()
    local c = newClient("Rumor")
    local env, ns, pe, G = c.env, c.ns, c.ns.panelEnv, c.ns.panel
    local db = pe.db
    local sNow = 1765500000
    ns.setFeature(db.ui, "breather", true)
    local run = ns.runStart(db, sNow - 600, "Stratholme", "party", {"Morth"})
    local need = ns.pveNum(db, "breatherwipes")
    for i = 1, need - 1 do
        ns.pullDone(db, run, "Baron Rivendare", 30, false, sNow - 200 + i * 30)
    end
    -- PC 15 min behind: pull has lasted 30s (>= PULL_LEAST), so bpWaits must be true.
    setClockSkew(env, sNow, -900)
    G.bpPull = {boss = "Baron Rivendare", at = sNow - 30}
    check(G.bpWaits() == true, "bpWaits failed with PC clock 15 min behind on a 30s pull")

    -- PC 15 min ahead: pull just started 2s ago (< PULL_LEAST), so bpWaits must be false.
    setClockSkew(env, sNow, 900)
    G.bpPull = {boss = "Baron Rivendare", at = sNow - 2}
    check(G.bpWaits() == false, "bpWaits wrongly triggered with PC clock 15 min ahead on a 2s pull")
end)

-- 1c. Practice breather run and pull timestamps (PanelPulls.lua:417) with PC 15 min behind and ahead.
test("clock_practice_breather_skew", function()
    for _, skew in ipairs({-900, 900}) do
        local c = newClient("Rumor")
        local env, ns, pe, G = c.env, c.ns, c.ns.panelEnv, c.ns.panel
        local db = pe.db
        local sNow = 1765500000
        setClockSkew(env, sNow, skew)
        ns.setFeature(db.ui, "breather", true)
        db.ui.practiceMode = true
        G.practiceSlash("")
        local ok, msg = G.practiceBreather()
        check(ok, "practiceBreather step 1 failed: " .. tostring(msg))
        local active = ns.runs(pe.db).active
        check(active and math.abs(active.start - (sNow - 1800)) <= 2,
            string.format("practice breather run.start drifted by %ds at skew=%+ds", (active and active.start or 0) - (sNow - 1800), skew))
        check(G.bpPull and math.abs(G.bpPull.at - (sNow - 95)) <= 2,
            string.format("practice breather bpPull.at drifted by %ds at skew=%+ds", (G.bpPull and G.bpPull.at or 0) - (sNow - 95), skew))
        G.endPractice()
    end
end)

-- 1d. Run proof end check (PanelPvE.lua:4446) with PC 15 min ahead and 15 min behind.
test("clock_run_proof_due_skew", function()
    -- PC 15 min ahead (> RUN_PROOF_LATE = 600): fresh run recap must still be due!
    do
        local c = newClient("Rumor")
        local env, ns, pe, G = c.env, c.ns, c.ns.panelEnv, c.ns.panel
        local db = pe.db
        local sNow = 1765500000
        setClockSkew(env, sNow, 900)
        ns.setFeature(db.ui, "runproof", true)
        db.ui.autoProof = false
        G.pieceSet("proof", "show", true)
        db.ui.trackersOff = false
        ns.runStart(db, sNow - 1200, "Deadmines", "party", {"Morth"})
        ns.runBoss(db, "Edwin VanCleef", sNow - 60)
        local recap = ns.runEnd(db, sNow)
        local res = G.runProofEnd(recap)
        check(res == "ask", "runProofEnd missed fresh recap when PC clock was 15 min ahead: got " .. tostring(res))
    end
    -- PC 15 min behind: stale recap ended 15 min ago (> RUN_PROOF_LATE) must NOT be due!
    do
        local c = newClient("Rumor")
        local env, ns, pe, G = c.env, c.ns, c.ns.panelEnv, c.ns.panel
        local db = pe.db
        local sNow = 1765500000
        setClockSkew(env, sNow, -900)
        ns.setFeature(db.ui, "runproof", true)
        db.ui.autoProof = false
        G.pieceSet("proof", "show", true)
        db.ui.trackersOff = false
        ns.runStart(db, sNow - 2100, "Deadmines", "party", {"Morth"})
        ns.runBoss(db, "Edwin VanCleef", sNow - 1000)
        local recap = ns.runEnd(db, sNow - 900)
        local res = G.runProofEnd(recap)
        check(res == nil, "runProofEnd wrongly fired on stale recap when PC clock was 15 min behind: got " .. tostring(res))
    end
    -- Manual in-run captureProof with PC vs server clock 0, 7, -7, and 900 seconds apart:
    -- file name and r.at must always come from PC time(), while run matching uses serverAt.
    for _, skew in ipairs({0, 7, -7, 900}) do
        local c = newClient("Rumor")
        local env, ns, pe, G = c.env, c.ns, c.ns.panelEnv, c.ns.panel
        local db = pe.db
        local sNow = 1765500000
        local pcNow = sNow + skew
        setClockSkew(env, sNow, skew)
        local waits = {}
        env.C_Timer = {After = function(_, fn) waits[#waits + 1] = fn end}
        env.Screenshot = function() end
        ns.runStart(db, sNow - 600, "Deadmines", "party", {"Morth"})
        ns.runBoss(db, "Edwin VanCleef", sNow - 120)
        local qid = next(ns.catalog)
        G.captureProof(qid, "manual")
        if waits[1] then waits[1]() end
        local rec = G.proof and G.proof.rec
        check(rec ~= nil, "proof record missing at skew=" .. tostring(skew))
        local wantFile = "WoWScrnShot_" .. env.date("%m%d%y_%H%M%S", pcNow) .. "." .. ns.proofExtension(G.proof.format)
        check(rec.file == wantFile,
            string.format("proof filename must match PC time() at skew=%+ds: got %s want %s", skew, tostring(rec.file), wantFile))
        check(rec.at == pcNow,
            string.format("proof r.at must be PC time() at skew=%+ds: got %s want %d", skew, tostring(rec.at), pcNow))
        check(rec.serverAt == sNow,
            string.format("proof r.serverAt must be server clock at skew=%+ds: got %s want %d", skew, tostring(rec.serverAt), sNow))
        if G.proof and G.proof.mode == "stamp" then G.proofDone(true) end
        local recap = ns.runEnd(db, sNow + 30)
        check(ns.runProofOf(db, recap) == rec,
            string.format("manual in-run captureProof must match run via serverAt at skew=%+ds", skew))
        -- Proof status, log lines and PanelHands waitProofs keep using PC r.at cleanly.
        check(ns.proofStatus(db, rec) == "Captured", "captured proof status")
        check(#ns.proofLogLines(db, qid, pcNow - 60) == 1, "proofLogLines uses PC r.at")
        db.sentPetitions = {[qid] = true}
        db.sentAt = {[qid] = pcNow + 5}
        check(ns.proofStatus(db, rec) == "Submitted", "submitted proof status compares PC time()")
    end
    -- Old proofs that only have r.at (no serverAt) still work for runProofOf, proofStatus and proofLogLines.
    do
        local c = newClient("Rumor")
        local ns, pe = c.ns, c.ns.panelEnv
        local db = pe.db
        local t = 1765500000
        local old = {id = "P-old-1", questId = "q1", questName = "Old Quest", character = "Rumor", rank = "Officer",
            at = t - 100, file = "WoWScrnShot_010127_120000.jpg", state = "Captured"}
        db.proofs = {old}
        local recap = {place = "Deadmines", start = t - 600, minutes = 10, bosses = {"Edwin VanCleef"}}
        check(ns.runProofOf(db, recap) == old, "legacy proof without serverAt must still match runProofOf")
        check(ns.proofStatus(db, old) == "Captured", "legacy proof status works")
        check(#ns.proofLogLines(db, "q1", t - 200) == 1, "legacy proof log line works")
    end
end)

-- 1e. Weekly Rite screen, Take Weekly Rite button, and login splash across reset boundary with PC 15 min skewed.
test("clock_weekly_rite_boundary_skew", function()
    local c = newClient("Rumor")
    local env, ns, pe, G = c.env, c.ns, c.ns.panelEnv, c.ns.panel
    local db = pe.db
    ns.setFeature(db.ui, "bonedeck", true)
    ns.setFeature(db.ui, "weeklyrite", true)
    G.openWindow()

    local baseWeek = 2900
    local resetAt = ns.riteWeekStart(baseWeek)

    -- Server is 5 min into baseWeek; PC is 15 min behind (still in baseWeek - 1).
    setClockSkew(env, resetAt + 300, -900)
    local wantW = ns.weeklyRite(baseWeek)
    local sp = G.SP_READ.rite()
    check(sp and sp.place == wantW.place,
        string.format("login splash Weekly Rite used PC clock (%s vs expected %s)", tostring(sp and sp.place), tostring(wantW.place)))
    G.bd.back = 0
    G.bdWeekly.scripts.OnClick(G.bdWeekly)
    check(ns.rites(db).draft.week == baseWeek,
        string.format("Take Weekly Rite button used PC week %s instead of server week %d", tostring(ns.rites(db).draft.week), baseWeek))

    -- Reverse: Server is 5 min before reset (baseWeek - 1); PC is 15 min ahead (already baseWeek).
    setClockSkew(env, resetAt - 300, 900)
    local prevW = ns.weeklyRite(baseWeek - 1)
    local sp2 = G.SP_READ.rite()
    check(sp2 and sp2.place == prevW.place,
        string.format("login splash Weekly Rite jumped ahead on PC clock (%s vs expected %s)", tostring(sp2 and sp2.place), tostring(prevW.place)))
    G.bd.back = 0
    G.bdWeekly.scripts.OnClick(G.bdWeekly)
    check(ns.rites(db).draft.week == baseWeek - 1,
        string.format("Take Weekly Rite button jumped ahead to week %s instead of %d", tostring(ns.rites(db).draft.week), baseWeek - 1))
end)

-- 2. After the fight: one member counts for at most 20 fights per week in ns.afterWeek; zero names/IDs on disk.
test("after_week_caps_single_member_at_20_without_disk_ids", function()
    local c = newClient("Rumor")
    local env, ns, pe = c.env, c.ns, c.ns.panelEnv
    local db, roster = pe.db, pe.roster
    local now = 1765500000
    env.time = function() return now end
    env.GetServerTime = function() return now end
    ns.afterClean(db, now, true)

    -- One member (Morth) sends answers for 30 distinct fights across the last 5 days, all well=1 wrong=1.
    for i = 1, 30 do
        local ended = now - i * 3600
        local json = ns.toJson({schema = "udl.after", version = 1, by = "Morth", pid = "Player-1-MORTH",
            place = "Warsong Gulch", ended = ended, well = 1, wrong = 1, at = ended + 60})
        local kind = ns.receive(db, json, "Morth", "Rumor", roster, false)
        check(kind == "pve", "expected pve accepted for fight " .. i .. ", got " .. tostring(kind))
    end
    -- Honest member (Vigil) sends 20 distinct fights, all well=2 wrong=2.
    for i = 1, 20 do
        local ended = now - i * 3600 - 1800
        local json = ns.toJson({schema = "udl.after", version = 1, by = "Vigil", pid = "Player-1-VIGIL",
            place = "Arathi Basin", ended = ended, well = 2, wrong = 2, at = ended + 60})
        local kind = ns.receive(db, json, "Vigil", "Rumor", roster, false)
        check(kind == "pve", "expected honest pve accepted for fight " .. i .. ", got " .. tostring(kind))
    end

    local wk = ns.afterWeek(db, now, 7)
    check((wk.well[1] or 0) == 20 and (wk.wrong[1] or 0) == 20,
        string.format("single member must be capped at 20 fights/week, got well[1]=%s wrong[1]=%s", tostring(wk.well[1]), tostring(wk.wrong[1])))
    check((wk.well[2] or 0) == 20 and (wk.wrong[2] or 0) == 20,
        string.format("honest member with 20 fights must keep all 20, got well[2]=%s wrong[2]=%s", tostring(wk.well[2]), tostring(wk.wrong[2])))
    check(wk.n == 40, "total weekly count should be 40 (20 + 20), got " .. tostring(wk.n))

    -- Zero names or player IDs written into db.pve.after.
    local dumped = ns.toJson(db.pve.after):lower()
    check(not dumped:find("morth", 1, true) and not dumped:find("vigil", 1, true) and not dumped:find("player%-1%-"),
        "names or player IDs leaked into db.pve.after")

    -- Reload safety: clearing memory-only session maps keeps ns.afterWeek working with no error.
    ns.afterClean(db, now, true)
    local afterReload = ns.afterWeek(db, now, 7)
    check(type(afterReload) == "table" and afterReload.n >= 20, "afterWeek failed after reload")
end)

-- 3. DungeonData.lua:403 Emberstrife location matches Dustwallow Marsh, Wyrmbog.
test("emberstrife_location_dustwallow_marsh", function()
    local c = newClient("Rumor")
    local ns = c.ns
    local seen = 0
    for _, att in ipairs(ns.ATTUNEMENTS) do
        for _, step in ipairs(att.steps or {}) do
            if tostring(step.text or ""):find("Emberstrife", 1, true) or tostring(step.quest or "") == "Emberstrife" then
                seen = seen + 1
                check(step.where == "Dustwallow Marsh, Wyrmbog",
                    string.format("Emberstrife step in %s has wrong where: %s", tostring(att.key), tostring(step.where)))
            end
        end
    end
    check(seen >= 2, "expected both Onyxia and UBRS Emberstrife steps, saw " .. tostring(seen))
end)

-- 4. Gatekeeper: temporary ambiguity / duplicate first name must NOT permanently revoke seat;
--    private concerns go to Inner Council alone while unclear; true demotion or departure revokes for good.
test("gatekeeper_ambiguous_or_duplicate_does_not_revoke", function()
    local c = newClient("Rumor")
    local env, ns, pe = c.env, c.ns, c.ns.panelEnv
    local db = pe.db
    local now = 1765500000
    env.time = function() return now end
    env.GetServerTime = function() return now end

    local roster = {
        Grave = {rank = "Inner Council", seat = "Arch Lich", full = "Grave-Forever", display = "Grave", online = true},
        Rumor = {rank = "Inner Council", seat = "Officer", full = "Rumor-Forever", display = "Rumor", online = true},
        Hollow = {rank = "Inner Council", seat = "Officer", full = "Hollow-Forever", display = "Hollow", online = true},
        Kell = {rank = "Inner Council", seat = "Officer", full = "Kell-Forever", display = "Kell", online = true},
        Vigil = {rank = "Squire", full = "Vigil-Forever", display = "Vigil", online = true},
    }

    -- Seal Kell as Gatekeeper through real ns.receive (3 seals).
    local gkJson = ns.buildGatekeeper("Grave", "Kell", now - 200)
    check(ns.receive(db, gkJson, "Grave", "Grave", roster, false) == "people-vote", "seal 1")
    check(ns.receive(db, gkJson, "Rumor", "Grave", roster, false) == "people-vote", "seal 2")
    check(ns.receive(db, gkJson, "Hollow", "Grave", roster, false) == "gatekeeper", "seal 3 adopts Kell")
    check(ns.gatekeeperName(db, roster) == "Kell", "Kell holds Gatekeeper seat")

    -- Case A1: A new member shares Kell's first name ("Kell Bright"), so roster lookup for "Kell" is ambiguous.
    roster["Kell Bright"] = {rank = "Recruit", full = "Kell Bright-Forever", display = "Kell Bright", online = true}
    check(ns.gatekeeperName(db, roster) == nil, "ambiguous Gatekeeper must resolve to nil while unclear")
    check(not db.gatekeeper.revoked, "temporary ambiguity must NOT permanently revoke the Gatekeeper seat")
    local readersAmb = ns.concernReaders(db, roster)
    check(readersAmb.Grave and readersAmb.Rumor and readersAmb.Hollow and not readersAmb["Kell Bright"],
        "concerns go to Inner Council while Gatekeeper is unclear")

    -- Once the duplicate-first-name member leaves, Kell's Gatekeeper seat returns automatically.
    roster["Kell Bright"] = nil
    check(ns.gatekeeperName(db, roster) == "Kell", "Kell must recover Gatekeeper seat once ambiguity clears")

    -- Case A2: Integrity marks Kell duplicate (e.g. duplicate name conflict strips seat/rank temporarily).
    roster.Kell.duplicate, roster.Kell.unlisted, roster.Kell.seat, roster.Kell.rank = true, "Officer", nil, nil
    check(ns.gatekeeperName(db, roster) == nil, "duplicate-flagged Gatekeeper must resolve to nil")
    check(not db.gatekeeper.revoked, "duplicate flag must NOT permanently revoke the Gatekeeper seat")
    local readersDup = ns.concernReaders(db, roster)
    check(not readersDup.Kell and readersDup.Grave and readersDup.Rumor,
        "while Gatekeeper is duplicate-flagged, private concerns go to Inner Council alone")

    -- Conflict clears: Kell is Officer again and keeps the Gatekeeper seat.
    roster.Kell.duplicate, roster.Kell.unlisted, roster.Kell.seat, roster.Kell.rank = nil, nil, "Officer", "Inner Council"
    check(ns.gatekeeperName(db, roster) == "Kell", "Kell must recover Gatekeeper seat after duplicate clears")

    -- Case A3: Roster row temporarily hidden once and comes back must NOT revoke for good.
    local savedKell = roster.Kell
    roster.Kell = nil
    check(ns.gatekeeperName(db, roster) == nil, "temporarily missing Gatekeeper resolves to nil")
    check(not db.gatekeeper.revoked, "temporarily missing roster row must NOT revoke Gatekeeper for good")
    local readersMiss = ns.concernReaders(db, roster)
    check(not readersMiss.Kell and readersMiss.Grave and readersMiss.Rumor,
        "while Gatekeeper row is missing, private concerns go to Inner Council alone")
    roster.Kell = savedKell
    check(ns.gatekeeperName(db, roster) == "Kell", "Gatekeeper must recover when hidden row returns")

    -- Case A4: Half-loaded roster (e.g. right after login) must NOT revoke for good.
    local halfRoster = {Grave = roster.Grave}
    check(ns.gatekeeperName(db, halfRoster) == nil, "half-loaded roster resolves Gatekeeper to nil for now")
    check(not db.gatekeeper.revoked, "half-loaded roster must NOT revoke Gatekeeper for good")
    check(ns.gatekeeperName(db, roster) == "Kell", "Gatekeeper must recover once full roster loads")

    -- Case B: Real demotion to Knight (row clearly found and no longer Officer) revokes for good.
    roster.Kell.rank, roster.Kell.seat = "Knight", nil
    check(ns.gatekeeperName(db, roster) == nil, "demoted Gatekeeper resolves to nil")
    check(db.gatekeeper.revoked == true, "true demotion must revoke Gatekeeper for good")
    roster.Kell.rank, roster.Kell.seat = "Inner Council", "Officer"
    check(ns.gatekeeperName(db, roster) == nil, "demoted then re-promoted Officer must NOT regain seat without new seals")

    -- Case C: Holder gone for good: counts as empty for concerns, and Inner Council can still clear it.
    local gkJson2 = ns.buildGatekeeper("Grave", "Kell", now - 50)
    check(ns.receive(db, gkJson2, "Grave", "Grave", roster, true) == "people-sealed", "fresh seal adopted")
    check(ns.gatekeeperName(db, roster) == "Kell", "freshly sealed Kell active")
    roster.Kell = nil
    check(ns.gatekeeperName(db, roster) == nil, "gone Gatekeeper resolves to nil")
    local readersGone = ns.concernReaders(db, roster)
    check(not readersGone.Kell and readersGone.Grave and readersGone.Rumor,
        "when Gatekeeper is gone, private concerns go to Inner Council alone")
    check(ns.gatekeeperClearable(db, roster) == true, "Inner Council can still clear a gone Gatekeeper")
    local clearJson = ns.buildGatekeeper("Grave", "", now - 10)
    check(ns.receive(db, clearJson, "Grave", "Grave", roster, true) == "people-sealed", "Inner Council clears gone Gatekeeper")
    check(ns.gatekeeperName(db, roster) == nil and not ns.gatekeeperClearable(db, roster),
        "cleared Gatekeeper leaves seat empty and no longer clearable")
end)

io.write(string.format("\naudit-leftovers: %d passed, %d failed\n", passed, #failed))
if #failed > 0 then os.exit(1) end

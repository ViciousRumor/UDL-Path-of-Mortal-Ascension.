-- Synthetic guild data only.
-- Regression audit for reload persistence, stale Epic judgment guards,
-- Souls-off progress/queuing, confirmed mastery retention, early concern
-- closures, and unused voice asset removal.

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
local ns = panel.ns

local roster = {
    Rumor = {rank = "Inner Council", level = 60, online = true},
    Grave = {rank = "Inner Council", level = 60, online = true},
    Hollow = {rank = "Inner Council", level = 60, online = true},
    Morth = {rank = "Knight", level = 60, online = true},
    Vigil = {rank = "Squire", level = 60, online = true},
    Bone = {rank = "Initiate", level = 40, online = true},
}

local function cloneSaved(db)
    local packed = ns.packRecords(db)
    local copy = ns.unpackRecords(packed)
    ns.mendSaved(copy)
    return copy
end

-- 1. After the fight: one vote per member across reloads, no names/IDs kept, guide accurate.
runCheck("after_fight_one_vote_across_reloads_and_own_answer", function()
    local now = 1770100000
    local ended = now - 300
    local db = {ui = {features = {afterfight = true}}}

    local function afterJson(by, pid, well, wrong, at)
        return ns.toJson({schema = "udl.after", version = 1, by = by, pid = pid, place = "Arathi Basin", ended = ended, well = well, wrong = wrong, at = at})
    end

    local jMorth = afterJson("Morth", "Player-1-AAAA", 1, 2, now)
    local rMorth = ns.decode(jMorth)
    local k1, info1 = ns.receivePve(db, jMorth, rMorth, "Morth", "Rumor", roster, now)
    check(k1 == "pve" and info1.what == "after", "first peer vote counts in live session")
    check(ns.afterTally(db, "Arathi Basin", ended).n == 1, "tally starts at 1")

    -- Same session: second peer counts, and peer changing answer replaces without adding to n.
    local jBone1 = afterJson("Bone", "Player-1-BBBB", 2, 1, now + 5)
    local k2, info2 = ns.receivePve(db, jBone1, ns.decode(jBone1), "Bone", "Rumor", roster, now + 5)
    check(k2 == "pve" and info2.what == "after", "second peer counts in same session")
    local tLive = ns.afterTally(db, "Arathi Basin", ended)
    check(tLive.n == 2 and tLive.well[2] == 1, "two peers in same session tally 2")
    local jBone2 = afterJson("Bone", "Player-1-BBBB", 3, 4, now + 10)
    ns.receivePve(db, jBone2, ns.decode(jBone2), "Bone", "Rumor", roster, now + 10)
    local tChanged = ns.afterTally(db, "Arathi Basin", ended)
    check(tChanged.n == 2 and (tChanged.well[2] or 0) == 0 and tChanged.well[3] == 1,
        "changed peer vote in same session replaces previous choice")

    -- Simulate three reloads (pack/unpack + mendSaved) with peers resending the same answers.
    for reload = 1, 3 do
        db = cloneSaved(db)
        local rk, rinfo = ns.receivePve(db, jMorth, ns.decode(jMorth), "Morth", "Rumor", roster, now + reload * 60)
        check(rk == "pve" and rinfo.what == "known",
            "replayed peer vote after reload " .. reload .. " returns known (not error), got " .. tostring(rk) .. "/" .. tostring(rinfo and rinfo.what or rinfo))
        local rk2, rinfo2 = ns.receivePve(db, jBone2, ns.decode(jBone2), "Bone", "Rumor", roster, now + reload * 60 + 5)
        check(rk2 == "pve" and rinfo2.what == "known", "second peer replay after reload returns known")
        local tr = ns.afterTally(db, "Arathi Basin", ended)
        check(tr.n == 2, "count stays 2 after reload " .. reload .. ", got " .. tostring(tr.n))
    end

    -- Own first answer after reload still counts once!
    local jOwn1 = afterJson("Rumor", "Player-1-RRRR", 4, 3, now + 300)
    local okOwn1, infoOwn1 = ns.receivePve(db, jOwn1, ns.decode(jOwn1), "Rumor", "Rumor", roster, now + 300)
    check(okOwn1 == "pve" and infoOwn1.what == "after", "own first answer after reload counts")
    local tOwn1 = ns.afterTally(db, "Arathi Basin", ended)
    check(tOwn1.n == 3 and tOwn1.well[4] == 1, "own first answer raises count to 3, got " .. tostring(tOwn1.n))

    -- Reload again: own same answer returns known without recounting; changed own answer replaces in place.
    db = cloneSaved(db)
    local okOwnRep, infoOwnRep = ns.receivePve(db, jOwn1, ns.decode(jOwn1), "Rumor", "Rumor", roster, now + 360)
    check(okOwnRep == "pve" and infoOwnRep.what == "known", "own same answer after reload returns known")
    check(ns.afterTally(db, "Arathi Basin", ended).n == 3, "own replay after reload does not recount")

    local jOwn2 = afterJson("Rumor", "Player-1-RRRR", 1, 1, now + 370)
    local okOwnChg, infoOwnChg = ns.receivePve(db, jOwn2, ns.decode(jOwn2), "Rumor", "Rumor", roster, now + 370)
    check(okOwnChg == "pve" and infoOwnChg.what == "after", "own changed answer after reload replaces")
    local tOwn2 = ns.afterTally(db, "Arathi Basin", ended)
    check(tOwn2.n == 3 and (tOwn2.well[4] or 0) == 0 and tOwn2.well[1] == 2,
        "own changed answer keeps n=3 and shifts counts")

    -- Verify zero names, IDs, or pid keys anywhere in db.pve.after.
    for k, e in pairs(db.pve.after) do
        check(not tostring(k):find("Player%-") and not tostring(k):find("^n:"), "no ID in after key: " .. tostring(k))
        check(e.pid == nil and e.name == nil and e.by == nil, "no voter identity fields in after entry")
    end

    -- Legacy pre-upgrade saved answers: cleaned at login and NOT recounted when replayed.
    local legacyDb = {
        ui = {features = {afterfight = true}},
        pve = {after = {
            ["Player-1-AAAA|Warsong Gulch|" .. tostring(ended)] = {
                pid = "Player-1-AAAA", name = "Morth", by = "Morth",
                place = "Warsong Gulch", ended = ended, well = 2, wrong = 3,
            },
        }},
    }
    ns.mendSaved(legacyDb)
    check(ns.afterTally(legacyDb, "Warsong Gulch", ended).n == 1, "legacy kept answer aggregates to 1 at login")
    for k, e in pairs(legacyDb.pve.after) do
        check(e.pid == nil and e.name == nil and e.by == nil and not tostring(k):find("Player%-"),
            "legacy voter identity stripped at login")
    end
    local jLeg = ns.toJson({schema = "udl.after", version = 1, by = "Morth", pid = "Player-1-AAAA", place = "Warsong Gulch", ended = ended, well = 2, wrong = 3, at = now})
    local lKind, lInfo = ns.receivePve(legacyDb, jLeg, ns.decode(jLeg), "Morth", "Rumor", roster, now + 30)
    check(lKind == "pve" and lInfo.what == "known", "replaying legacy peer answer after login returns known")
    check(ns.afterTally(legacyDb, "Warsong Gulch", ended).n == 1,
        "legacy kept answer must stay 1 on replay, got " .. tostring(ns.afterTally(legacyDb, "Warsong Gulch", ended).n))

    -- Guide wording notes that your own answer waits in your own file.
    local sees = ""
    for _, pg in ipairs(ns.handbookPages or {}) do
        if pg.page == "council-sees" then sees = pg.text or ""; break end
    end
    check(sees:lower():find("your own file", 1, true) ~= nil,
        "What Inner Council sees must state that your own answer waits in your own file")
end)

-- 2. Epic Quest: earlier non-Verified judgment never undoes a newer offering (both orders, all 3 roles).
runCheck("epic_old_judgment_never_undoes_newer_offering", function()
    local draftId = "P-EPIC-GUARD"
    local t0 = 1770200000
    local custObj = {
        schema = "udl.epic-customization", version = 1, draftId = draftId,
        character = "Vigil", mentor = "Morth", questId = "EQ-01",
        chapters = {
            {name = "Revelation", objective = "Ch1"}, {name = "Preparation", objective = "Ch2"},
            {name = "Ordeal", objective = "Ch3"}, {name = "Offering", objective = "Ch4"},
            {name = "Judgment", objective = "Ch5"}, {name = "Ascension", objective = "Ch6"},
        },
        benefit = "Lasting benefit", evidence = "Proof", reference = "Ref-Cust",
        plannedFavor = 100, status = "Awaiting Inner Council", authority = "Unverified manual record",
        createdAt = ns.timestamp(t0 + 20),
    }
    local cust = ns.toJson(custObj)
    local rev = ns.buildEpicReview(cust, {
        outcome = "Approved", reviewer = "Rumor", reference = "Ref-Rev", notes = "Approved", now = t0 + 30,
    })
    local offer1 = ns.buildEpicPetition(rev, {done = {true, true, true, true, true, true}, evidence = "First attempt", now = t0 + 100})
    local offer2 = ns.buildEpicPetition(rev, {done = {true, true, true, true, true, true}, evidence = "Second attempt", now = t0 + 500})

    for _, outcome in ipairs({"Rejected", "Revision required"}) do
        local judg1 = ns.buildEpicJudgment(offer1, {
            outcome = outcome, reviewer = "Grave", reference = "Ref-J1", notes = "Needs more work", now = t0 + 200,
        })
        local judg2 = ns.buildEpicJudgment(offer2, {
            outcome = "Revision required", reviewer = "Grave", reference = "Ref-J2", notes = "Close", now = t0 + 600,
        })
        local verified2 = ns.buildEpicJudgment(offer2, {
            outcome = "Verified", reviewer = "Rumor", reference = "Ref-V2", notes = "Verified", now = t0 + 700,
        })

        -- Order A on Officer: offer1 -> judg1 -> offer2 -> replayed judg1
        local offA = {epics = {[draftId] = {character = "Vigil", mentor = "Morth", questId = "EQ-01", customization = ns.minify(cust), review = ns.minify(rev), status = "Approved"}}}
        check(ns.receiveEpicPetition(offA, offer1, ns.decode(offer1), "Vigil", "Rumor", roster) == "epic", "Officer takes offer1")
        check(ns.receiveEpic(offA, judg1, ns.decode(judg1), "Grave", "Rumor", roster) == "epic", "Officer takes judg1")
        check(ns.receiveEpicPetition(offA, offer2, ns.decode(offer2), "Vigil", "Rumor", roster) == "epic", "Officer takes offer2")
        check(offA.epics[draftId].status == "Offered" and offA.epics[draftId].petition == ns.minify(offer2), "Officer holds offer2")
        check(ns.receiveEpic(offA, judg1, ns.decode(judg1), "Grave", "Rumor", roster) == "epic", "replayed judg1 handled")
        check(offA.epics[draftId].status == "Offered", outcome .. " replay must not undo offer2 on Officer, got " .. tostring(offA.epics[draftId].status))
        check(offA.epics[draftId].judgment == nil and offA.epics[draftId].petition == ns.minify(offer2), "Officer keeps offer2 pending")
        check(#(offA.epics[draftId].priorJudgments or {}) == 1, "judg1 kept once in priorJudgments")
        -- Replaying offer1 must not overwrite offer2
        ns.receiveEpicPetition(offA, offer1, ns.decode(offer1), "Vigil", "Rumor", roster)
        check(offA.epics[draftId].petition == ns.minify(offer2), "replayed offer1 must not replace offer2")

        -- Order B on Officer (was away): offer2 arrives BEFORE judg1
        local offB = {epics = {[draftId] = {character = "Vigil", mentor = "Morth", questId = "EQ-01", customization = ns.minify(cust), review = ns.minify(rev), status = "Approved"}}}
        check(ns.receiveEpicPetition(offB, offer2, ns.decode(offer2), "Vigil", "Rumor", roster) == "epic", "Officer B takes offer2 first")
        check(ns.receiveEpic(offB, judg1, ns.decode(judg1), "Grave", "Rumor", roster) == "epic", "Officer B hears late judg1")
        check(offB.epics[draftId].status == "Offered", outcome .. " late judg1 must not undo offer2 on Officer B, got " .. tostring(offB.epics[draftId].status))
        check(offB.epics[draftId].judgment == nil and offB.epics[draftId].petition == ns.minify(offer2), "Officer B keeps offer2 active")
        check(#(offB.epics[draftId].priorJudgments or {}) == 1 and offB.epics[draftId].priorJudgments[1] == ns.minify(judg1),
            "Officer B archives late judg1 into priorJudgments")

        -- Squire addon: Order A (judg1 -> offer2 locally -> replayed judg1) and Order B (offer2 locally -> late judg1)
        local sqA = {epics = {[draftId] = {character = "Vigil", mentor = "Morth", questId = "EQ-01", customization = ns.minify(cust), review = ns.minify(rev), status = "Approved"}}}
        ns.receiveEpic(sqA, judg1, ns.decode(judg1), "Grave", "Vigil", roster)
        if ns.archiveEpicJudgment then
            ns.archiveEpicJudgment(sqA.epics[draftId], sqA.epics[draftId].judgment)
        else
            sqA.epics[draftId].priorJudgments = {sqA.epics[draftId].judgment}
        end
        sqA.epics[draftId].petition, sqA.epics[draftId].status, sqA.epics[draftId].judgment = ns.minify(offer2), "Offered", nil
        ns.receiveEpic(sqA, judg1, ns.decode(judg1), "Grave", "Vigil", roster)
        check(sqA.epics[draftId].status == "Offered" and sqA.epics[draftId].judgment == nil,
            "Squire Order A (" .. outcome .. "): replayed judg1 must not revert offer2")

        local sqB = {epics = {[draftId] = {character = "Vigil", mentor = "Morth", questId = "EQ-01", customization = ns.minify(cust), review = ns.minify(rev), petition = ns.minify(offer2), status = "Offered"}}}
        ns.receiveEpic(sqB, judg1, ns.decode(judg1), "Grave", "Vigil", roster)
        check(sqB.epics[draftId].status == "Offered" and sqB.epics[draftId].judgment == nil and #(sqB.epics[draftId].priorJudgments or {}) == 1,
            "Squire Order B (" .. outcome .. "): late judg1 archives to priorJudgments without reverting offer2")

        -- Mentor addon: Order A (judg1 -> judg2 -> replayed judg1) and Order B (judg2 -> late judg1)
        local menA = {epics = {[draftId] = {character = "Vigil", mentor = "Morth", questId = "EQ-01", customization = ns.minify(cust), review = ns.minify(rev), status = "Approved"}}}
        ns.receiveEpic(menA, judg1, ns.decode(judg1), "Grave", "Morth", roster)
        ns.receiveEpic(menA, judg2, ns.decode(judg2), "Grave", "Morth", roster)
        check(menA.epics[draftId].petition == ns.minify(offer2), "Mentor Order A updates petition to offer2")
        ns.receiveEpic(menA, judg1, ns.decode(judg1), "Grave", "Morth", roster)
        check(menA.epics[draftId].judgment == ns.minify(judg2) and menA.epics[draftId].petition == ns.minify(offer2),
            "Mentor Order A (" .. outcome .. "): replayed judg1 must not replace judg2")

        local menB = {epics = {[draftId] = {character = "Vigil", mentor = "Morth", questId = "EQ-01", customization = ns.minify(cust), review = ns.minify(rev), status = "Approved"}}}
        ns.receiveEpic(menB, judg2, ns.decode(judg2), "Grave", "Morth", roster)
        ns.receiveEpic(menB, judg1, ns.decode(judg1), "Grave", "Morth", roster)
        check(menB.epics[draftId].judgment == ns.minify(judg2) and menB.epics[draftId].petition == ns.minify(offer2),
            "Mentor Order B (" .. outcome .. "): late judg1 must not replace judg2")
        check(#(menB.epics[draftId].priorJudgments or {}) == 1 and menB.epics[draftId].priorJudgments[1] == ns.minify(judg1),
            "Mentor Order B archives late judg1 into priorJudgments")

        -- Current offering's Verified judgment and Arch Lich undo still work.
        check(ns.receiveEpic(offB, verified2, ns.decode(verified2), "Rumor", "Rumor", roster) == "epic", "Verified on offer2 accepted")
        check(offB.epics[draftId].status == "Verified", "offer2 becomes Verified")
        local undo2 = ns.buildEpicJudgment(offer2, {outcome = "Revision required", reviewer = "Rumor", reference = "Ref-Undo", notes = "Reopen", now = t0 + 800})
        local archRoster = {Rumor = {rank = "Inner Council", seat = "Arch Lich"}, Grave = {rank = "Inner Council", seat = "Officer"}, Morth = {rank = "Knight"}, Vigil = {rank = "Squire"}}
        check(ns.receiveEpic(offB, undo2, ns.decode(undo2), "Rumor", "Rumor", archRoster) == "epic", "Arch Lich can undo uncredited Verified")
        check(offB.epics[draftId].status == "Revision required", "Arch Lich undo sets Revision required")
        -- Prior Verified judgment now in priorJudgments never becomes current again
        ns.receiveEpic(offB, verified2, ns.decode(verified2), "Rumor", "Rumor", archRoster)
        check(offB.epics[draftId].status == "Revision required", "judgment already in priorJudgments never becomes current again")
    end

    -- priorJudgments cap: at most 10 kept, each once.
    local capDb = {epics = {[draftId] = {character = "Vigil", mentor = "Morth", questId = "EQ-01", customization = ns.minify(cust), review = ns.minify(rev), status = "Approved"}}}
    for i = 1, 13 do
        local off = ns.buildEpicPetition(rev, {done = {true, true, true, true, true, true}, evidence = "Try " .. i, now = t0 + i * 100})
        ns.receiveEpicPetition(capDb, off, ns.decode(off), "Vigil", "Rumor", roster)
        local j = ns.buildEpicJudgment(off, {outcome = "Rejected", reviewer = "Grave", reference = "Ref-" .. i, notes = "Note " .. i, now = t0 + i * 100 + 20})
        ns.receiveEpic(capDb, j, ns.decode(j), "Grave", "Rumor", roster)
    end
    check(#(capDb.epics[draftId].priorJudgments or {}) <= 10,
        "priorJudgments capped at 10, got " .. tostring(#(capDb.epics[draftId].priorJudgments or {})))
end)

-- 3. Souls off: Whispers, Devotion streak, marks, Draft Champion, Zone Trophy, First Run, Past the Cap
--    all go on normally; ONLY the Souls wait and pay once when Souls are back on.
runCheck("souls_off_keeps_progress_marks_alerts_and_queues_souls", function()
    local G = ns.panelEnv.G
    local db = panel.env.UDLBlackLedgerCharDB
    local s = ns.souls(db)
    local now = G.serverNow()
    local keep = {
        soulsOff = db.ui.soulsOff, room = s.room, owed = s.owed, times = s.times,
        log = s.log, held = s.held, earned = s.earned,
        soulsday = ns.PVE_SET_BY.soulsday.default,
        soulsweek = ns.PVE_SET_BY.soulsweek.default,
        runsday = ns.PVE_SET_BY.runsday.default,
    }
    ns.PVE_SET_BY.soulsday.default = 200
    ns.PVE_SET_BY.soulsweek.default = 0
    ns.PVE_SET_BY.runsday.default = 200
    if db.pve and db.pve.set then db.pve.set.soulsday, db.pve.set.soulsweek, db.pve.set.runsday = nil, nil, nil end
    s.room, s.owed, s.times, s.log = nil, nil, nil, {}
    db.ui.soulsOff = true
    ns.setFeature(db.ui, "whispers", true)
    ns.setFeature(db.ui, "draft", true)
    ns.setFeature(db.ui, "chartworld", true)
    ns.setFeature(db.ui, "firstrun", true)
    ns.setFeature(db.ui, "pastcap", true)

    local ok, err = pcall(function()
        local heldStart = s.held
        local alerts = {}
        local oldAlert = G.alert
        G.alert = function(kind, text, opts) alerts[#alerts + 1] = {kind = kind, text = text}; return oldAlert(kind, text, opts) end
        -- (a) Whispers: completes, streak increments, devoted mark earns, alert fires, Souls wait in s.owed
        local w = ns.whispers(db)
        w.day = G.localDay(now)
        w.streak = ns.WHISPER_MARK - 1
        w.lastDone = w.day - 1
        w.list = {{slot = "seventh", on = "kill", need = 1, have = 0, text = "Seventh off test"}}
        local mk = ns.marks(db)
        mk.counts.devoted = nil
        local sNow = ns.season(now).n
        if mk.seasons[sNow] then mk.seasons[sNow].devoted = nil end
        G.whisperEvent("kill", {enemy = "Foe", zone = "Ashenvale"})
        check(w.list[1].done ~= nil, "Whisper must complete even while Souls are off")
        check(w.streak == ns.WHISPER_MARK, "Devotion streak must grow while Souls are off, got " .. tostring(w.streak))
        check((mk.counts.devoted or 0) >= 1, "Myrkul's Devoted mark must earn while Souls are off")
        check(s.held == heldStart, "0 Souls paid while Souls are off")
        local whisperKey = "whisper|" .. tostring(w.day) .. "|seventh"
        check(s.owed and s.owed[whisperKey] and s.owed[whisperKey].n >= ns.WHISPER_SOULS.seventh,
            "Whisper Souls must wait in s.owed while Souls are off")

        -- (b) Myrkul's Draft: Draft Champion mark & alert happen once, Souls wait in s.owed
        local wk = ns.mondayWeek(now) - 3
        local d = ns.draftOf(db, wk)
        d.final = {champion = "Rumor", points = 25}
        d.paid = nil
        mk.counts.draftchampion = nil
        mk.names["draftchampion|week" .. tostring(wk)] = nil
        G.draftPayout(wk)
        local draftAlerts = 0
        for _, al in ipairs(alerts) do if al.kind == "draftchampion" then draftAlerts = draftAlerts + 1 end end
        G.alert = oldAlert
        check(d.paid == true and draftAlerts == 1, "Draft Champion alert must fire once while Souls are off")
        check((mk.counts.draftchampion or 0) >= 1, "Draft Champion mark must earn while Souls are off")
        check(s.owed and s.owed["draft|" .. tostring(wk)] and s.owed["draft|" .. tostring(wk)].n == ns.DRAFT_CHAMPION_SOULS,
            "Draft Souls must wait in s.owed while Souls are off")

        -- (c) Zone Trophy: trophy records, Souls wait in s.owed
        local map = "9902"
        ns.pvePart(db, "rarelist")[map] = {at = now - 100, names = {"RareBeta"}}
        ns.pvePart(db, "rarekills")[map] = {rarebeta = now - 50}
        ns.pvePart(db, "trophies")[map] = nil
        G.ztCheck(map)
        check(ns.pvePart(db, "trophies")[map] ~= nil, "Zone Trophy must record while Souls are off")
        check(s.owed and s.owed["trophy|" .. map] and s.owed["trophy|" .. map].n == ns.pveNum(db, "trophySouls"),
            "Zone Trophy Souls must wait in s.owed while Souls are off")

        -- (d) First Run: db.firstRuns records, daily firstrun quota NOT burned, Souls wait in s.owed
        db.firstRuns = {}
        local oldLvl = G.mdLevel; G.mdLevel = function() return 20 end
        ns.runs(db).active = {place = "Deadmines", kind = "party", start = now - 500, bosses = {"Edwin VanCleef"}}
        G.gp = {done = {place = "Deadmines", at = now, start = now - 500, began = now - 500, with = {morth = true}}, myFirst = {kind = "here", role = "Damage", place = "Deadmines"}, first = {}}
        local firstCount = G.firstPayAll()
        G.gp = nil; ns.runs(db).active = nil; G.mdLevel = oldLvl
        check(firstCount == 1 and next(db.firstRuns) ~= nil, "First Run progress must record while Souls are off")
        check(ns.soulTimesUsed(s, "firstrun", now) == 0, "First Run daily Soul quota must not be burned while Souls are off")
        check(s.owed and s.owed["first|rumor|Deadmines|Damage"] and s.owed["first|rumor|Deadmines|Damage"].n == ns.FIRST_SOULS,
            "First Run Souls must wait in s.owed while Souls are off")

        -- (e) Past the Cap: alert & helper match proceed, Souls wait in s.owed
        local cb = ns.capBook(db)
        cb.bonus = nil
        cb.members = {morth = {name = "Morth", at = now, have = 10, cap = 100, ends = now + 3600}}
        G.capSample = db; G.capPaid = nil; G.capAsked = true
        local capWho = G.capMatch({"Morth"})
        G.capSample = nil
        check(capWho == "Morth", "Past the Cap match helper runs while Souls are off")
        check(s.owed and s.owed["cap|" .. tostring(now)] and s.owed["cap|" .. tostring(now)].n == ns.pveNum(db, "capsouls"),
            "Past the Cap Souls must wait in s.owed while Souls are off")

        -- Nothing settles while Souls are still off
        check(G.soulsSettle() == 0 and s.held == heldStart, "0 Souls settle while Souls are off")

        -- Turn Souls back ON: every queued reward pays ONCE (and survives reload)
        ns.mendSaved(db)
        local expectedTotal = ns.soulsOwed(s)
        check(expectedTotal > 0, "queued Souls survive reload")
        db.ui.soulsOff = nil
        local paid = G.soulsSettle()
        check(paid == expectedTotal, "all queued Souls pay once when Souls turn on: expected " .. tostring(expectedTotal) .. ", got " .. tostring(paid))
        check(ns.soulsOwed(s) == 0 and G.soulsSettle() == 0, "queued Souls pay once only")
    end)

    ns.PVE_SET_BY.soulsday.default = keep.soulsday
    ns.PVE_SET_BY.soulsweek.default = keep.soulsweek
    ns.PVE_SET_BY.runsday.default = keep.runsday
    s.room, s.owed, s.times, s.log = keep.room, keep.owed, keep.times, keep.log
    s.held, s.earned = keep.held, keep.earned
    db.ui.soulsOff = keep.soulsOff
    if not ok then error(err, 0) end
end)

-- 4. Dungeon mastery: confirmed run 2 days old counts; replayed after 20+ other runs counts once; 1-member run does not count.
runCheck("dungeon_mastery_late_confirmed_and_dedup_after_20_runs", function()
    local now = 1770300000
    local db = {}
    local twoDaysAgo = now - 2 * 86400

    local function sendRun(sender, withList, startAt)
        local json = ns.buildRun(sender, {
            place = "Deadmines", kind = "Dungeon", minutes = 30,
            bosses = {"Edwin VanCleef"}, with = withList, start = startAt,
        }, startAt + 1800)
        return ns.receiveRun(db, ns.decode(json), sender, roster, now)
    end

    -- 1-member report alone does NOT count for mastery
    sendRun("Morth", {"Morth", "Vigil"}, twoDaysAgo)
    check(not (ns.masteryBook(db).Deadmines and ns.masteryBook(db).Deadmines.n > 0),
        "single-member report alone must not increase mastery")

    -- Second member confirms the 2-day-old run -> MUST count!
    sendRun("Vigil", {"Morth"}, twoDaysAgo)
    local m = ns.masteryBook(db).Deadmines
    check(m and m.n == 1, "confirmed run 2 days old must count for mastery, got " .. tostring(m and m.n))

    -- 25 newer confirmed runs of the same dungeon
    for i = 1, 25 do
        local st = twoDaysAgo + i * 3600
        sendRun("Morth", {"Morth", "Vigil"}, st)
        sendRun("Vigil", {"Morth"}, st)
    end
    check(ns.masteryBook(db).Deadmines.n == 26, "26 distinct confirmed runs counted, got " .. tostring(ns.masteryBook(db).Deadmines.n))

    -- Evict the oldest run from guildRuns by adding >100 runs of another dungeon, then replay the 2-day-old run
    for i = 1, 105 do
        local st = twoDaysAgo + i * 1200
        local j1 = ns.buildRun("Morth", {place = "Stockade", kind = "Dungeon", minutes = 15, bosses = {"Bazil Thredd"}, with = {"Morth", "Vigil"}, start = st}, st + 900)
        local j2 = ns.buildRun("Vigil", {place = "Stockade", kind = "Dungeon", minutes = 15, bosses = {"Bazil Thredd"}, with = {"Morth"}, start = st}, st + 900)
        ns.receiveRun(db, ns.decode(j1), "Morth", roster, now)
        ns.receiveRun(db, ns.decode(j2), "Vigil", roster, now)
    end
    -- Now replay the 2-day-old Deadmines run from both members -> MUST NOT double-count!
    sendRun("Morth", {"Morth", "Vigil"}, twoDaysAgo)
    sendRun("Vigil", {"Morth"}, twoDaysAgo)
    check(ns.masteryBook(db).Deadmines.n == 26,
        "replayed run after 20+ other runs must not double-count, got " .. tostring(ns.masteryBook(db).Deadmines.n))

    -- Unconfirmed solo run still does not count
    sendRun("Bone", {"Bone"}, now - 3600)
    check(ns.masteryBook(db).Deadmines.n == 26, "solo run must not increase mastery")
end)

-- 5. Closing a concern: early close from Inner Council waits across reload and closes on arrival; non-Council refused.
runCheck("early_concern_close_waits_reloads_and_refuses_non_council", function()
    local now = 1770400000
    local db = {ui = {features = {concerns = true}}}

    local function closeJson(by, id, pid, at)
        return ns.toJson({schema = "udl.concern-close", version = 1, by = by, id = id, pid = pid, at = at})
    end
    local function concernJson(by, id, pid, text, at)
        return ns.toJson({schema = "udl.concern", version = 1, by = by, id = id, pid = pid, text = text, at = at})
    end

    -- Non-Council cannot close or queue an early close
    for _, nonCouncil in ipairs({"Morth", "Vigil", "Bone"}) do
        local jBad = closeJson(nonCouncil, "cbad", "Player-1-BBBB", now)
        local k, why = ns.receivePve(db, jBad, ns.decode(jBad), nonCouncil, "Rumor", roster, now)
        check(k == nil and tostring(why):find("Inner Council", 1, true), nonCouncil .. " must be refused concern-close")
    end
    check(not db.waitingConcernCloses or next(db.waitingConcernCloses) == nil, "non-Council must never queue waiting close")

    -- Order 1: early close from Inner Council -> reload -> concern arrives -> closed immediately!
    local jClose1 = closeJson("Grave", "c01", "Player-1-BBBB", now)
    local kc1, ic1 = ns.receivePve(db, jClose1, ns.decode(jClose1), "Grave", "Rumor", roster, now)
    check(kc1 == "pve" and ic1.what == "close-waiting",
        "early close from Inner Council must wait cleanly, got " .. tostring(kc1) .. "/" .. tostring(ic1 and ic1.what or ic1))
    -- Survives reload (pack/unpack + mendSaved)
    db = cloneSaved(db)
    check(db.waitingConcernCloses and next(db.waitingConcernCloses) ~= nil, "waiting concern close must survive reload")

    -- Fill all 5 open concern slots for Bone first, then deliver pre-closed c01 -> must still accept as closed without burning a slot!
    for i = 1, 5 do
        local jc = concernJson("Bone", "open" .. i, "Player-1-BBBB", "Open concern " .. i, now + i)
        local k, info = ns.receivePve(db, jc, ns.decode(jc), "Bone", "Rumor", roster, now + i)
        check(k == "pve" and info.what == "concern", "open concern " .. i .. " accepted")
    end
    check(#ns.concernsIn(db) == 5, "5 open concerns held")

    local jC1 = concernJson("Bone", "c01", "Player-1-BBBB", "Already closed concern", now + 20)
    local k1, i1 = ns.receivePve(db, jC1, ns.decode(jC1), "Bone", "Rumor", roster, now + 20)
    check(k1 == "pve", "pre-closed concern accepted even when 5 open slots are full: " .. tostring(i1))
    check(#ns.concernsIn(db) == 5, "pre-closed concern is not shown among open concerns")
    check(#ns.concernsIn(db, true) == 6, "pre-closed concern is recorded in closed history")

    -- Order 2: normal order (concern -> close) still frees an open slot
    local jCloseOpen = closeJson("Grave", "open1", "Player-1-BBBB", now + 30)
    local k2, i2 = ns.receivePve(db, jCloseOpen, ns.decode(jCloseOpen), "Grave", "Rumor", roster, now + 30)
    check(k2 == "pve" and i2.what == "closed", "normal-order close succeeds")
    check(#ns.concernsIn(db) == 4, "closing frees an open slot")

    -- Expiry (> 14 days): expired waiting close does not close a newly arriving concern
    local jOldClose = closeJson("Grave", "cold", "Player-1-BBBB", now)
    ns.receivePve(db, jOldClose, ns.decode(jOldClose), "Grave", "Rumor", roster, now)
    local later = now + 15 * 86400
    local jCold = concernJson("Bone", "cold", "Player-1-BBBB", "Late concern", later)
    local ko, io_ = ns.receivePve(db, jCold, ns.decode(jCold), "Bone", "Rumor", roster, later)
    check(ko == "pve" and io_.what == "concern", "expired waiting close must not close a concern after 14 days")

    -- Per-sender limit (5) and global cap (40)
    local limDb = {ui = {features = {concerns = true}}}
    for i = 1, 8 do
        local j = closeJson("Grave", "lim" .. i, "Player-1-BBBB", now + i)
        ns.receivePve(limDb, j, ns.decode(j), "Grave", "Rumor", roster, now + i)
    end
    local count = 0
    for _ in pairs(limDb.waitingConcernCloses or {}) do count = count + 1 end
    check(count <= 5, "per-sender waiting concern closes capped at 5, got " .. tostring(count))
end)

-- 6. Unused voice asset removed from disk and test helper media list.
runCheck("unused_phylavenged_voice_removed_from_disk_and_helper", function()
    local f1 = io.open("addon/UDLBlackLedger/Media/Voice/phylavenged.ogg", "rb")
    if f1 then f1:close() end
    local f2 = io.open("addon/UDLBlackLedger/Media/Voice/Soft/phylavenged.ogg", "rb")
    if f2 then f2:close() end
    check(f1 == nil, "Media/Voice/phylavenged.ogg must be deleted")
    check(f2 == nil, "Media/Voice/Soft/phylavenged.ogg must be deleted")

    local ch = assert(io.open("addon/UDLBlackLedgerTest/Checks.lua", "rb"))
    local checksText = ch:read("*a")
    ch:close()
    check(not checksText:find("phylavenged", 1, true), "Checks.lua must not list phylavenged.ogg")
end)

if #failures > 0 then
    io.write(string.format("\nReload & guards audit FAILED (%d passed, %d failed):\n", passed, #failures))
    for _, f in ipairs(failures) do io.write("  - " .. f .. "\n") end
    os.exit(1)
end
io.write(string.format("\nReload & guards audit PASSED (%d checks).\n", passed))

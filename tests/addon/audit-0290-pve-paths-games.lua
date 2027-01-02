-- Regression audit for Path readiness, Seal expiry, Bone Games, Nights, Roster Book, Alerts, and UTF-8 limits.
-- Run from repository root: C:\Lua51\lua5.1.exe tests/addon/audit-0290-pve-paths-games.lua
-- Synthetic guild data only.

local h = assert(io.open("tests/addon/panel.lua", "rb"), "run from repository root")
local source = h:read("*a"):gsub("\r\n", "\n")
h:close()
local cut = assert(source:find("local vigil, morth, rumor = newClient", 1, true), "newClient factory not found")
local newClient = assert(loadstring(source:sub(1, cut - 1) .. "return newClient"))()

local passed, failed = 0, {}
local function check(cond, msg)
    if not cond then error(tostring(msg or "check failed"), 2) end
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

local function makeGuild(entries, startClock)
    local simClock = startClock or 1765400000
    local clients, byLower = {}, {}
    for _, e in ipairs(entries) do
        local c = newClient(e.name)
        c.env.time = function() return simClock end
        c.env.GetServerTime = function() return simClock end
        c.env.GetNumGuildMembers = function() return #entries end
        c.env.GetGuildRosterInfo = function(i)
            local m = entries[i]
            return m.full or (m.name .. "-Forever"), m.rank, m.index, 60, "Warrior", "Orgrimmar", "", "", m.online ~= false
        end
        c.pe = c.ns.panelEnv
        c.G = c.ns.panel
        c.event("GUILD_ROSTER_UPDATE")
        c.db = c.pe.db
        clients[e.name] = c
        byLower[e.name:lower()] = c
    end
    local function deliverAll()
        simClock = simClock + 5
        for _ = 1, 60 do
            local moved = false
            for senderName, c in pairs(clients) do
                if c.G and c.G.undoSettle then c.G.undoSettle() end
                for _, tick in ipairs(c.env.tickers or {}) do pcall(tick) end
                if c.pe.courier and c.pe.courier.flush then c.pe.courier.flush(200) end
                local sent = c.env.sent
                if #sent > 0 then
                    c.env.sent = {}
                    for _, msg in ipairs(sent) do
                        moved = true
                        local prefix, text, dest = msg[1], msg[2], msg[3]
                        local fromFull = senderName .. "-Forever"
                        if dest == "GUILD" or dest == "PARTY" or dest == "RAID" then
                            for _, target in pairs(clients) do
                                target.event("CHAT_MSG_ADDON", prefix, text, dest, fromFull)
                            end
                        else
                            local shortDest = tostring(dest or ""):gsub("%-.*$", "")
                            local target = clients[dest] or clients[shortDest] or byLower[shortDest:lower()]
                            if target then
                                target.event("CHAT_MSG_ADDON", prefix, text, "WHISPER", fromFull)
                            end
                        end
                    end
                end
            end
            if not moved then break end
        end
    end
    return {
        clients = clients,
        deliverAll = deliverAll,
        now = function() return simClock end,
        advance = function(sec) simClock = simClock + (sec or 5) end,
    }
end

local function makeValidPlan(ns, rank, character, mentor, at, seed)
    local rule = ns.PICK_RULES[rank]
    local target = ns.pathTarget(rank, true)
    local picks, pickSet = {}, {}
    local byBranch, legacyByBranch = {{}, {}, {}}, {{}, {}, {}}
    for _, id in ipairs(ns.pickable(rank)) do
        local q = ns.catalog[id]
        local b = ns.branchOf(q.activity)
        if q.activity == "Legacy" then legacyByBranch[b][#legacyByBranch[b] + 1] = id
        else byBranch[b][#byBranch[b] + 1] = id end
    end
    local counts, legCount = {0, 0, 0}, 0
    local function addPick(id)
        if pickSet[id] then return end
        local q = ns.catalog[id]
        local b = ns.branchOf(q.activity)
        pickSet[id] = true
        picks[#picks + 1] = id
        counts[b] = counts[b] + 1
        if q.activity == "Legacy" then legCount = legCount + 1 end
    end
    if seed and seed > 1 then
        for b = 1, 3 do
            for i = #legacyByBranch[b], 1, -1 do
                if legCount < rule.legacy and #picks < rule.picks then addPick(legacyByBranch[b][i]) end
            end
        end
        for b = 1, 3 do
            for i = #byBranch[b], 1, -1 do
                if counts[b] < rule.perBranch and #picks < rule.picks then addPick(byBranch[b][i]) end
            end
            for i = #legacyByBranch[b], 1, -1 do
                if counts[b] < rule.perBranch and #picks < rule.picks then addPick(legacyByBranch[b][i]) end
            end
        end
    else
        for b = 1, 3 do
            for _, id in ipairs(legacyByBranch[b]) do
                if legCount < rule.legacy and #picks < rule.picks then addPick(id) end
            end
        end
        for b = 1, 3 do
            for _, id in ipairs(byBranch[b]) do
                if counts[b] < rule.perBranch and #picks < rule.picks then addPick(id) end
            end
            for _, id in ipairs(legacyByBranch[b]) do
                if counts[b] < rule.perBranch and #picks < rule.picks then addPick(id) end
            end
        end
    end
    for _, id in ipairs(ns.pickable(rank)) do
        if #picks < rule.picks then addPick(id) end
    end
    local electives, chosen, electFavor = {}, {}, 0
    for _ = 1, 20 do
        for _, id in ipairs(ns.questsFor(rank, "Elective")) do
            if electFavor < target.oath and not chosen[id] and ns.treeCanAdd(rank, id, chosen) then
                chosen[id] = true
                electives[#electives + 1] = id
                electFavor = electFavor + ns.catalog[id].favor
            end
        end
    end
    return ns.buildPlan({
        rank = rank, character = character, picks = picks, electives = electives,
        mentor = mentor, now = at,
    })
end

-- 1. Undoing an approved replacement Path must not fall back to an earlier completed Path,
-- while sending back a never-approved replacement Path keeps the prior Path active.
test("undone_replacement_path_blocks_fallback", function()
    local c = newClient("Rumor")
    local ns = c.ns
    local G = c.ns.panel
    local pe = c.ns.panelEnv
    local db, roster = pe.db, pe.roster
    local t0 = 1765400000
    c.env.time = function() return t0 end
    c.env.GetServerTime = function() return t0 end

    local function councilEntries()
        return {
            {name = "Rumor", rank = "Inner Council", index = 1},
            {name = "Hollow", rank = "Inner Council", index = 2},
            {name = "Grave", rank = "Inner Council", index = 3},
            {name = "Vigil", rank = "Initiate", index = 4},
        }
    end
    local g = makeGuild(councilEntries(), t0)
    local rumor = g.clients.Rumor
    local rns, rdb, rRoster = rumor.ns, rumor.db, rumor.pe.roster
    rdb.councilSeats = {rumor = "Arch Lich", hollow = "Officer", grave = "Officer"}
    rns.receiveRank(rdb, rns.decode(rns.buildAdmission({
        character = "Vigil", reviewer = "Rumor", reference = "BL-ADM-1", now = t0 - 30 * 86400,
    })), "Rumor", "Rumor", rRoster)

    -- Path 1 approved
    local p1 = makeValidPlan(rns, "Initiate", "Vigil", nil, t0 + 10, 1)
    local d1 = rns.decode(p1)
    local dec1 = rns.buildDecision(p1, nil, {outcome = "Approved", reviewer = "Rumor", reference = "BL-P1", notes = "Approved", now = t0 + 20})
    rns.recordDecision(rdb, dec1)

    -- Path 2 approved, then undone by Arch Lich
    local p2 = makeValidPlan(rns, "Initiate", "Vigil", nil, t0 + 30, 2)
    local d2 = rns.decode(p2)
    local dec2 = rns.buildDecision(p2, nil, {outcome = "Approved", reviewer = "Rumor", reference = "BL-P2", notes = "Approved", now = t0 + 40})
    rns.recordDecision(rdb, dec2)
    local undo2 = rns.buildDecision(p2, nil, {outcome = "Revision required", reviewer = "Rumor", reference = "BL-U2", notes = "Needs change", now = t0 + 50})
    rns.recordDecision(rdb, undo2)

    local planId, planDraft = rns.approvedPlan(rdb, "Vigil", "Initiate")
    check(planId == nil and planDraft == nil, "approvedPlan must return nil after approved replacement Path is undone")

    -- Verify complete quests from Path 1 do not make councilReadiness ready or offer Promote
    local ap1 = rns.approvedPath(rns.decode(dec1), "Vigil")
    for _, qid in ipairs(d1.mandatoryQuestIds) do
        local p = rns.exportPetition(rns.petition(ap1, qid, "Proof"))
        local j = rns.buildJudgment(p, {outcome = "Verified", reviewer = "Rumor", reference = "BL-J-" .. qid, notes = "Verified", picks = true, now = t0 + 26})
        local cr = rns.buildCredit(j, {reviewer = "Rumor", reference = "BL-C-" .. qid, picks = true, now = t0 + 27})
        rdb.petitions = rdb.petitions or {}
        rdb.petitions["vigil|Initiate|" .. d1.draftId .. "|" .. qid] = {
            character = "Vigil", rank = "Initiate", questId = qid, draftId = d1.draftId,
            status = "Verified", judgment = j, credit = cr, pathApproved = true, receivedAt = t0 + 27,
        }
    end
    for _, qid in ipairs(d1.electiveQuestIds) do
        local p = rns.exportPetition(rns.petition(ap1, qid, "Proof"))
        local j = rns.buildJudgment(p, {outcome = "Verified", reviewer = "Rumor", reference = "BL-J-" .. qid, notes = "Verified", picks = true, now = t0 + 26})
        local cr = rns.buildCredit(j, {reviewer = "Rumor", reference = "BL-C-" .. qid, picks = true, now = t0 + 27})
        rdb.petitions["vigil|Initiate|" .. d1.draftId .. "|" .. qid] = {
            character = "Vigil", rank = "Initiate", questId = qid, draftId = d1.draftId,
            status = "Verified", judgment = j, credit = cr, pathApproved = true, receivedAt = t0 + 27,
        }
    end
    local readiness = rns.councilReadiness(rdb, "Vigil", "Initiate")
    check(not readiness.ready, "councilReadiness must not be ready when active replacement Path was undone")
    local spec = rumor.G.lsRanks("ranks")
    local promoteOffered = false
    for _, row in ipairs(spec.rows or {}) do
        if row.cells and row.cells[1] == "Vigil" and row.acts and row.acts[1] and row.acts[1][1] == "Promote" then
            promoteOffered = true
        end
    end
    check(not promoteOffered, "lsRanks must not offer Promote after active replacement Path was undone")

    -- Also verify via udl.ascension-council-review receive path on another officer
    local hollow = g.clients.Hollow
    local hns, hdb, hRoster = hollow.ns, hollow.db, hollow.pe.roster
    hdb.councilSeats = {rumor = "Arch Lich", hollow = "Officer", grave = "Officer"}
    hns.receive(hdb, p1, "Vigil", "Hollow", hRoster, true)
    hns.receive(hdb, dec1, "Rumor", "Hollow", hRoster, true)
    hns.receive(hdb, p2, "Vigil", "Hollow", hRoster, true)
    hns.receive(hdb, dec2, "Rumor", "Hollow", hRoster, true)
    hns.receive(hdb, undo2, "Rumor", "Hollow", hRoster, true)
    local hId = hns.approvedPlan(hdb, "Vigil", "Initiate")
    check(hId == nil, "officer receiving Arch Lich undo must also see no active approved Path")

    -- Contrast case: if a never-approved Path 3 is sent back, Path 1 remains active
    local p3 = makeValidPlan(rns, "Initiate", "Vigil", nil, t0 + 60, 2)
    local d3 = rns.decode(p3)
    local db2 = {received = {}}
    db2.received[d1.draftId] = {plan = p1, decision = dec1, status = "Approved", character = "Vigil", rank = "Initiate"}
    local rev3 = rns.buildDecision(p3, nil, {outcome = "Revision required", reviewer = "Rumor", reference = "BL-R3", notes = "Fix", now = t0 + 70})
    rns.recordDecision(db2, rev3)
    local keepId = rns.approvedPlan(db2, "Vigil", "Initiate")
    check(keepId == d1.draftId, "never-approved Path sent back must leave Path 1 active")
end)

-- 2. Returning Squire's pre-readmission Epic Quest must not count as verified for the new term.
test("readmitted_squire_ignores_old_verified_epic", function()
    local t0 = 1765400000
    local c = newClient("Vigil")
    c.env.time = function() return t0 end
    c.env.GetServerTime = function() return t0 end
    local ns, db = c.ns, c.ns.panelEnv.db
    local roster = {
        Rumor = {rank = "Inner Council", seat = "Arch Lich", full = "Rumor-Forever", online = true},
        Morth = {rank = "Knight", full = "Morth-Forever", online = true},
        Vigil = {rank = "Squire", full = "Vigil-Forever", online = true},
    }
    -- Old term as Squire: Path + verified Epic
    local admOld = ns.buildAdmission({character = "Vigil", reviewer = "Rumor", reference = "BL-1", now = t0 - 100 * 86400})
    ns.receiveRank(db, ns.decode(admOld), "Rumor", "Vigil", roster)
    local promOld = ns.buildPromotion({character = "Vigil", from = "Initiate", mentor = "Morth", reviewer = "Rumor", reference = "BL-2", now = t0 - 80 * 86400})
    ns.receiveRank(db, ns.decode(promOld), "Rumor", "Vigil", roster)
    local oldPlan = makeValidPlan(ns, "Squire", "Vigil", "Morth", t0 - 79 * 86400, 1)
    local oldDec = ns.buildDecision(oldPlan, nil, {outcome = "Approved", reviewer = "Rumor", reference = "BL-3", notes = "Ok", now = t0 - 78 * 86400})
    ns.storePath(db, ns.approvedPath(ns.decode(oldDec), "Vigil"))
    local cust = ns.buildEpicCustomization(oldDec, {
        questId = "UDL-E-0001", mentor = "Morth",
        chapters = {"c1", "c2", "c3", "c4", "c5", "c6"},
        benefit = "Benefit", evidence = "Evidence", reference = "BL-E1", now = t0 - 77 * 86400,
    })
    local erev = ns.buildEpicReview(cust, {outcome = "Approved", reviewer = "Rumor", reference = "BL-ER1", notes = "Ok", now = t0 - 76 * 86400})
    local epet = ns.buildEpicPetition(erev, {done = {true, true, true, true, true, true}, evidence = "Done", now = t0 - 75 * 86400})
    local ejudg = ns.buildEpicJudgment(epet, {outcome = "Verified", reviewer = "Rumor", reference = "BL-EJ1", notes = "Verified", now = t0 - 74 * 86400})
    ns.receiveEpic(db, erev, ns.decode(erev), "Rumor", "Vigil", roster)
    ns.receiveEpic(db, ejudg, ns.decode(ejudg), "Rumor", "Vigil", roster)
    check(db.epicVerified == true, "old term epic verified")

    -- Member leaves and is readmitted, then promoted back to Squire
    local admNew = ns.buildAdmission({character = "Vigil", reviewer = "Rumor", reference = "BL-4", now = t0 - 10 * 86400})
    ns.receiveRank(db, ns.decode(admNew), "Rumor", "Vigil", roster)
    check(db.epicVerified == nil, "readmission clears epicVerified")
    local promNew = ns.buildPromotion({character = "Vigil", from = "Initiate", mentor = "Morth", reviewer = "Rumor", reference = "BL-5", now = t0 - 2 * 86400})
    ns.receiveRank(db, ns.decode(promNew), "Rumor", "Vigil", roster)
    local newPlan = makeValidPlan(ns, "Squire", "Vigil", "Morth", t0 - 86400, 2)
    local newDec = ns.buildDecision(newPlan, nil, {outcome = "Approved", reviewer = "Rumor", reference = "BL-6", notes = "Ok", now = t0})
    ns.storePath(db, ns.approvedPath(ns.decode(newDec), "Vigil"))

    check(not db.epicVerified, "storePath must not restore pre-readmission epicVerified")
    check(not ns.myReadiness(db, "Squire").gates[4].ok, "myReadiness must not mark returning Squire's old Epic verified")

    -- Also verify late pre-resetAt epic judgment does not mark new term verified
    local ejudgLate = ns.buildEpicJudgment(epet, {outcome = "Verified", reviewer = "Rumor", reference = "BL-EJ-LATE", notes = "Verified", now = t0 - 73 * 86400})
    ns.receiveEpic(db, ejudgLate, ns.decode(ejudgLate), "Rumor", "Vigil", roster)
    check(not db.epicVerified, "stale pre-resetAt epic judgment must not verify returning Squire")
end)

-- 3. Expired or evicted uncompleted seal proposals must clear creditProposed / proposed flags.
test("seal_expiry_and_eviction_clears_creditProposed", function()
    local t0 = 1765400000
    local now = t0
    local c = newClient("Rumor")
    c.env.time = function() return now end
    c.env.GetServerTime = function() return now end
    local ns, db, G, pe = c.ns, c.ns.panelEnv.db, c.ns.panel, c.ns.panelEnv
    local roster = {
        Rumor = {rank = "Inner Council", seat = "Arch Lich", full = "Rumor-Forever", online = true},
        Hollow = {rank = "Inner Council", seat = "Officer", full = "Hollow-Forever", online = true},
        Grave = {rank = "Inner Council", seat = "Officer", full = "Grave-Forever", online = true},
        Vigil = {rank = "Initiate", full = "Vigil-Forever", online = true},
    }
    db.councilSeats = {rumor = "Arch Lich", hollow = "Officer", grave = "Officer"}

    local p1 = makeValidPlan(ns, "Initiate", "Vigil", nil, t0 - 1000, 1)
    local dec1 = ns.buildDecision(p1, nil, {outcome = "Approved", reviewer = "Rumor", reference = "BL-P", notes = "Ok", now = t0 - 900})
    local qid = ns.decode(p1).mandatoryQuestIds[1]
    local pet = ns.exportPetition(ns.petition(ns.approvedPath(ns.decode(dec1), "Vigil"), qid, "Proof"))
    local judg = ns.buildJudgment(pet, {outcome = "Verified", reviewer = "Rumor", reference = "BL-J", notes = "Verified", picks = true, now = t0 - 700})
    local pkey = "vigil|Initiate|" .. ns.decode(p1).draftId .. "|" .. qid
    db.petitions = db.petitions or {}
    db.petitions[pkey] = {
        character = "Vigil", rank = "Initiate", questId = qid, draftId = ns.decode(p1).draftId,
        json = pet, status = "Verified", judgment = judg, pathApproved = true, receivedAt = t0 - 700,
    }
    local cred = ns.buildCredit(judg, {reviewer = "Rumor", reference = "BL-C1", picks = true, now = t0})
    ns.seal(db, cred, {Vigil = true}, "Rumor", roster)
    db.petitions[pkey].creditProposed = true
    check(db.petitions[pkey].creditProposed == true, "creditProposed initially set")
    c.env.SlashCmdList.UDLBLACKLEDGER()
    G.openView("deeds")
    G.lsOpen = "deeds"
    pe.refresh()
    check(not pe.views.deeds.credit:IsShown(), "Authorize Favor button hidden while creditProposed")

    -- Advance 31 days and receive a new seal so pruning runs
    now = t0 + 31 * 86400
    db.sealsPrunedAt = t0
    local cred2 = ns.buildCredit(judg, {reviewer = "Hollow", reference = "BL-C2", picks = true, now = now})
    local seal2 = ns.buildSeal(cred2, {Vigil = true}, now)
    ns.receiveSeal(db, ns.decode(seal2), "Hollow", "Rumor", roster)
    check(db.petitions[pkey].creditProposed == nil, "expired open seal must clear creditProposed")
    pe.refresh()
    check(pe.views.deeds.credit:IsShown(), "Authorize Favor button shown again after seal expiry")

    -- Also check eviction over SEALS_OPEN_MAX
    local dbEv = {petitions = {}, seals = {}, sealsPrunedAt = now}
    local targetCred = ns.buildCredit(judg, {reviewer = "Rumor", reference = "BL-EV-0", picks = true, now = now})
    ns.seal(dbEv, targetCred, {Vigil = true}, "Rumor", roster)
    dbEv.petitions[pkey] = {character = "Vigil", rank = "Initiate", questId = qid, draftId = ns.decode(p1).draftId, status = "Verified", judgment = judg, creditProposed = true}
    for i = 1, ns.SEALS_OPEN_MAX do
        now = now + 1
        local dummyAdm = ns.buildAdmission({character = "Member" .. i, reviewer = "Hollow", reference = "BL-ADM-" .. i, now = now})
        local s = ns.buildSeal(dummyAdm, {}, now)
        ns.receiveSeal(dbEv, ns.decode(s), "Hollow", "Rumor", roster)
    end
    check(dbEv.petitions[pkey].creditProposed == nil, "evicted open seal must clear creditProposed")
end)

-- 4. Boss prophecy must check boss kill timestamp / run end against closes, not run start.
test("oracle_boss_prophecy_checks_kill_time_not_start", function()
    local c = newClient("Rumor")
    local ns = c.ns
    local closes = 1800230400
    local p = {id = "B1", type = "boss", subject = "Edwin VanCleef", at = closes - 86400, closes = closes, stakes = {}}
    -- Run started 15 min before close, ended 21 min later (6 min after close)
    local db = {guildRuns = {{place = "The Deadmines", start = closes - 900, minutes = 21, bosses = {"Edwin VanCleef"}}}}
    check(ns.oracleAnswer(db, p, closes + 10) == "no", "boss run ending after closes must not settle Yes")

    -- With explicit bossAt before closes, even if run ended later, it settles Yes
    local dbEarlyBoss = {guildRuns = {{
        place = "The Deadmines", start = closes - 1800, ended = closes + 600, minutes = 40,
        bosses = {"Edwin VanCleef", "Cookie"},
        bossAt = {["Edwin VanCleef"] = closes - 300, ["Cookie"] = closes + 500},
    }}}
    check(ns.oracleAnswer(dbEarlyBoss, p, closes + 700) == "yes", "boss killed before closes settles Yes")

    -- With explicit bossAt after closes, settles No
    local dbLateBoss = {guildRuns = {{
        place = "The Deadmines", start = closes - 1800, ended = closes + 600, minutes = 40,
        bosses = {"Edwin VanCleef"},
        bossAt = {["Edwin VanCleef"] = closes + 120},
    }}}
    check(ns.oracleAnswer(dbLateBoss, p, closes + 700) == "no", "boss killed after closes settles No")
end)

-- 5. Sunday Top Souls prophecy shifted +7 days into next week says "next week".
test("oracle_sunday_shifted_prophecy_says_next_week", function()
    local c = newClient("Rumor")
    local ns = c.ns
    local roster = {Rumor = {rank = "Inner Council", seat = "Arch Lich"}}
    local monday = ns.mondayStart(2920)
    local sundayLate = monday - 3600
    local nextMonday = ns.mondayStart(2921)
    local db = {}
    local j = ns.buildGame("Rumor", "prophecy", {id = "S1", type = "souls", subject = "Morth", closes = nextMonday}, sundayLate)
    local k, p = ns.receiveGame(db, ns.decode(j), "Rumor", roster, sundayLate, "Rumor")
    check(k == "game-prophecy" and p.text == "Will Morth earn the most Souls next week?", "shifted Top Souls prophecy must say next week, got: " .. tostring(p and p.text))

    local wednesday = monday + 2 * 86400
    local j2 = ns.buildGame("Rumor", "prophecy", {id = "S2", type = "souls", subject = "Morth", closes = nextMonday}, wednesday)
    local _, p2 = ns.receiveGame(db, ns.decode(j2), "Rumor", roster, wednesday, "Rumor")
    check(p2.text == "Will Morth earn the most Souls this week?", "same-week Top Souls prophecy must say this week, got: " .. tostring(p2 and p2.text))
end)

-- 6. Oracle win payout rounds down so a 5-Soul win at x1.5 pays 7 Souls (<= 50% bonus).
test("oracle_payout_rounds_down", function()
    local c = newClient("Rumor")
    local ns = c.ns
    local roster = {
        Rumor = {rank = "Inner Council", seat = "Arch Lich"},
        Vigil = {rank = "Squire"},
    }
    local now = 1765400000
    local db = {}
    local pj = ns.buildGame("Rumor", "prophecy", {id = "P-PAY", type = "ask", subject = "Win?", closes = now + 7200}, now)
    ns.receiveGame(db, ns.decode(pj), "Rumor", roster, now, "Vigil")
    local sj = ns.buildGame("Vigil", "stake", {id = "P-PAY", side = "yes", souls = 5}, now + 10)
    ns.receiveGame(db, ns.decode(sj), "Vigil", roster, now + 10, "Vigil")
    local sealAt = ns.oracleStakeBy(db.games.oracle["P-PAY"]) + 10
    local sealJ = ns.buildGame("Rumor", "seal", {id = "P-PAY", side = "yes"}, sealAt)
    local _, res = ns.receiveGame(db, ns.decode(sealJ), "Rumor", roster, sealAt, "Vigil")
    check(res and res.won and res.souls == 7, "5-Soul win at x1.5 must pay 7 Souls, got: " .. tostring(res and res.souls))
end)

-- 7. Reject new "Coming" sign-ups for Race Night and Guild Contest once the event has started.
test("race_and_contest_reject_late_coming_signup", function()
    local T0 = 1800000000
    local c = newClient("Vigil")
    local ns = c.ns
    local roster = {
        Morth = {rank = "Knight", full = "Morth-Forever"},
        Vigil = {rank = "Squire", full = "Vigil-Forever"},
    }
    local now = T0 + 100
    c.env.time = function() return now end
    c.env.GetServerTime = function() return now end
    local db = {ui = {}, events = {}, signups = {}}
    local rj = ns.buildEvent({id = "R-LATE", organizer = "Morth", kind = "Race night", place = "The Deadmines", title = "", startsAt = "2027-01-01 20:00", size = 5, ends = "2027-01-01 21:00", from = T0, to = T0 + 3600})
    local cj = ns.buildEvent({id = "C-LATE", organizer = "Morth", kind = "Guild contest", place = "Anywhere", title = "", startsAt = "2027-01-01 20:00", size = 40, ends = "2027-01-01 21:00", from = T0, to = T0 + 3600, count = "ore"})
    ns.receiveCalendar(db, rj, ns.decode(rj), "Morth", "Vigil", roster)
    ns.receiveCalendar(db, cj, ns.decode(cj), "Morth", "Vigil", roster)

    local sr = ns.buildSignup(db.events["R-LATE"], "Vigil", "Damage", "Coming", "", now)
    local kr = ns.receiveCalendar(db, sr, ns.decode(sr), "Vigil", "Vigil", roster)
    check(kr == nil, "late Coming signup for Race night must be rejected")

    local sc = ns.buildSignup(db.events["C-LATE"], "Vigil", "Damage", "Coming", "", now)
    local kc = ns.receiveCalendar(db, sc, ns.decode(sc), "Vigil", "Vigil", roster)
    check(kc == nil, "late Coming signup for Guild contest must be rejected")

    local okSave = pcall(ns.saveSignup, db, db.events["C-LATE"], "Vigil", "Damage", "Coming", roster)
    check(not okSave, "saveSignup for Guild contest after start must fail")

    -- Pre-start Coming signup must succeed
    now = T0 - 60
    local scPre = ns.buildSignup(db.events["C-LATE"], "Vigil", "Damage", "Coming", "", now)
    local kcPre = ns.receiveCalendar(db, scPre, ns.decode(scPre), "Vigil", "Vigil", roster)
    check(kcPre == "signup", "pre-start Coming signup must succeed")
end)

-- 8. Fishing Contest only counts actual fish items (rejects crates, chests, trunks, lockboxes, clams, recipes).
test("fishing_contest_rejects_non_fish", function()
    local c = newClient("Vigil")
    local ns = c.ns
    local function loot(name, id, count)
        return ("|cffffffff|Hitem:%d:0:0:0:0:0:0:0|h[%s]|h|r%s"):format(id or 1, name, count and ("x" .. count) or "")
    end
    check(ns.contestHit("fish", loot("Raw Brilliant Smallfish", 6291, 2), true) == 2, "actual fish counts")
    check(ns.contestHit("fish", loot("Waterlogged Crate", 21150, 1), true) == 0, "crate rejected")
    check(ns.contestHit("fish", loot("Ironbound Locked Chest", 13875, 1), true) == 0, "chest rejected")
    check(ns.contestHit("fish", loot("Mithril Bound Trunk", 21228, 3), true) == 0, "trunk rejected")
    check(ns.contestHit("fish", loot("Reinforced Steel Lockbox", 13918, 1), true) == 0, "lockbox rejected")
    check(ns.contestHit("fish", loot("Big-mouth Clam", 7973, 1), true) == 0, "clam rejected")
    check(ns.contestHit("fish", loot("Recipe: Savory Deviate Delight", 6661, 1), true) == 0, "recipe rejected")
    check(ns.contestHit("fish", loot("Bloated Mud Snapper", 13888, 1), true) == 0, "bloated container fish rejected")
end)

-- 9. Continued dungeon run with prior-visit death (rc.fell) must not earn No deaths in Bingo.
test("bingo_run_respects_fell_flag", function()
    local c = newClient("Vigil")
    local ns = c.ns
    local rc = {place = "The Deadmines", bosses = {"Edwin VanCleef"}, deaths = 0, fell = true, with = {"Morth"}}
    local squares = ns.bingoRun(rc)
    for _, sq in ipairs(squares) do
        check(sq ~= "nodeath", "bingoRun must not award nodeath when rc.fell is true")
    end
end)

-- 10. Oracle question length validation instead of silent truncation, and consistent deadline boundary.
test("oracle_question_length_and_deadline_boundary", function()
    local c = newClient("Rumor")
    local ns = c.ns
    local roster = {
        Rumor = {rank = "Inner Council", seat = "Arch Lich"},
        Vigil = {rank = "Squire"},
    }
    local longQ = string.rep("a", 125) .. "?"
    local okBuild = pcall(ns.buildGame, "Rumor", "prophecy", {id = "Q-LONG", type = "ask", subject = longQ, closes = 1765500000}, 1765400000)
    check(not okBuild, "buildGame must reject >120-byte prophecy subject instead of silently truncating")

    local db = {}
    local rawLong = {schema = "udl.bonegame", version = 1, by = "Rumor", kind = "prophecy", id = "Q-LONG2", type = "ask", subject = longQ, closes = 1765500000, at = 1765400000}
    local kLong = ns.receiveGame(db, rawLong, "Rumor", roster, 1765400000, "Rumor")
    check(kLong == nil, "receiveGame must reject >120-byte prophecy subject")

    -- Deadline boundary consistency at now == oracleStakeBy(p)
    local now = 1765400000
    local pj = ns.buildGame("Rumor", "prophecy", {id = "P-BND", type = "ask", subject = "Boundary?", closes = now + 7200}, now)
    ns.receiveGame(db, ns.decode(pj), "Rumor", roster, now, "Vigil")
    local p = db.games.oracle["P-BND"]
    local by = ns.oracleStakeBy(p)
    local lineAtBy = ns.oracleLine(p, by)
    check(not lineAtBy:find("Stakes closed", 1, true), "oracleLine at exact stake deadline must not claim Stakes closed")
    local lineAfter = ns.oracleLine(p, by + 1)
    check(lineAfter:find("Stakes closed", 1, true) ~= nil, "oracleLine after stake deadline must show Stakes closed")
    local lateStake = ns.buildGame("Vigil", "stake", {id = "P-BND", side = "yes", souls = 5}, by + 1)
    check(ns.receiveGame(db, ns.decode(lateStake), "Vigil", roster, by + 1, "Vigil") == nil, "stake after deadline must be rejected")
end)

-- 11. Roster Book History for a specific member uses exact name match, not substring.
test("roster_book_history_exact_match", function()
    local c = newClient("Rumor")
    local ns, G = c.ns, c.ns.panel
    local book = {
        log = {
            {at = "2026-12-01", kind = "promoted", name = "Runebloom", to = "Squire", from = "Initiate"},
            {at = "2026-12-01", kind = "promoted", name = "Rune", to = "Initiate", from = "Recruit"},
        },
        members = {},
        bans = {},
    }
    local exactList = ns.bookFilter(book, "rune", nil, 40, true)
    check(#exactList == 1 and exactList[1].name == "Rune", "exact bookFilter must match only Rune, not Runebloom")
    local subList = ns.bookFilter(book, "rune", nil, 40)
    check(#subList == 2, "substring bookFilter continues matching both")

    -- Verify through PanelOrder Roster Book detail rendering
    local db = c.ns.panelEnv.db
    db.rosterBook = book
    c.env.GetNumGuildMembers = function() return 2 end
    c.env.GetGuildRosterInfo = function(i)
        if i == 1 then return "Rune-Forever", "Initiate", 2, 60, "Warrior", "Orgrimmar", "", "", true end
        return "Runebloom-Forever", "Squire", 3, 60, "Druid", "Orgrimmar", "", "", true
    end
    c.event("GUILD_ROSTER_UPDATE")
    c.env.SlashCmdList.UDLBLACKLEDGER()
    G.openView("book")
    G.bookName:SetText("Rune")
    local captured = ""
    local origDetails = G.bookDetails
    G.bookDetails = function(text, fn)
        captured = tostring(text or "")
        return origDetails(text, fn)
    end
    G.refreshRosterBook()
    G.bookDetails = origDetails
    check(captured:find("Rune promoted to Initiate", 1, true) ~= nil and not captured:find("Runebloom", 1, true),
        "Roster Book History for Rune must not include Runebloom")
end)

-- 12. Bloodtide alert (omencalm) has a cooldown so one marked Bloodtide does not fire repeatedly every 10s.
test("omencalm_alert_has_cooldown", function()
    local c = newClient("Vigil")
    local ns = c.ns
    local def = ns.ALERT_BY and ns.ALERT_BY.omencalm
    check(def and (tonumber(def.cooldown) or 0) >= 900, "omencalm alert cooldown must be >= 900s, got: " .. tostring(def and def.cooldown))
    local ui = {features = {omens = true}, alerts = {}}
    local last = {}
    local first = ns.alertGate(ui, "omencalm", 1000, 12, last, "Arathi Highlands20")
    local second = ns.alertGate(ui, "omencalm", 1010, 12, last, "Arathi Highlands20")
    local otherZone = ns.alertGate(ui, "omencalm", 1010, 12, last, "Stranglethorn Vale20")
    check(first ~= nil and second == nil and otherZone ~= nil, "omencalm cooldown suppresses repeat for same zone/hour while allowing other zones")
end)

-- 13. UTF-8 character counting for 4,000-char Path/Epic limits and 600-letter Guild Notice limit,
-- plus UTF-8-safe truncation for guild questions and answers.
test("utf8_character_limits_and_safe_truncation", function()
    local c = newClient("Vigil")
    local ns = c.ns
    local t0 = 1765400000
    local eAcute = "\195\169" -- UTF-8 U+00E9 (2 bytes, 1 letter)

    -- Mentor note and Epic petition accept 2500 accented characters (5000 bytes, 2500 <= 4000 chars)
    local plan = makeValidPlan(ns, "Squire", "Vigil", "Morth", t0, 1)
    local dec = ns.buildDecision(plan, nil, {outcome = "Approved", reviewer = "Rumor", reference = "BL-1", notes = "Ok", now = t0})
    local note2500 = string.rep(eAcute, 2500)
    local okNote = pcall(ns.buildMentorNote, plan, "Morth", note2500)
    check(okNote, "Mentor note must accept 2500 accented characters")

    local cust = ns.buildEpicCustomization(dec, {
        questId = "UDL-E-0001", mentor = "Morth",
        chapters = {"c1", "c2", "c3", "c4", "c5", "c6"},
        benefit = "Benefit", evidence = "Evidence", reference = "BL-E1", now = t0,
    })
    local erev = ns.buildEpicReview(cust, {outcome = "Approved", reviewer = "Rumor", reference = "BL-ER1", notes = "Ok", now = t0})
    local okEp = pcall(ns.buildEpicPetition, erev, {done = {true, true, true, true, true, true}, evidence = note2500, now = t0})
    check(okEp, "Epic petition must accept 2500 accented characters")

    -- Receive side also accepts 2500-char Mentor note
    local noteJson = ns.buildMentorNote(plan, "Morth", note2500)
    local roster = {
        Rumor = {rank = "Inner Council", seat = "Arch Lich"},
        Morth = {rank = "Knight"},
        Vigil = {rank = "Squire"},
    }
    local cdb = {}
    ns.receive(cdb, plan, "Vigil", "Rumor", roster, true)
    local nk = ns.receive(cdb, noteJson, "Morth", "Rumor", roster, true)
    check(nk == "note", "receive must accept 2500 accented-character Mentor note")

    -- Still rejects > 4000 characters
    local note4001 = string.rep(eAcute, 4001)
    check(not pcall(ns.buildMentorNote, plan, "Morth", note4001), "Mentor note must still reject 4001 characters")
    check(not pcall(ns.buildEpicPetition, erev, {done = {true, true, true, true, true, true}, evidence = note4001, now = t0}), "Epic petition must still reject 4001 characters")

    -- Guild notice accepts 350 accented letters (700 bytes, 350 <= 600 letters) and rejects 601
    local notice350 = string.rep(eAcute, 350)
    local okNotice, noticeJson = pcall(ns.buildGuildNotice, {author = "Rumor", text = notice350, title = string.rep(eAcute, 40), clock = t0})
    check(okNotice and type(noticeJson) == "string", "buildGuildNotice must accept 350 accented letters")
    local hdb = {}
    local hk = ns.receiveHall(hdb, noticeJson, ns.decode(noticeJson), "Rumor", "Vigil", roster)
    check(hk == "guild-notice", "receiveHall must accept 350 accented-letter guild notice")
    check(not pcall(ns.buildGuildNotice, {author = "Rumor", text = string.rep(eAcute, 601), clock = t0}), "buildGuildNotice must reject 601 accented letters")

    -- Guild question and answer truncation must not split a UTF-8 sequence
    local q200 = string.rep("a", 199) .. eAcute
    local qJson = ns.buildQuestion("Vigil", "Q-UTF8", q200, t0)
    local qRec = ns.decode(qJson)
    check(qRec.text == q200, "buildQuestion must keep 200-letter question ending in accented character intact")
    local q201 = string.rep("a", 199) .. eAcute .. "z"
    local qRec201 = ns.decode(ns.buildQuestion("Vigil", "Q-UTF8-2", q201, t0))
    check(qRec201.text == q200, "buildQuestion truncation at 200 letters must not cut mid-sequence")

    local sdb = {}
    ns.receiveSocial(sdb, qJson, qRec, "Vigil", "Rumor", roster, t0)
    local aJson = ns.buildAnswer("Morth", "Q-UTF8", q201, t0 + 1)
    local aRec = ns.decode(aJson)
    check(aRec.text == q200, "buildAnswer truncation at 200 letters must not cut mid-sequence")
    ns.receiveSocial(sdb, aJson, aRec, "Morth", "Rumor", roster, t0 + 1)
    check(sdb.questions["Q-UTF8"].text == q200 and sdb.questions["Q-UTF8"].answers[1].text == q200, "receiveSocial must preserve UTF-8-safe text")
end)

io.write(string.format("\nSummary: %d passed, %d failed\n", passed, #failed))
if #failed > 0 then os.exit(1) end

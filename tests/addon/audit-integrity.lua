-- Run with Lua 5.1 from the repository root.
-- Regression checks for saved Paths, shared roster matching, seal immutability,
-- recovery attribution, date validation, petition keys, UTF-8 IDs, Forever surnames,
-- bounty guards, Banner/War Camp tombstones, Blackrock Spire wings, Draft scoring,
-- Shield of the Fallen, Drill/Duel reminders, and multi-day War Camps.
-- Synthetic guild data only.

local showAll = arg and arg[1] == "--all"

local h = assert(io.open("tests/addon/panel.lua", "rb"))
local source = h:read("*a"):gsub("\r\n", "\n")
h:close()
local cut = assert(source:find("local vigil, morth, rumor = newClient", 1, true))
local newClient = assert(loadstring(source:sub(1, cut - 1) .. "return newClient"))()

local function check(ok, msg)
    if not ok then error(tostring(msg or "check failed"), 2) end
end

local cases = {}
local function case(name, fn)
    cases[#cases + 1] = {name = name, fn = fn}
end

-- 1. Older approved Path without mandatory list is kept; damaged Paths are dropped.
case("saved_path_mend", function()
    local c = newClient("Rumor")
    local ns = c.ns
    local oldDecision = {
        schema = "udl.ascension-council-review",
        version = 1,
        status = "Approved",
        review = {outcome = "Approved", recordedAt = "2026-01-01T00:00:00.000Z"},
        draft = {
            schema = "udl.ascension-plan",
            version = 1,
            rank = "Initiate",
            draftId = "draft-fixed-1",
            character = "Alder",
            mandatoryQuestIds = {"UDL-I-0001"},
            electiveQuestIds = {"UDL-IE-0003"},
        },
    }
    local oldPath = ns.approvedPath(oldDecision, "Alder")
    check(oldPath.mandatory == nil and oldPath.picks == nil, "older approved Path has no mandatory list")
    local keptOld, lostOld = ns.mendSaved({path = oldPath})
    check(lostOld == 0 and keptOld.path == oldPath and keptOld.path.id == "draft-fixed-1",
        "older approved Path without mandatory list must be kept")

    oldDecision.draft.draftId = "draft-picks-1"
    oldDecision.draft.mandatoryPicks = true
    local picksPath = ns.approvedPath(oldDecision, "Alder")
    local keptPicks, lostPicks = ns.mendSaved({path = picksPath})
    check(lostPicks == 0 and keptPicks.path == picksPath, "newer approved Path with mandatory list must be kept")

    local damaged = {
        {"non-table quests", {id = "p1", rank = "Initiate", quests = "bad"}},
        {"missing quests", {id = "p1", rank = "Initiate"}},
        {"empty quests", {id = "p1", rank = "Initiate", quests = {}}},
        {"missing id", {rank = "Initiate", quests = {"UDL-I-0001"}}},
        {"non-string id", {id = 7, rank = "Initiate", quests = {"UDL-I-0001"}}},
        {"missing rank", {id = "p1", quests = {"UDL-I-0001"}}},
        {"invalid rank", {id = "p1", rank = "Knight", quests = {"UDL-I-0001"}}},
        {"non-table mandatory", {id = "p1", rank = "Initiate", quests = {"UDL-I-0001"}, mandatory = "bad"}},
        {"picks missing mandatory", {id = "p1", rank = "Squire", quests = {"UDL-S-0001"}, picks = true}},
        {"empty table", {}},
    }
    for _, item in ipairs(damaged) do
        local res, dropped = ns.mendSaved({path = item[2]})
        check(res.path == nil and dropped == 1, "damaged Path must be dropped: " .. item[1])
    end
end)

-- 2. Shared roster matching for surnames, seats, duplicates, witnesses, openProposal, and shared first names.
case("forever_seats", function()
    local c = newClient("Off1")
    local ns, env = c.ns, c.env
    local now = env.time()
    local rows = {}
    env.GetNumGuildMembers = function() return #rows end
    env.GetGuildRosterInfo = function(i)
        local r = rows[i]
        if not r then return nil end
        return r[1], r[2], r[3], 60, "Warrior", "Orgrimmar", "", "", true, nil, "WARRIOR"
    end

    rows = {
        {"Arch Shadow-Forever", "Arch Lich", 1},
        {"Off1 Storm-Forever", "Officer", 2},
        {"Off2 Frost-Forever", "Officer", 2},
        {"Init1 Vale-Forever", "Initiate", 4},
    }
    local r1, d1 = ns.readRoster("Off1")
    check(r1.Off1 and r1.Off1.display == "Off1 Storm" and not r1["Off1 Storm"], "unique self row keeps display surname")
    check(not next(d1), "unique surname roster has no duplicates")

    local arch, officers = ns.seatsFromRoster(r1)
    check(arch == "Arch Shadow" and officers[1] == "Off1 Storm" and officers[2] == "Off2 Frost",
        "seatsFromRoster uses full display names")
    local seatJson = ns.buildSeatList({archLich = arch, officers = officers, by = "Off1", reference = "Seats", clock = now})
    local db = {}
    check(ns.receiveSeatList(db, seatJson, ns.decode(seatJson), "Off1", r1, true), "sealed seat list accepted")
    local r2 = ns.readRoster("Off2")
    ns.applySeats(db, r2)
    check(r2["Arch Shadow"].seat == "Arch Lich" and r2["Arch Shadow"].rank == "Inner Council", "Arch Lich keeps seat")
    check(r2["Off1 Storm"].seat == "Officer" and r2["Off1 Storm"].rank == "Inner Council", "proposing Officer keeps seat")
    check(r2.Off2.seat == "Officer" and r2.Off2.rank == "Inner Council", "receiving Officer keeps seat")

    -- Connected-realm duplicate on re-keyed self must lose seat and Inner Council rank.
    rows = {
        {"Off1 Storm-RealmA", "Officer", 2},
        {"Off1 Storm-RealmB", "Officer", 2},
        {"Arch Shadow-RealmA", "Arch Lich", 0},
    }
    local rDup, dDup = ns.readRoster("Off1")
    ns.applySeats({}, rDup, dDup)
    check(rDup.Off1.duplicate == true and rDup.Off1.seat == nil and rDup.Off1.rank == nil,
        "duplicate self loses seat and Inner Council rank")

    -- Unique surname witness & openProposal.
    rows = {
        {"Arch Shadow-Forever", "Arch Lich", 1},
        {"Off1 Storm-Forever", "Officer", 2},
        {"Off2 Frost-Forever", "Officer", 2},
        {"Init1 Vale-Forever", "Initiate", 4},
    }
    local rOff2 = ns.readRoster("Off2")
    local wdb = {witness = {["init1|ab12"] = {Off1 = true}}}
    local pet = {
        character = "Init1", questId = "UDL-I-0001",
        json = ns.exportPetition({
            schema = "udl.deed-petition", character = "Init1", rank = "Initiate",
            draftId = "D1", questId = "UDL-I-0001", status = "Submitted",
            authority = "Unverified manual record",
            evidence = "[BL-LOG ab12] 2026-12-20 18:00 - Boss: Mutanus - with UDL: Off1",
        }),
    }
    local _, needed, met = ns.integrityReport(wdb, pet, {pet}, rOff2)
    check(needed and met, "unique surname Officer witness matches by first name")

    local creditBy = function(who)
        return '{"schema":"udl.favor-credit","version":1,"character":"Init1","favor":5,"authorization":{"reviewer":"'
            .. who .. '","reference":"Ref"}}'
    end
    local sdb = {seals = {K = {json = creditBy("Off1"), sealers = {Off1 = "Officer"}, receivedAt = now}}}
    check(ns.openProposal(sdb, creditBy("Off2"), rOff2) ~= nil, "openProposal recognizes unique surname proposer")

    -- Two members sharing a first name: neither may receive a seat, a seal, or a rank via first-name matching.
    rows = {
        {"Arch Shadow-Forever", "Arch Lich", 0},
        {"Off1 Storm-Forever", "Officer", 2},
        {"Dusk Ashgrave-Forever", "Officer", 2},
        {"Dusk Frost-Forever", "Officer", 2},
        {"Rec1 Vale-Forever", "Recruit", 5},
    }
    local rSelf = ns.readRoster("Dusk")
    check(rSelf.Dusk == nil and rSelf["Dusk Ashgrave"] and rSelf["Dusk Frost"], "shared first name is not re-keyed")
    local rAmb = ns.readRoster("Off1")
    ns.applySeats({seatList = {archLich = "Arch Shadow", officers = {off1 = "Off1 Storm", dusk = "Dusk"}}}, rAmb)
    check(rAmb["Dusk Ashgrave"].seat == nil and rAmb["Dusk Ashgrave"].rank == nil, "first Dusk gets no seat via bare first name")
    check(rAmb["Dusk Frost"].seat == nil and rAmb["Dusk Frost"].rank == nil, "second Dusk gets no seat via bare first name")
    check(rAmb.Off1.seat == "Officer" and rAmb.Off1.rank == "Inner Council", "listed unique Officer keeps seat")

    rows = {
        {"Arch Shadow-Forever", "Arch Lich", 0},
        {"Off1 Storm-Forever", "Officer", 2},
        {"Dusk Ashgrave-Forever", "Officer", 2},
        {"Dusk Frost-Forever", "Recruit", 5},
        {"Rec1 Vale-Forever", "Recruit", 5},
    }
    local rMixed = ns.readRoster("Off1")
    local admitJson = ns.buildAdmission({
        character = "Rec1", reviewer = "Dusk", reference = "AdmitRef",
        admittedOn = "2026-12-20", now = now,
    })
    local sealJson = ns.buildSeal(admitJson, {Rec1 = true}, now)
    local sk = ns.receiveSeal({}, ns.decode(sealJson), "Dusk", "Off1", rMixed)
    check(sk == nil, "shared first name cannot give a seal")
    local rk = ns.receiveRank({}, ns.decode(admitJson), "Dusk", "Rec1", rMixed)
    check(rk == nil, "shared first name cannot grant a rank")
    local recK = ns.receive({}, admitJson, "Dusk", "Rec1", rMixed, true)
    check(recK == nil, "shared first name cannot exercise rank via ns.receive")
end)

-- 3. Seal immutability: kept entry text cannot be replaced and seals for one text never count for another.
case("seal_text_immutability", function()
    local c = newClient("Hollow")
    local ns, now = c.ns, c.env.time()
    local roster = {
        Rumor = {rank = "Inner Council", seat = "Officer"},
        Hollow = {rank = "Inner Council", seat = "Officer"},
        Grave = {rank = "Inner Council", seat = "Arch Lich"},
        Vigil = {rank = "Squire"},
    }
    local recA = ns.minify(ns.buildConductWarning({member = "Vigil", reason = "First note", reference = "T-A", by = "Rumor"}))
    local recB = ns.minify(ns.buildConductWarning({member = "Vigil", reason = "Second note", reference = "T-B", by = "Rumor"}))
    check(recA ~= recB, "two distinct records")
    local keyB = ns.fingerprint(recB)
    local keyA = ns.fingerprint(recA)
    local function sealB(who, db, me)
        return ns.receiveSeal(db, ns.decode(ns.buildSeal(recB, {Vigil = true})), who, me, roster)
    end

    -- Withdrawn 2-seal entry with heldBack receiving a different text from 3rd seat.
    local db1 = {seals = {[keyB] = {
        json = recA, schema = "udl.conduct-warning", subject = "Vigil",
        sealers = {Rumor = "Officer", Hollow = "Officer"},
        to = {Vigil = true}, receivedAt = now,
        withdrawn = "Rumor", done = true, heldBack = true,
    }}}
    local k1, w1 = sealB("Grave", db1, "Hollow")
    local e1 = db1.seals[keyB]
    check(k1 == nil and w1 == "conflicting record", "withdrawn 2-seal entry rejects different text")
    check(e1.json == recA and e1.withdrawn == "Rumor" and e1.done == true and e1.hold == nil, "kept entry stays untouched")
    check(e1.sealers.Grave == nil and not ns.sealsComplete(e1), "new seal is not combined with prior text")
    local posted = 0
    ns.releaseSeals(db1, {post = function() posted = posted + 1 end}, "Hollow", roster)
    check(posted == 0, "releaseSeals emits nothing for rejected text")

    -- Withdrawn 1-seal entry receiving a different text from 2nd seat.
    local db2 = {seals = {[keyB] = {
        json = recA, schema = "udl.conduct-warning", subject = "Vigil",
        sealers = {Rumor = "Officer"},
        to = {Vigil = true}, receivedAt = now,
        withdrawn = "Rumor", done = true,
    }}}
    local k2, w2 = sealB("Hollow", db2, "Grave")
    check(k2 == nil and w2 == "conflicting record" and db2.seals[keyB].json == recA and db2.seals[keyB].sealers.Hollow == nil,
        "withdrawn 1-seal entry rejects different text")

    -- ns.seal refuses conflicting text even when me already sealed the kept text.
    local db5 = {seals = {[keyB] = {
        json = recA, schema = "udl.conduct-warning", subject = "Vigil",
        sealers = {Rumor = "Officer", Hollow = "Officer"},
        to = {Vigil = true}, receivedAt = now,
    }}}
    local ok5 = pcall(ns.seal, db5, recB, {Vigil = true}, "Hollow", roster)
    check(not ok5 and db5.seals[keyB].json == recA and db5.seals[keyB].hold == nil, "ns.seal refuses conflicting text")

    -- Same-text crossed 3rd seal still completes.
    local db7 = {seals = {[keyA] = {
        json = recA, schema = "udl.conduct-warning", subject = "Vigil",
        sealers = {Rumor = "Officer", Hollow = "Officer"},
        to = {Vigil = true}, receivedAt = now,
        withdrawn = "Rumor", done = true, heldBack = true,
    }}}
    local k7 = ns.receiveSeal(db7, ns.decode(ns.buildSeal(recA, {Vigil = true})), "Grave", "Hollow", roster)
    check(k7 == "conduct-warning" and db7.seals[keyA].withdrawn == nil and db7.seals[keyA].done == true,
        "same-text crossed 3rd seal still completes")
end)

-- 4. Guild recovery bundle signer attribution & Arch Lich confirmation.
case("recovery_attribution", function()
    local c = newClient("Vigil")
    local ns, now = c.ns, c.env.time()
    local crew = {
        Vigil  = {rank = "Squire"},
        Morth  = {rank = "Knight"},
        Grave  = {rank = "Inner Council", seat = "Arch Lich"},
        Rumor  = {rank = "Inner Council", seat = "Officer"},
        Hollow = {rank = "Inner Council", seat = "Officer"},
        Wraith = {rank = "Inner Council", seat = "Officer"},
    }
    local function picksFor(rank)
        local rule, out, set, per, legacy = ns.PICK_RULES[rank], {}, {}, {0, 0, 0}, 0
        local function take(want)
            for _, id in ipairs(ns.pickable(rank)) do
                local q = ns.catalog[id]
                if #out < rule.picks and not set[id] and want(q) then
                    out[#out + 1], set[id] = id, true
                    local b = ns.branchOf(q.activity)
                    per[b] = per[b] + 1
                    if q.activity == "Legacy" then legacy = legacy + 1 end
                end
            end
        end
        take(function(q) return q.activity == "Legacy" and legacy < rule.legacy end)
        take(function(q) return per[ns.branchOf(q.activity)] < rule.perBranch end)
        take(function() return true end)
        return out
    end
    local electives = ns.questsFor("Squire", "Elective")
    table.sort(electives, function(a, b)
        local fa, fb = ns.catalog[a].favor, ns.catalog[b].favor
        if fa ~= fb then return fa < fb end
        return a < b
    end)
    local chosen, favor, set = {}, 0, {}
    for _ = 1, 10 do
        for _, id in ipairs(electives) do
            local q = ns.catalog[id]
            if favor < ns.PICK_TARGETS.Squire.oath and not set[id]
                and ns.treeRowOpen("Squire", ns.branchOf(q.activity), q.favor, set) then
                chosen[#chosen + 1], set[id] = id, true
                favor = favor + q.favor
            end
        end
    end
    local plan = ns.buildPlan({
        rank = "Squire", picks = picksFor("Squire"), character = "Vigil",
        mentor = "Morth", epic = "UDL-E-0004", electives = chosen, now = now - 5000,
    })
    local draftId = ns.decode(plan).draftId
    local approval = ns.buildDecision(plan, nil, {
        outcome = "Approved", reference = "R-1", notes = "ok", reviewer = "Grave", now = now - 200,
    })
    local archReject = ns.buildDecision(plan, nil, {
        outcome = "Rejected", reference = "R-2", notes = "declined", reviewer = "Grave", now = now - 100,
    })
    local officerRev = ns.buildDecision(plan, nil, {
        outcome = "Revision required", reference = "R-3", notes = "more", reviewer = "Rumor", now = now - 150,
    })
    local function bundle(list)
        local parts = {}
        for _, json in ipairs(list) do parts[#parts + 1] = ns.quote(json) end
        return '{"schema":"udl.recover-bundle","version":1,"character":"Vigil","records":[' .. table.concat(parts, ",") .. ']}'
    end
    local function send(db, list, from)
        local kind, n = ns.receive(db, bundle(list), from, "Vigil", crew)
        check(kind == "recover-bundle", "expected recover-bundle: " .. tostring(n))
        return n
    end

    local d1 = {judgments = {}, recovery = {askedAt = now - 60}}
    check(ns.receive(d1, approval, "Grave", "Vigil", crew, true) == "decision", "seed approved Path")
    check(send(d1, {archReject}, "Rumor") == 0, "single Officer copy waits")
    check(send(d1, {}, "Grave") == 0, "empty Arch Lich reply must not confirm another sender's unconfirmed record")
    check(d1.path and d1.path.id == draftId and d1.decisions[draftId].status == "Approved", "approved Path stays intact")

    local d2 = {judgments = {}, recovery = {askedAt = now - 60}}
    check(ns.receive(d2, approval, "Grave", "Vigil", crew, true) == "decision", "seed d2")
    check(send(d2, {archReject}, "Rumor") == 0 and send(d2, {archReject}, "Hollow") == 0,
        "two Officers without Arch Lich cannot apply an Arch Lich-attributed record")
    check(d2.path and d2.path.id == draftId, "d2 Path stays intact")

    local d4 = {judgments = {}, recovery = {askedAt = now - 60}}
    check(send(d4, {approval}, "Rumor") == 0 and d4.path == nil, "Officer alone waits")
    check(send(d4, {approval}, "Grave") == 1 and d4.path and d4.path.id == draftId, "genuine Arch + Officer restores Path")
    check(send(d4, {archReject}, "Grave") == 1 and d4.path == nil, "genuine Arch rejection applies")

    local d5 = {judgments = {}, recovery = {askedAt = now - 60}}
    check(send(d5, {officerRev}, "Hollow") == 0 and send(d5, {officerRev}, "Wraith") == 1,
        "two Officers recover Officer-signed unsealed decision")
end)

-- 5. ns.recordDated checks authorization.recordedAt even when review is nil.
case("authorization_date_check", function()
    local c = newClient("Vigil")
    local ns, now = c.ns, c.env.time()
    local okNow = ns.timestamp(now)
    local okEdge = ns.timestamp(now + ns.DATE_AHEAD)
    local tooAhead = ns.timestamp(now + ns.DATE_AHEAD + 1)

    check(ns.recordDated({schema = "udl.favor-credit", authorization = {recordedAt = tooAhead}}, now) == false,
        "authorization.recordedAt past DATE_AHEAD must be rejected when review is nil")
    check(ns.recordDated({schema = "udl.favor-credit", authorization = {recordedAt = "9999-12-31T23:59:59.000Z"}}, now) == false,
        "far-future authorization.recordedAt must be rejected")
    local kind, why = ns.receive({},
        '{"schema":"udl.favor-credit","version":1,"authorization":{"role":"Inner Council","reviewer":"Rumor","reference":"ref","recordedAt":"9999-12-31T23:59:59.000Z"}}',
        "Rumor", "Vigil", {})
    check(kind == nil and why == "dated in the future", "future favor-credit stops at receive gate")
    check(ns.recordDated({schema = "udl.favor-credit", authorization = {recordedAt = okNow}}, now) == true, "current authorization passes")
    check(ns.recordDated({schema = "udl.favor-credit", authorization = {recordedAt = okEdge}}, now) == true, "boundary authorization passes")
    check(ns.recordDated({schema = "udl.deed-review", review = {recordedAt = tooAhead}}, now) == false, "future review rejected")
end)

-- 6. petitionKey trims whitespace and udl.deed-petition validates quest before mutating existing entries.
case("petition_key_normalization", function()
    local c = newClient("Rumor")
    local ns, now = c.ns, c.env.time()
    local roster = {
        Alder = {rank = "Initiate"},
        Bramble = {rank = "Knight"},
        Rowan = {rank = "Inner Council", seat = "Officer"},
    }
    local draftId = "bl-test-alder-1"
    local onQuest = "UDL-I-0001"
    local offQuest = "UDL-IE-0005"
    local planJson = "{" .. table.concat({
        '"schema":"udl.ascension-plan"', '"version":1',
        '"draftId":' .. ns.quote(draftId),
        '"createdAt":' .. ns.quote(ns.timestamp(now - 3600)),
        '"character":"Alder"', '"rank":"Initiate"',
        '"mandatoryQuestIds":[' .. ns.quote(onQuest) .. ']',
        '"electiveQuestIds":["UDL-IE-0003"]',
        '"plannedElectiveFavor":5', '"status":"Draft"',
        '"requiredApprovals":["Inner Council"]',
    }, ",") .. "}"
    local function makePet(who, qid, ev)
        return ns.exportPetition({
            schema = "udl.deed-petition", version = 1,
            character = who, rank = "Initiate",
            draftId = draftId, questId = qid,
            evidence = ev, status = "Submitted",
            authority = "Unverified manual record",
        })
    end

    local dbA = {received = {[draftId] = {plan = planJson, status = "Approved", character = "Alder", rank = "Initiate"}}}
    local cleanPet = makePet("Alder", onQuest, "original proof")
    local k1, key1 = ns.receive(dbA, cleanPet, "Alder", "Rowan", roster, true)
    check(k1 == "petition" and key1 == "alder|Initiate|" .. draftId .. "|" .. onQuest, "saved key format preserved")
    local jYes = ns.buildJudgment(cleanPet, {outcome = "Verified", reference = "BL-1", notes = "ok", reviewer = "Rowan", now = now - 60})
    check(ns.receive(dbA, jYes, "Rowan", "Rowan", roster, true) == "judgment" and dbA.petitions[key1].status == "Verified", "verified")
    local cred = ns.buildCredit(jYes, {reference = "BL-C1", reviewer = "Rowan", now = now - 30})
    check(ns.receive(dbA, cred, "Rowan", "Rowan", roster, true) == "credit" and dbA.creditsIssued[key1] == true, "credit recorded")

    local verifiedJson = dbA.petitions[key1].json
    for _, padded in ipairs({" Alder", "Alder ", "  Alder  ", "\tAlder\n"}) do
        local pk = ns.petitionKey({character = padded, rank = "Initiate", draftId = draftId, questId = onQuest})
        check(pk == key1, "petitionKey trims whitespace")
        local kp, keyp = ns.receive(dbA, makePet(padded, onQuest, "extra"), "Alder", "Rowan", roster, true)
        check(kp == "petition" and keyp == key1, "padded petition maps to verified key")
    end
    local countA = 0
    for _ in pairs(dbA.petitions) do countA = countA + 1 end
    check(countA == 1 and dbA.petitions[key1].status == "Verified" and dbA.petitions[key1].json == verifiedJson,
        "no duplicate petitions created and Verified lock intact")

    -- Off-path quest must not overwrite or wipe an existing petition's judgment.
    local dbB = {received = {[draftId] = {plan = planJson, status = "Approved", character = "Alder", rank = "Initiate"}}}
    local offPet = makePet("Alder", offQuest, "prior proof")
    local jRej = ns.buildJudgment(offPet, {outcome = "Rejected", reference = "BL-2", notes = "off path", reviewer = "Rowan", now = now - 120})
    local kr, offKey = ns.receive(dbB, jRej, "Rowan", "Rowan", roster, true)
    check(kr == "judgment" and dbB.petitions[offKey].status == "Rejected", "setup rejected petition")
    local prevJson, prevJ = dbB.petitions[offKey].json, dbB.petitions[offKey].judgment
    local kb, whyb = ns.receive(dbB, makePet("Alder", offQuest, "new proof"), "Alder", "Rowan", roster, true)
    check(kb == nil and whyb == "quest is not on the approved Path", "off-path petition rejected")
    check(dbB.petitions[offKey].status == "Rejected" and dbB.petitions[offKey].judgment == prevJ and dbB.petitions[offKey].json == prevJson,
        "existing judgment not wiped by rejected off-path petition")
end)

-- 7. ns.closeDeparted keeps active surname guildmates while closing truly departed ones.
case("forever_departure_cleanup", function()
    local c = newClient("Vigil")
    local ns, now = c.ns, c.env.time()
    local roster = {
        ["Vigil Ash"]   = {full = "Vigil Ash-Forever",   rank = "Squire"},
        ["Alden Frost"] = {full = "Alden Frost-Forever", rank = "Knight"},
        ["Tarn Frost"]  = {full = "Tarn Frost-Forever",  rank = "Initiate"},
        ["Tarn Stone"]  = {full = "Tarn Stone-Forever",  rank = "Initiate"},
    }
    local d = {
        lfg = {Alden = {kind = "Dungeon", expires = now + 1800, at = now}, Tarn = {kind = "Raid", expires = now + 1800, at = now}, Morth = {kind = "Anything", expires = now + 1800, at = now}},
        duels = {asks = {Alden = {at = now}, Tarn = {at = now}, Morth = {at = now}}},
        warbands = {active = {leader = "Alden", open = true}, ambig = {leader = "Tarn", open = true}, gone = {leader = "Morth", open = true}},
        bounties = {
            active = {status = "Open", placer = "Alden"},
            ambig = {status = "Open", placer = "Tarn"},
            gone = {status = "Open", placer = "Morth"},
            goneFull = {status = "Open", placer = "Alden Gale"},
        },
        guildBounties = {
            active = {status = "Open", placer = "Alden", claims = {}, zones = {}, shares = 1, at = now, ends = now + 3600},
            gone = {status = "Open", placer = "Morth", claims = {}, zones = {}, shares = 1, at = now, ends = now + 3600},
        },
        bonds = {
            pairs = {keep = {a = "Vigil", b = "Alden"}, ambig = {a = "Vigil", b = "Tarn"}, drop = {a = "Vigil", b = "Morth"}},
            claims = {alden = {by = "Alden", to = "Vigil"}, morth = {by = "Morth", to = "Vigil"}},
        },
    }
    check(not ns.closeDeparted(d, roster, 5, "Vigil", now) and d.lfg.Morth, "partial roster refused")
    check(ns.closeDeparted(d, roster, 4, "Vigil", now), "closeDeparted runs on full surname roster")
    check(d.lfg.Alden and d.duels.asks.Alden and d.warbands.active.open and d.bounties.active.status == "Open"
        and d.guildBounties.active.status == "Open" and d.bonds.pairs.keep and d.bonds.claims.alden,
        "active surname member entries kept")
    check(d.lfg.Tarn and d.bounties.ambig.status == "Open" and d.bonds.pairs.ambig,
        "ambiguous shared first name not falsely wiped")
    check(not d.lfg.Morth and not d.duels.asks.Morth and not d.warbands.gone.open
        and d.bounties.gone.status == "Withdrawn" and d.bounties.goneFull.status == "Withdrawn"
        and d.guildBounties.gone.status == "Withdrawn" and not d.bonds.pairs.drop and not d.bonds.claims.morth,
        "departed entries closed")
end)

-- 8. Incoming whispers, map pins, raid loot rolls, Courier, and Records accept unique surname senders and refuse ambiguous ones.
case("forever_message_matching", function()
    local c = newClient("Rumor")
    local ns, G, p = c.ns, c.ns.panel, c.ns.panelEnv
    local now = c.env.time()

    local uniqueRoster = {
        Rumor = {full = "Rumor-Forever", display = "Rumor", rank = "Inner Council", seat = "Officer", online = true},
        ["Dusk Ashgrave"] = {full = "Dusk Ashgrave-Forever", display = "Dusk Ashgrave", rank = "Inner Council", seat = "Officer", online = true},
        ["Vigil Dawn"] = {full = "Vigil Dawn-Forever", display = "Vigil Dawn", rank = "Initiate", online = true},
    }
    local dupRoster = {
        Rumor = uniqueRoster.Rumor,
        ["Dusk Ashgrave"] = uniqueRoster["Dusk Ashgrave"],
        ["Dusk Frost"] = {full = "Dusk Frost-Forever", display = "Dusk Frost", rank = "Recruit", online = true},
    }

    -- G.stranger & G.otherRealm
    p.roster = uniqueRoster
    check(G.stranger("Dusk-Forever") == false and G.stranger("Dusk") == false, "unique surname sender accepted by G.stranger")
    check(G.otherRealm("Dusk-Forever", "WHISPER") == false, "same-realm Forever whisper accepted")
    check(G.otherRealm("Dusk-OtherRealm", "WHISPER") == true, "cross-realm whisper rejected")
    p.roster = dupRoster
    check(G.stranger("Dusk-Forever") == true and G.stranger("Dusk") == true, "ambiguous first name refused by G.stranger")

    -- Map.lua gm.receive
    G.gm.members = {}
    check(G.gm.receive("P:1413:5000:2500:MAGE:60", "Dusk-Forever", "Rumor", uniqueRoster, now) == true, "unique surname map pin accepted")
    check(G.gm.members["Dusk Ashgrave"] ~= nil and G.gm.members.Dusk == nil, "map pin keyed canonically")
    check(G.gm.receive("O", "Dusk-Forever", "Rumor", uniqueRoster, now + 1) == true and G.gm.members["Dusk Ashgrave"] == nil, "map pin cleared")
    check(G.gm.receive("P:1413:5000:2500:MAGE:60", "Dusk-Forever", "Rumor", dupRoster, now) == false, "ambiguous map pin refused")

    -- PanelRaid.lua G.rlGroupHeard
    local saveOn, saveTonight, saveNew, saveRl = G.rlOn, G.rlTonight, G.rlNew, G.rl
    local heardItem
    G.rlOn = function() return true end
    G.rlTonight = function() return "EV-test", {rule = "srb", org = "Rumor"} end
    G.rlNew = function(token, rule, item, id, event, lead)
        heardItem = item
        G.rl = {token = token, rule = rule, item = item, id = id, event = event, lead = lead, need = {}, paid = {}, rolls = {}}
    end
    p.roster = uniqueRoster; G.rl = nil; heardItem = nil
    check(G.rlGroupHeard("RI:7:srb:0:Runeblade", "Dusk-Forever") == "up" and heardItem == "Runeblade", "unique surname Officer starts raid loot roll")
    p.roster = dupRoster; G.rl = nil; heardItem = nil
    check(G.rlGroupHeard("RI:8:srb:0:Runeblade", "Dusk-Forever") == nil and heardItem == nil, "ambiguous first name cannot start raid loot roll")
    G.rlOn, G.rlTonight, G.rlNew, G.rl = saveOn, saveTonight, saveNew, saveRl

    -- Courier.lua onMessage / ACK / hello
    local cdb, heard = {}, {}
    local wire = ns.newCourier(cdb, {
        now = function() return now end, random = function() return 1 end,
        roster = function() return uniqueRoster end, send = function() end,
    }, function(json, from) heard[#heard + 1] = from; return true end)
    local outId = wire.post('{"schema":"udl.hello"}', {["Dusk Ashgrave"] = true}, "Test")
    wire.onMessage(ns.PREFIX, 'D:aa11:1:1:{"schema":"udl.test"}', "Dusk-Forever")
    wire.onMessage(ns.PREFIX, "A:" .. outId, "Dusk-Forever")
    check(heard[1] == "Dusk Ashgrave" and wire.known["Dusk Ashgrave"] == true and cdb.outbox[outId].to["Dusk Ashgrave"].done == true,
        "Courier resolves unique surname sender and ACK")

    local cdb2 = {}
    local wire2 = ns.newCourier(cdb2, {
        now = function() return now end, random = function() return 1 end,
        roster = function() return dupRoster end, send = function() end,
    }, function() return true end)
    local outId2 = wire2.post('{"schema":"udl.hello"}', {["Dusk Ashgrave"] = true, ["Dusk Frost"] = true}, "Test")
    wire2.onMessage(ns.PREFIX, "A:" .. outId2, "Dusk-Forever")
    wire2.hello("Dusk-Forever")
    check(not cdb2.outbox[outId2].to["Dusk Ashgrave"].done and not cdb2.outbox[outId2].to["Dusk Frost"].done,
        "ambiguous ACK confirms neither member")

    -- Records.lua ns.receive (catchup-ask, guild-notice, council-seal)
    local askShort = '{"schema":"udl.catchup-ask","version":1,"by":"Dusk","since":0}'
    check(ns.receive({}, askShort, "Dusk-Forever", "Rumor", uniqueRoster) == "catchup-ask", "unique surname catchup-ask accepted")
    check(ns.receive({}, askShort, "Dusk-Forever", "Rumor", dupRoster) == nil, "ambiguous catchup-ask refused")
    local noticeJson = ns.toJson({schema = "udl.guild-notice", version = 1, id = "n1", author = "Dusk", text = "Muster.", postedAt = ns.timestamp(now)})
    check(ns.receive({}, noticeJson, "Dusk-Forever", "Rumor", uniqueRoster) == "guild-notice", "unique surname guild notice accepted")
    check(ns.receive({}, noticeJson, "Dusk-Forever", "Rumor", dupRoster) == nil, "ambiguous guild notice refused")
end)

-- 9. ns.idOk accepts UTF-8 fallback IDs while rejecting control characters and delimiters.
case("utf8_member_ids", function()
    local c = newClient("Rumor")
    local ns, now = c.ns, c.env.time()
    local bjorn = "Bj\195\182rn"
    local elodie = "\195\137lodie"
    local bjornId = ns.nameId(bjorn)
    local elodieId = ns.nameId(elodie)

    check(ns.idOk(bjornId) and ns.idOk(elodieId), "ns.idOk accepts UTF-8 fallback IDs")
    check(ns.idOk("n:bj\195\182rn ash") and ns.idOk("Player-1-AAAA"), "ns.idOk accepts UTF-8 surname and Player GUID")
    for _, bad in ipairs({"", "ab", "n:a|b", "n:a#b", "n:a\nb", "n:a\0b", "n:a\tb", "n:" .. ("a"):rep(47)}) do
        check(not ns.idOk(bad), "ns.idOk rejects malformed ID")
    end

    local roster = {
        Rumor = {rank = "Inner Council", seat = "Officer", online = true},
        Vigil = {rank = "Squire", online = true},
        [bjorn] = {rank = "Knight", online = true},
        [elodie] = {rank = "Initiate", online = true},
    }
    local db = {}
    local function take(as, schema, fields, sender)
        fields.schema, fields.version, fields.by, fields.at = schema, 1, sender, fields.at or now
        local json = ns.toJson(fields)
        return ns.receivePve(db, json, ns.decode(json), sender, as, roster, now)
    end
    check(take("Rumor", "udl.skills", {pid = bjornId, teach = {"Tanking"}, learn = {}}, bjorn) == "pve", "skills accepts UTF-8 ID")
    check(take("Rumor", "udl.vouch", {pid = bjornId, forName = "Vigil", role = "tank", place = "Scholomance", on = true}, bjorn) == "pve", "vouch accepts UTF-8 ID")
    check(take("Rumor", "udl.concern", {pid = elodieId, id = "c1a", text = "Need help."}, elodie) == "pve", "concern accepts UTF-8 ID")
    check(take("Rumor", "udl.brought", {pid = bjornId, forName = "Vigil", source = "A guild event"}, bjorn) == "pve", "brought accepts UTF-8 ID")
    check(take("Rumor", "udl.after", {pid = elodieId, place = "Arathi Basin", ended = now - 100, well = 1, wrong = 2}, elodie) == "pve", "after accepts UTF-8 ID")
    check(not take("Rumor", "udl.after", {pid = "n:a|b", place = "Arathi Basin", ended = now - 100, well = 1, wrong = 2}, elodie), "after rejects pipe in ID")
end)

-- 10. Forever surnames in ns.dkpRead, udl.pve-relay, udl.raid-relay, and Raid Loot Other Give.
case("forever_pve_dkp", function()
    local c = newClient("Rumor")
    local ns, G, pe = c.ns, c.ns.panel, c.ns.panelEnv
    local now = c.env.time()

    local w1, p1, r1 = ns.dkpRead("Duskhelm Ashgrave +10 came late")
    check(w1 == "Duskhelm Ashgrave" and p1 == 10 and r1 == "came late", "dkpRead parses two-word surname")
    local w2, p2, r2 = ns.dkpRead(" Vigil +10 came late ")
    check(w2 == "Vigil" and p2 == 10 and r2 == "came late", "dkpRead keeps single-word names")
    for _, bad in ipairs({"Vigil 10", " +10 came late", "Duskhelm  Ashgrave +10 double", "Duskhelm\tAshgrave +10 tab", "Duskhelm|x +10 pipe", "Duskhelm-Realm +10 dash"}) do
        check(ns.dkpRead(bad) == nil, "dkpRead rejects unsafe input")
    end

    local crew = {
        Vigil = {rank = "Squire", online = true},
        Rumor = {rank = "Inner Council", online = true},
        ["Duskhelm Ashgrave"] = {rank = "Inner Council", online = true},
    }
    local gone = {Vigil = crew.Vigil, Rumor = crew.Rumor}
    local function send(db, who, schema, f, roster)
        f.schema, f.version, f.by, f.at = schema, 1, who, f.at or now
        return ns.receivePve(db, "", ns.decode(ns.toJson(f)), who, "Vigil", roster or crew, now + 100)
    end

    local src = {}
    check(send(src, "Duskhelm Ashgrave", "udl.pve-set", {key = "dkp-cap", value = 40, at = now + 1}) == "pve", "surname Officer sets cap")
    local toPass = ns.pveToPass(src, gone, now + 100, "m")
    check(#toPass == 1 and toPass[1].by == "Duskhelm Ashgrave", "pveToPass includes former surname Officer")
    local dst = {}
    local kind, info = send(dst, "Rumor", "udl.pve-relay", {list = toPass}, gone)
    check(kind == "pve" and #info.what == 1 and ns.pveNum(dst, "dkp-cap") == 40, "pve-relay accepts former surname Officer")

    local book = {}
    check(send(book, "Duskhelm Ashgrave", "udl.raid-line", {
        n = 1, b = 3, k = "give", event = "EV-f", day = "2027-01-15", place = "", who = {"Bone"}, pts = 12, why = "flasks", at = now + 1,
    }) == "pve", "surname Officer writes raid line")
    local relays = ns.raidRelay(book, gone, {}, 80)
    check(#relays == 1 and relays[1].name == "Duskhelm Ashgrave", "raidRelay emits surname Officer book")
    local fresh = {}
    check(send(fresh, "Rumor", "udl.raid-relay", {name = relays[1].name, b = relays[1].b, list = relays[1].list}, gone) == "pve"
        and ns.dkp(fresh, "Bone", now + 100) == 12, "raid-relay lands former surname Officer book")

    -- Refuse active surname Officer or malformed whitespace/pipe/dash.
    for _, badName in ipairs({"Duskhelm Ashgrave", " Duskhelm Ashgrave", "Duskhelm  Ashgrave", "Duskhelm|x", "Duskhelm-Realm"}) do
        check(send({}, "Rumor", "udl.raid-relay", {name = badName, b = 3, list = relays[1].list}, crew) == nil, "raid-relay refuses bad/active name")
    end

    -- Raid Loot "Other" Give preserves surname.
    local db = c.env.UDLBlackLedgerCharDB
    ns.pvePart(db, "rules")["EV-other"] = {rule = "dkp", n = 1, bonus = 0, by = "Rumor", at = now, when = "2027-01-14 10:00", starts = "2027-01-15 20:00", title = "Test", place = "", org = "Rumor"}
    local gave, keepPost = {}, G.pvePost
    G.pvePost = function(_, f) gave[#gave + 1] = f; return {what = "new"} end
    G.rl = {token = 777001, event = "EV-other", rule = "dkp", item = "Helm of Ash", price = 20, lead = pe.me, need = {}, rolls = {}, votes = {}, paid = {}}
    G.rlLeadBox("EV-other")
    local inp = G.box and G.box.inputs and G.box.inputs.Other
    check(inp ~= nil and type(inp.enter) == "function", "Other Give input and handler located")
    inp:SetText("  Duskhelm Ashgrave  ")
    inp.enter()
    G.pvePost = keepPost
    check(gave[1] and gave[1].to == "Duskhelm Ashgrave", "Other Give keeps surname: " .. tostring(gave[1] and gave[1].to))
end)

-- 11. Bounty status transitions, Resting/Closed auto-bounty claims, and guild-membership guard.
case("bounty_guards", function()
    local c = newClient("Rumor")
    local ns, t0 = c.ns, c.env.time()
    local today = ns.timestamp(t0):sub(1, 10)
    local crew = {
        CouncilA = {rank = "Inner Council", seat = "Officer"},
        KnightA  = {rank = "Knight"},
        HunterA  = {rank = "Recruit"},
        WitnessA = {rank = "Initiate"},
    }
    local function take(d, json, who)
        return ns.receiveBounty(d, json, ns.decode(json), who, "CouncilA", crew, today)
    end

    -- Removed cannot be overwritten to Withdrawn.
    local d1 = {}
    local placed = ns.buildBounty({placer = "KnightA", target = "FoeAlpha", gold = 50, reason = "test", days = 7, today = today, clock = t0})
    local bid = ns.decode(placed).id
    check(take(d1, placed, "KnightA") == "bounty", "bounty placed")
    local removed = ns.closeBounty(placed, "Removed", "CouncilA", t0 + 60)
    check(take(d1, removed, "CouncilA") == "bounty" and d1.bounties[bid].status == "Removed", "bounty removed")
    local withdrawn = ns.closeBounty(placed, "Withdrawn", "KnightA", t0 + 120)
    local k, why = take(d1, withdrawn, "KnightA")
    check(k == nil and why == "bounty is closed" and d1.bounties[bid].status == "Removed" and d1.bounties[bid].closedBy == "CouncilA",
        "placer cannot overwrite Removed with Withdrawn")

    -- Resting and Closed auto-bounties refuse claims; Open auto-bounty still accepts claims.
    local d2 = {ui = {}}
    ns.kosFact(d2, {k = "death", e = "FoeBeta", v = "KnightA", g = "Rivals", z = "Hillsbrad", c = "Rogue", s = "", at = t0}, t0)
    ns.kosSettle(d2, t0)
    ns.kosFact(d2, {k = "del", e = "FoeBeta", by = "CouncilA", at = t0 + 30}, t0 + 30)
    ns.kosSettle(d2, t0 + 30)
    local restB = d2.bounties[ns.autoBountyId("FoeBeta", 0)]
    check(restB and restB.status == "Resting", "auto-bounty resting")
    local restClaim = ns.buildBountyClaim(restB, "HunterA", {target = "FoeBeta", zone = "Hillsbrad", at = t0 + 60, witnesses = {}, source = "honorable kill"}, t0 + 60)
    check(take(d2, restClaim, "HunterA") == nil and not restB.claim, "Resting auto-bounty refuses claim")

    local d2b = {ui = {}}
    ns.kosFact(d2b, {k = "death", e = "FoeGamma", v = "KnightA", g = "Rivals", z = "Hillsbrad", c = "Rogue", s = "", at = t0}, t0)
    ns.kosSettle(d2b, t0)
    ns.kosFact(d2b, {k = "round", e = "FoeGamma", n = 1, day = today, at = t0 + 30}, t0 + 30)
    local closedB = d2b.bounties[ns.autoBountyId("FoeGamma", 0)]
    local closedClaim = ns.buildBountyClaim(closedB, "HunterA", {target = "FoeGamma", zone = "Hillsbrad", at = t0 + 60, witnesses = {}, source = "honorable kill"}, t0 + 60)
    check(take(d2b, closedClaim, "HunterA") == nil and not closedB.claim, "Closed auto-bounty refuses claim")

    local d2c = {ui = {}}
    ns.kosFact(d2c, {k = "death", e = "FoeDelta", v = "KnightA", g = "Rivals", z = "Hillsbrad", c = "Rogue", s = "", at = t0}, t0)
    ns.kosSettle(d2c, t0)
    local openB = d2c.bounties[ns.autoBountyId("FoeDelta", 0)]
    local okClaim = ns.buildBountyClaim(openB, "HunterA", {target = "FoeDelta", zone = "Hillsbrad", at = t0 + 60, witnesses = {}, source = "honorable kill"}, t0 + 60)
    check(take(d2c, okClaim, "HunterA") == "bounty-claim" and openB.claim ~= nil, "Open auto-bounty still accepts claim")

    -- Non-guild sender refused before bountyPending hold.
    local d3 = {}
    local stray = ns.buildBountyClaim({id = "NO-SUCH-1"}, "OutsiderA", {target = "FoeAlpha", zone = "Hillsbrad", at = t0 + 60, witnesses = {}, source = "honorable kill"}, t0 + 60)
    local sk, swhy = take(d3, stray, "OutsiderA")
    check(sk == nil and swhy == "not a guild member" and (not d3.bountyPending or not d3.bountyPending["NO-SUCH-1"]),
        "non-guild sender refused before hold")

    -- Held auto-bounty claim from guild member replays cleanly once kosSettle opens it.
    local d4 = {ui = {}}
    local autoId = ns.autoBountyId("FoeEcho", 0)
    local earlyClaim = ns.buildBountyClaim({id = autoId}, "HunterA", {target = "FoeEcho", zone = "Hillsbrad", at = t0 + 60, witnesses = {}, source = "honorable kill"}, t0 + 60)
    check(take(d4, earlyClaim, "HunterA") == "bounty-waiting", "guild claim waits")
    local savedRoster = ns.kosRoster
    ns.kosRoster = function() return crew end
    ns.kosFact(d4, {k = "death", e = "FoeEcho", v = "KnightA", g = "Rivals", z = "Hillsbrad", c = "Rogue", s = "", at = t0}, t0)
    ns.kosSettle(d4, t0 + 60)
    ns.kosRoster = savedRoster
    check(d4.bounties and d4.bounties[autoId] and d4.bounties[autoId].claim ~= nil, "held auto-bounty claim replays")
end)

-- 12. Lowered Banners and struck War Camps are not resurrected by replaying old raise/plan messages.
case("banner_camp_tombstones", function()
    local c = newClient("Rumor")
    local ns, now = c.ns, c.env.time()
    local roster = {
        Morth = {rank = "Knight"},
        Rumor = {rank = "Inner Council", seat = "Officer"},
    }

    local db = {}
    local raiseOld = ns.buildBanner("raise", "Morth", now)
    local lowerIC  = ns.buildBanner("lower", "Rumor", now + 10)
    local rumorNew = ns.buildBanner("raise", "Rumor", now + 15)
    local raiseNew = ns.buildBanner("raise", "Morth", now + 25)
    check(ns.receiveBanner(db, raiseOld, ns.decode(raiseOld), "Morth", roster, now) == "banner-raise", "initial raise")
    check(ns.receiveBanner(db, lowerIC, ns.decode(lowerIC), "Rumor", roster, now + 10) == "banner-lower", "IC lower")
    check(ns.receiveBanner(db, raiseOld, ns.decode(raiseOld), "Morth", roster, now + 12) == "banner-old" and ns.bannerNow(db, now + 12) == nil,
        "replaying lowered Banner does not resurrect it")
    check(ns.receiveBanner(db, rumorNew, ns.decode(rumorNew), "Rumor", roster, now + 15) == "banner-raise", "new leader raises")
    check(ns.receiveBanner(db, raiseOld, ns.decode(raiseOld), "Morth", roster, now + 20) == "banner-old" and ns.bannerNow(db, now + 20).by == "Rumor",
        "replaying lowered Banner does not overwrite newer Banner")
    local dbFresh = {}
    check(ns.receiveBanner(dbFresh, raiseOld, ns.decode(raiseOld), "Morth", roster, now) == "banner-raise", "setup fresh")
    check(ns.receiveBanner(dbFresh, lowerIC, ns.decode(lowerIC), "Rumor", roster, now + 10) == "banner-lower", "lower fresh")
    check(ns.receiveBanner(dbFresh, raiseNew, ns.decode(raiseNew), "Morth", roster, now + 25) == "banner-raise" and ns.bannerNow(dbFresh, now + 25).at == now + 25,
        "newer Banner opens cleanly after lower")

    local morthDb, rumorDb = {}, {}
    local planOld = ns.buildCamp("plan", "Morth", {id = "Morth-1000", at = now + 3600, place = "Crossroads", pieces = {"Cooking piece"}}, now)
    local strikeIC = ns.buildCamp("strike", "Rumor", {id = "Morth-1000"}, now + 10)
    local planNew = ns.buildCamp("plan", "Morth", {id = "Morth-1025", at = now + 7200, place = "Crossroads", pieces = {"Alchemy piece"}}, now + 25)
    check(ns.receiveCamp(morthDb, planOld, ns.decode(planOld), "Morth", roster, now) == "camp-plan", "planner stores camp")
    check(ns.receiveCamp(rumorDb, planOld, ns.decode(planOld), "Morth", roster, now) == "camp-plan", "Council stores camp")
    check(ns.receiveCamp(rumorDb, strikeIC, ns.decode(strikeIC), "Rumor", roster, now + 10) == "camp-strike", "Council strikes camp")
    local resync = ns.myCampRecords(morthDb, "Morth", now + 20)
    check(ns.receiveCamp(rumorDb, resync[1], ns.decode(resync[1]), "Morth", roster, now + 20) == "camp-old" and ns.campNow(rumorDb, now + 20) == nil,
        "replaying struck War Camp does not resurrect it")
    check(ns.receiveCamp(rumorDb, planNew, ns.decode(planNew), "Morth", roster, now + 25) == "camp-plan" and ns.campNow(rumorDb, now + 25).id == "Morth-1025",
        "newer War Camp opens cleanly after strike")
end)

-- 13. Upper vs Lower Blackrock Spire boss-based disambiguation across PvE systems.
case("blackrock_spire_wings", function()
    local c = newClient("Vigil")
    local ns = c.ns
    check(ns.dungeonName("Blackrock Spire") == "Lower Blackrock Spire", "1-arg default stays Lower Blackrock Spire")
    check(ns.dungeonName("Blackrock Spire", "Overlord Wyrmthalak") == "Lower Blackrock Spire", "Wyrmthalak -> LBRS")
    check(ns.dungeonName("Blackrock Spire", "General Drakkisath") == "Upper Blackrock Spire", "Drakkisath -> UBRS")
    check(ns.dungeonName("Lower Blackrock Spire", "General Drakkisath") == "Lower Blackrock Spire", "explicit LBRS stays LBRS")
    check(ns.isFinalBoss("Blackrock Spire", "General Drakkisath") == true, "Drakkisath passes isFinalBoss")
    check(ns.isFinalBoss("Blackrock Spire", "Overlord Wyrmthalak") == true, "Wyrmthalak passes isFinalBoss")

    local db = {}
    ns.runStart(db, 1000, "Blackrock Spire", "party", {"Vigil", "Morth"})
    ns.runBoss(db, "Pyroguard Emberseer", 1100)
    ns.runBoss(db, "General Drakkisath", 1200)
    local prog = ns.dungeonProgress(db)
    check(prog and prog.place == "Upper Blackrock Spire" and prog.finalDown == true, "Sacrifice progress resolves UBRS")

    local ubrsWeek
    for wk = 1, 500 do
        local w = ns.weeklyRite(wk)
        if w and w.place == "Upper Blackrock Spire" then ubrsWeek = wk; break end
    end
    check(ubrsWeek ~= nil, "UBRS Weekly Rite exists")
    local w = ns.weeklyRite(ubrsWeek)
    local hand = ns.riteNewHand("t-ubrs-1", "Vigil", w.cards, "", {"Vigil", "Morth"}, 1000, ubrsWeek, nil, true)
    ns.riteBind(hand, "Blackrock Spire", ns.dungeonName("Blackrock Spire"))
    check(hand.week == ubrsWeek, "riteBind keeps UBRS Weekly Rite until bosses decide")
    check(ns.riteCleared("Blackrock Spire", {"Pyroguard Emberseer", "General Drakkisath"}) == true, "riteCleared passes UBRS")
    local rec = ns.riteClose(hand, {minutes = 30, bosses = {{name = "Pyroguard Emberseer", at = 1100}, {name = "General Drakkisath", at = 1200}}, start = 1000}, nil, 2800)
    check(rec.cleared == true and rec.week == ubrsWeek and rec.place == "Upper Blackrock Spire", "riteClose resolves UBRS")

    local bingoU = ns.bingoRun({place = "Blackrock Spire", bosses = {"Pyroguard Emberseer", "General Drakkisath"}, with = {"Vigil", "Morth"}})
    check(bingoU[1] == "clear:Upper Blackrock Spire", "bingoRun emits UBRS clear")
    local dbR = {}
    ns.wantAdd(dbR, {name = "Draconic Deflector", place = "Upper Blackrock Spire", boss = "General Drakkisath"}, 1000)
    check(ns.wantRun(dbR, "Blackrock Spire", {{name = "General Drakkisath", at = 1200}}) == 1, "wantRun counts UBRS")
    check(ns.masteryAdd(dbR, "Blackrock Spire", {"Pyroguard Emberseer", "General Drakkisath"}, 2, 1000) == "Upper Blackrock Spire", "masteryAdd credits UBRS")
    local dbU = {}
    check(ns.unfinDone(dbU, "Blackrock Spire", "General Drakkisath") == true and dbU.unfinished.done["Upper Blackrock Spire"]["General Drakkisath"] == true, "unfinDone credits UBRS")
end)

-- 14. First reporter of a corroborated guild dungeon run receives Draft clear points regardless of arrival order.
case("draft_first_reporter", function()
    local c = newClient("Vigil")
    local ns = c.ns
    local week = ns.mondayWeek(c.env.time())
    local start = ns.mondayStart(week) + 3600
    local now = start + 1800
    local roster = {Alpha = {rank = "Squire"}, Beta = {rank = "Initiate"}, Gamma = {rank = "Knight"}}
    local function makeRun(by, with)
        return {by = by, place = "Shadowfang Keep", kind = "party", minutes = 30, deaths = 0, bosses = {"Archmage Arugal"}, with = with, start = start}
    end

    local db1 = {ui = {}}
    check(ns.receiveRun(db1, makeRun("Alpha", {"Beta"}), "Alpha", roster, now) == "run-waiting", "first waits")
    check(ns.receiveRun(db1, makeRun("Beta", {"Alpha"}), "Beta", roster, now) == "run", "second confirms")
    check(ns.draftPoints(db1, "Alpha", week) == 3 and ns.draftPoints(db1, "Beta", week) == 3, "both Alpha and Beta get +3 Draft points")

    local db2 = {ui = {}}
    check(ns.receiveRun(db2, makeRun("Beta", {"Alpha"}), "Beta", roster, now) == "run-waiting", "reverse first waits")
    check(ns.receiveRun(db2, makeRun("Alpha", {"Beta"}), "Alpha", roster, now) == "run", "reverse second confirms")
    check(ns.draftPoints(db2, "Alpha", week) == 3 and ns.draftPoints(db2, "Beta", week) == 3, "reverse order gives identical +3 Draft points")

    local db3 = {ui = {}}
    ns.scribeNote(db3, "run", {with = {"Alpha", "Beta"}}, "Alpha", start)
    check(ns.draftPoints(db3, "Alpha", week) == 3 and ns.draftPoints(db3, "Beta", week) == 3, "no double-counting when sender already in with")
end)

-- 15. Shield of the Fallen rejects self-sends and stale deaths past SHIELD_KEEP while honoring fresh avenges across PC clock skew.
case("shield_avenged_guards", function()
    local c = newClient("MemberA")
    local ns, env = c.ns, c.env
    local now = env.time()
    local roster = {MemberA = {rank = "Squire", online = true}, MemberB = {rank = "Knight", online = true}}

    local dbSelf = {}
    ns.warDeath(dbSelf, now - 60, "FoeA", "Warrior", "Ashenvale", true)
    local selfJson = ns.buildAvenged("MemberA", "MemberA", "FoeA", now)
    check(ns.receive(dbSelf, selfJson, "MemberA", "MemberA", roster) == nil, "self-sent udl.avenged rejected")

    local dbOld = {}
    local oldAt = now - ns.SHIELD_KEEP - 60
    ns.warDeath(dbOld, oldAt, "FoeOld", "Rogue", "Ashenvale", true)
    local oldJson = ns.buildAvenged("MemberB", "MemberA", "FoeOld", oldAt + 10)
    check(ns.receive(dbOld, oldJson, "MemberB", "MemberA", roster) == nil, "stale udl.avenged rejected")
    check(ns.shieldFallen(dbOld, {by = "MemberB", enemy = "FoeOld", at = oldAt + 10}, now) == 0, "stale death pays 0")

    local dbFresh = {}
    ns.warDeath(dbFresh, now + 600, "FoeFresh", "Mage", "Ashenvale", true)
    ns.warRecord(dbFresh).deaths[1].serverAt = now - 60
    local freshJson = ns.buildAvenged("MemberB", "MemberA", "FoeFresh", now)
    local kind, rec = ns.receive(dbFresh, freshJson, "MemberB", "MemberA", roster)
    check(kind == "avenged" and ns.shieldFallen(dbFresh, rec, now) == 2, "fresh avenge pays 2 Souls across local PC clock skew")
end)

-- 16. G.minutesBetween handles space-separated realm timestamps and fires Drill/Duel night 15-minute reminders.
case("drill_minutes_between", function()
    local c = newClient("Rumor")
    local rawTime = c.env.time
    c.env.time = function(t) return type(t) == "table" and os.time(t) or rawTime() end
    local ns, G, pe = c.ns, c.ns.panel, c.ns.panelEnv
    local db = pe.db

    check(G.minutesBetween("2026-12-11T20:00", "2026-12-11T20:15") == 15, "ISO T timestamps return 15")
    check(G.minutesBetween("2026-12-11 20:00", "2026-12-11 20:15") == 15, "space timestamps return 15")
    check(G.minutesBetween("2026-12-11 23:50", "2026-12-12 00:05") == 15, "cross-midnight space timestamps return 15")
    check(G.minutesBetween("2026-12-11 20:15", "2026-12-11 20:00") == -15, "past timestamps return -15")
    check(G.minutesBetween("not-a-date", "2026-12-11 20:15") == nil, "invalid timestamp returns nil")

    local nowRealm = G.realmNow()
    for _, ev in ipairs({
        {id = "EV-drill-t", kind = "Drill", title = "Evening Drill"},
        {id = "EV-duel-t", kind = "Duel night", title = "Evening Duels"},
    }) do
        local json = ns.buildEvent({
            id = ev.id, organizer = "Rumor", kind = ev.kind, place = "Durotar",
            title = ev.title, startsAt = "2026-12-11 20:15", size = 10, now = nowRealm,
        })
        check(ns.receiveCalendar(db, json, ns.decode(json), "Rumor", "Rumor", pe.roster) == "event", "calendar event stored")
    end
    local fired, origAlert = {}, G.alert
    G.alert = function(kind, text, opts)
        if kind == "drill" and opts and opts.subject then fired[opts.subject] = (fired[opts.subject] or 0) + 1 end
    end
    G.reminded = {}
    G.fightTick(c.env.time())
    G.fightTick(c.env.time())
    G.alert = origAlert
    check(fired["EV-drill-t"] == 1 and fired["EV-duel-t"] == 1, "both Drill and Duel night 15-minute reminders fire once")
end)

-- 17. War Camps planned >24 hours ahead (up to CAMP_AHEAD = 7 days) pass ns.recordDated and ns.receive.
case("warcamp_multiday_dating", function()
    local c = newClient("Vigil")
    local ns, now = c.ns, c.env.time()
    local roster = {Alder = {rank = "Inner Council"}, Birch = {rank = "Squire"}}
    local function planJson(offset, sentAt)
        return ns.buildCamp("plan", "Alder", {
            id = "Alder-" .. now, at = now + offset, place = "Arathi Highlands",
            map = 1417, x = 0.4, y = 0.5, pieces = {"Cooking piece"},
        }, sentAt or now)
    end

    local js3d = planJson(3 * 86400)
    check(ns.recordDated(ns.decode(js3d), now) == true, "3-day War Camp passes recordDated")
    local db3 = {}
    local k3 = ns.receive(db3, js3d, "Alder", "Birch", roster)
    check(k3 == "camp-plan" and db3.camp and db3.camp.at == now + 3 * 86400, "3-day War Camp accepted by ns.receive")

    local js7d = planJson(ns.CAMP_AHEAD)
    check(ns.recordDated(ns.decode(js7d), now) == true, "7-day boundary War Camp passes recordDated")
    local jsOver = planJson(ns.CAMP_AHEAD + 1)
    check(ns.recordDated(ns.decode(jsOver), now) == false, "War Camp > 7 days rejected")
    local jsBadSent = planJson(3 * 86400, now + 2 * 86400)
    check(ns.recordDated(ns.decode(jsBadSent), now) == false, "War Camp with future sent rejected")
    check(ns.recordDated({schema = "udl.camp", version = 1, by = "Alder", map = 1440, x = 0.4, y = 0.5, zone = "Ashenvale", at = now + 3 * 86400}, now) == false,
        "Guild Campfire udl.camp stays capped at DATE_AHEAD")
end)

local failed = 0
for i, item in ipairs(cases) do
    local ok, err = pcall(item.fn)
    if showAll then
        print(string.format("%2d. %-28s %s%s", i, item.name, ok and "PASS" or "FAIL", ok and "" or (" -- " .. tostring(err))))
    end
    if not ok then
        failed = failed + 1
        if not showAll then error(item.name .. ": " .. tostring(err), 0) end
    end
end
if failed > 0 then
    error(failed .. " of " .. #cases .. " checks failed.", 0)
end
print("Integrity audit passed: " .. #cases .. " checks.")

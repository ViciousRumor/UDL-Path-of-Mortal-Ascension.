-- Run with Lua 5.1 from the repository root.
-- Regression checks for record validation, rank gates, timestamp bounds,
-- replay protection, and client API guards.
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

local function pveJson(ns, schema, by, fields, now)
    local t = {schema = schema, version = 1, by = by, at = now}
    for k, v in pairs(fields or {}) do t[k] = v end
    return ns.toJson(t)
end

local function makeValidPlan(ns, rank, who, now, mentor)
    local rule = ns.PICK_RULES[rank]
    local picks, per, have = {}, {0, 0, 0}, {}
    local legacyNeed, perNeed, totalNeed = rule.legacy or 0, rule.perBranch or 4, rule.picks or 15
    for _, id in ipairs(ns.pickable(rank)) do
        local q = ns.catalog[id]
        local b = q and ns.branchOf(q.activity)
        if b and q.activity == "Legacy" and #picks < legacyNeed then
            picks[#picks + 1] = id; have[id] = true; per[b] = per[b] + 1
        end
    end
    for _, id in ipairs(ns.pickable(rank)) do
        local q = ns.catalog[id]
        local b = q and ns.branchOf(q.activity)
        if b and not have[id] and per[b] < perNeed then
            picks[#picks + 1] = id; have[id] = true; per[b] = per[b] + 1
        end
    end
    for _, id in ipairs(ns.pickable(rank)) do
        if #picks >= totalNeed then break end
        if not have[id] then
            picks[#picks + 1] = id; have[id] = true
        end
    end
    local byFavor = {}
    for _, id in ipairs(ns.questsFor(rank, "Elective")) do byFavor[#byFavor + 1] = id end
    table.sort(byFavor, function(a, b)
        local fa, fb = ns.catalog[a].favor, ns.catalog[b].favor
        if fa ~= fb then return fa < fb end
        return a < b
    end)
    local elec, set, favor, need = {}, {}, 0, ns.oathFloor(rank, true)
    for _, id in ipairs(byFavor) do
        if favor < need then
            set[id] = true
            if ns.treeValid(rank, set) then
                elec[#elec + 1] = id; favor = favor + ns.catalog[id].favor
            else
                set[id] = nil
            end
        end
    end
    return ns.buildPlan({rank = rank, character = who, mentor = mentor, picks = picks, electives = elec, now = now})
end

-- 1. Plan and petition rank validation, Bone Tree check, cross-member draft guard, examination reset.
case("plan_and_petition_rank_guards", function()
    local c = newClient("Rumor")
    local ns, now = c.ns, c.env.time()
    local ro = {
        Rumor = {rank = "Inner Council", seat = "Officer"},
        Grave = {rank = "Inner Council", seat = "Arch Lich"},
        Morth = {rank = "Knight"},
        Alder = {rank = "Initiate"},
        Ghost = {},
    }
    -- Promoted Squire whose roster still says Initiate
    local db = {judgments = {}, members = {alder = {rank = "Squire", entry = "2026-12-01"}}}
    local sqPlan = makeValidPlan(ns, "Squire", "Alder", now, "Morth")
    local k1 = ns.receive(db, sqPlan, "Alder", "Rumor", ro)
    check(k1 == "plan", "promoted Squire Path must be accepted before WoW rank updates")
    -- Unmapped/nil rank sender refused
    local ghostPlan = makeValidPlan(ns, "Initiate", "Ghost", now)
    local k2 = ns.receive(db, ghostPlan, "Ghost", "Rumor", ro)
    check(k2 == nil, "sender with nil rank must be refused")

    -- Bone Tree row-skip rejected in checkPlan
    local badDraft = ns.decode(makeValidPlan(ns, "Initiate", "Alder", now))
    local highOath
    local rows1 = ns.treeRows("Initiate", 1)
    local topF = rows1[#rows1]
    for _, id in ipairs(ns.questsFor("Initiate", "Elective")) do
        local q = ns.catalog[id]
        if ns.branchOf(q.activity) == 1 and q.favor == topF then highOath = id; break end
    end
    badDraft.electiveQuestIds = {highOath}
    badDraft.plannedElectiveFavor = ns.catalog[highOath].favor
    local okTree = pcall(ns.checkPlan, badDraft)
    check(not okTree, "checkPlan must reject Bone Tree row skips on pick-15 Paths")

    -- Cross-member draftId petition refused, rank mismatch refused, changed evidence clears examinations
    local pAlder = makeValidPlan(ns, "Initiate", "Alder", now)
    local dAlder = ns.decode(pAlder)
    local cdb = {received = {[dAlder.draftId] = {character = "Alder", rank = "Initiate", status = "Approved", plan = pAlder}}, petitions = {}}
    local qId = dAlder.mandatoryQuestIds[1]
    local crossPet = ns.exportPetition(ns.petition({id = dAlder.draftId, character = "Morth", rank = "Initiate", quests = {qId}}, qId, "proof"))
    local kc = ns.receive(cdb, crossPet, "Morth", "Rumor", ro)
    check(kc == nil, "petition citing another member draftId must be refused")

    local pet1 = ns.exportPetition(ns.petition({id = dAlder.draftId, character = "Alder", rank = "Initiate", quests = {qId}}, qId, "proof one"))
    local pk1, key1 = ns.receive(cdb, pet1, "Alder", "Rumor", ro)
    check(pk1 == "petition", "own petition accepted")
    cdb.petitions[key1].examinations = {Morth = '{"recommendation":"Clear"}'}
    local pet2 = ns.exportPetition(ns.petition({id = dAlder.draftId, character = "Alder", rank = "Initiate", quests = {qId}}, qId, "proof two"))
    ns.receive(cdb, pet2, "Alder", "Rumor", ro)
    check(cdb.petitions[key1].examinations == nil, "changed petition evidence must clear stale examinations")
end)

-- 2. Seal withdrawal isolation, 3-seal precedence, ISO review dates, unsealed import check, depth-1 jsonPart.
case("seal_withdrawal_and_precedence", function()
    local c = newClient("Rumor")
    local ns, now = c.ns, c.env.time()
    local ro = {
        Grave = {rank = "Inner Council", seat = "Arch Lich"},
        Rumor = {rank = "Inner Council", seat = "Officer"},
        Hollow = {rank = "Inner Council", seat = "Officer"},
        Vigil = {rank = "Initiate"},
    }
    -- Withdrawn 1-seal proposal must not accumulate refused seals
    local sdb = {seals = {}, judgments = {}}
    local ruling = ns.buildRuling("Rumor", "Notice", "Text", "Reason", false, now - 10)
    local _, key = ns.receiveSeal(sdb, ns.decode(ns.buildSeal(ruling, {Rumor = true, Grave = true, Hollow = true}, now - 10)), "Rumor", "Rumor", ro)
    ns.receiveWithdraw(sdb, ns.decode(ns.buildWithdraw(key, "Rumor", now - 5)), "Rumor", "Rumor", ro)
    local kH = ns.receiveSeal(sdb, ns.decode(ns.buildSeal(ruling, {Rumor = true, Grave = true, Hollow = true}, now - 4)), "Hollow", "Rumor", ro)
    local kG = ns.receiveSeal(sdb, ns.decode(ns.buildSeal(ruling, {Rumor = true, Grave = true, Hollow = true}, now - 3)), "Grave", "Rumor", ro)
    check(kH == nil and kG == nil and sdb.seals[key].withdrawn == "Rumor" and not ns.sealsComplete(sdb.seals[key], ro),
        "withdrawn 1-seal proposal must not execute on later seals")

    -- 3-sealed Approval supersedes unsealed single-Officer Rejection
    local pJson = makeValidPlan(ns, "Initiate", "Vigil", now - 100)
    local appr = ns.buildDecision(pJson, nil, {outcome = "Approved", reference = "R1", notes = "ok", reviewer = "Rumor", now = now - 50})
    local rej = ns.buildDecision(pJson, nil, {outcome = "Rejected", reference = "R2", notes = "no", reviewer = "Hollow", now = now - 10})
    local cdb, mdb = {received = {}, judgments = {}}, {judgments = {}}
    ns.receive(cdb, rej, "Hollow", "Rumor", ro)
    ns.receive(mdb, rej, "Hollow", "Vigil", ro)
    ns.receive(cdb, appr, "Rumor", "Rumor", ro, true)
    ns.receive(mdb, appr, "Rumor", "Vigil", ro, true)
    local did = ns.decode(pJson).draftId
    check(cdb.received[did].status == "Approved" and mdb.path and mdb.path.id == did,
        "3-sealed approval must supersede unsealed single-Officer rejection")

    -- recordDated rejects non-ISO review/authorization recordedAt
    check(not ns.recordDated({schema = "udl.deed-review", review = {recordedAt = "zzzz"}}, now), "non-ISO review.recordedAt rejected")
    check(not ns.recordDated({schema = "udl.favor-credit", authorization = {recordedAt = "9999"}}, now), "non-ISO authorization.recordedAt rejected")

    -- unsealedImportAllowed rejects unconfirmed pre-Dec-12 deed-review
    local oldDeed = {schema = "udl.deed-review", status = "Verified", petition = {questId = "UDL-I-0001"}, review = {recordedAt = "2026-12-11T00:00:00.000Z"}}
    check(not ns.unsealedImportAllowed(oldDeed, {judgmentRecords = {}}), "unconfirmed pre-rule deed-review import rejected")

    -- Depth-1 jsonPart
    local raw = '{"x":{"draft":{"bad":1}},"s":"\\"draft\\":{\\"bad\\":2}","draft":{"good":3}}'
    check(ns.jsonPart(raw, "draft") == '{"good":3}', "jsonPart must match only top-level object")
    check(ns.jsonPart('{"x":{"draft":{"bad":1}}}', "draft") == nil, "jsonPart must not match nested key")
end)

-- 3. Evidence tag stripping, Epic customization/offering checks, Campaign judgment & witness checks.
case("epic_campaign_and_evidence_guards", function()
    local c = newClient("Rumor")
    local ns, G, db, now = c.ns, c.ns.panel, c.ns.panelEnv.db, c.env.time()

    -- sendEvidenceText strips BL tags even when fulllog is off
    ns.setFeature(db.ui, "fulllog", false)
    local out = G.sendEvidenceText("My note\n  [BL-LOG 1|kill|x]\nprefix [BL-MATCH 1|Morth]", "UDL-I-0001")
    check(not out:find("BL%-LOG") and not out:find("BL%-MATCH") and out:find("My note", 1, true),
        "sendEvidenceText must strip BL tags with fulllog off")
    check(#ns.parseLogLines("prefix [BL-LOG a1|kill|x|y]") == 0, "parseLogLines requires line start")
    check(next((ns.parseMatches("prefix [BL-MATCH a1|Morth]"))) == nil, "parseMatches requires line start")

    -- Epic customization & petition integrity + self-mentor rejected
    local epicId
    for id, q in pairs(ns.catalog) do if q.category == "Epic" then epicId = id; break end end
    local ro = {Rumor = {rank = "Inner Council", seat = "Officer"}, Morth = {rank = "Knight"}, Vigil = {rank = "Squire"}, Bone = {rank = "Initiate"}}
    local badSelf = ns.decode(makeValidPlan(ns, "Squire", "Vigil", now, "Morth"))
    badSelf.mentor = "Vigil"
    check(not pcall(ns.checkPlan, badSelf), "checkPlan must refuse self-mentor")

    local sqPlan = makeValidPlan(ns, "Squire", "Vigil", now, "Morth")
    local sqDec = ns.buildDecision(sqPlan, nil, {outcome = "Approved", reference = "SQ1", notes = "ok", reviewer = "Rumor", now = now})
    local did = ns.decode(sqPlan).draftId
    local edb = {received = {[did] = {character = "Vigil", rank = "Squire", status = "Approved", plan = sqPlan}}, epics = {}}
    local fakeCust = ns.toJson({schema = "udl.epic-customization", version = 1, draftId = did, character = "Vigil", mentor = "Bone",
        questId = epicId, chapters = {{name = "Revelation", objective = "a"}, {name = "Trial", objective = "b"}, {name = "Crucible", objective = "c"},
        {name = "Confrontation", objective = "d"}, {name = "Reckoning", objective = "e"}, {name = "Offering", objective = "f"}}, benefit = "b", evidence = "e"})
    check(ns.receiveEpic(edb, fakeCust, ns.decode(fakeCust), "Bone", "Rumor", ro) == nil, "non-Knight/non-mentor epic customization refused")

    local realCust = ns.buildEpicCustomization(sqDec, {questId = epicId, chapters = {"a", "b", "c", "d", "e", "f"}, benefit = "b", evidence = "e", mentor = "Morth", reference = "EC1", now = now})
    local realRev = ns.buildEpicReview(realCust, {outcome = "Approved", reference = "R1", notes = "ok", reviewer = "Rumor", now = now})
    edb.epics[did] = {character = "Vigil", mentor = "Morth", customization = realCust, review = realRev, status = "Approved"}
    local badPet = ns.decode(ns.buildEpicPetition(realRev, {done = {true, true, true, true, true, true}, evidence = "proof", now = now}))
    badPet.review.customization.benefit = "altered"
    check(ns.receiveEpicPetition(edb, ns.toJson(badPet), badPet, "Vigil", "Rumor", ro) == nil, "altered epic offering review refused")

    -- Campaign judgment out-of-order populates petition & witness blocked after Verified
    local campId
    for id, q in pairs(ns.catalog) do if q.category == "Campaign" and q.rank == "Initiate" and q.campaign == ns.CAMPAIGNS[1] then campId = id; break end end
    local op = ns.buildOperation({campaign = ns.CAMPAIGNS[1], start = "2026-12-01", ["end"] = "2026-12-30", leader = "Morth", objectives = "obj", reviewer = "Rumor", reference = "R1", now = now - 500})
    op = ns.advanceOperation(op, {reviewer = "Rumor", reference = "R1b", now = now - 450})
    local asg = ns.buildAssignment(op, {character = "Bone", rank = "Initiate", questId = campId, reviewer = "Rumor", reference = "R1c", now = now - 400})
    local cpet = ns.buildCampaignPetition(asg, {evidence = "proof", now = now - 300})
    local cwit = ns.buildCampaignWitness(cpet, {outcome = ns.TESTIMONY[1], observations = "saw it", reviewer = "Morth", reference = "W1", now = now - 200})
    local cjud = ns.buildCampaignJudgment(cpet, cwit, {outcome = "Verified", reference = "R2", notes = "good", reviewer = "Rumor", now = now - 100})
    local cdb2 = {campaignDeeds = {}}
    check(ns.receiveCampaign(cdb2, cjud, ns.decode(cjud), "Rumor", "Rumor", ro) == "campaign-judgment", "out-of-order campaign judgment accepted")
    local dKey, dEntry = next(cdb2.campaignDeeds)
    check(dKey and type(dEntry.petition) == "string" and type(dEntry.assignment) == "string", "campaign judgment populates missing petition")
    local badWit = ns.buildCampaignWitness(cpet, {outcome = ns.TESTIMONY[2] or ns.TESTIMONY[1], observations = "changed", reviewer = "Morth", reference = "W2", now = now - 50})
    check(ns.receiveCampaign(cdb2, badWit, ns.decode(badWit), "Morth", "Rumor", ro) == nil, "campaign witness refused after Verified")
    local badJud = ns.decode(cjud); badJud.favorAwarded = true
    check(ns.receiveCampaign({}, ns.toJson(badJud), badJud, "Rumor", "Rumor", ro) == nil, "campaign judgment with favorAwarded=true refused")
end)

-- 4. Readiness separate caps, re-admission reset, inbox rank check, P1->P2->P3 carryover, duplicate petition, full recovery.
case("ranks_readiness_carryover_and_recovery", function()
    local c = newClient("Rumor")
    local ns, now = c.ns, c.env.time()
    local ro = {
        Grave = {rank = "Inner Council", seat = "Arch Lich"},
        Rumor = {rank = "Inner Council", seat = "Officer"},
        Hollow = {rank = "Inner Council", seat = "Officer"},
        Morth = {rank = "Knight"},
        Vigil = {rank = "Initiate"},
    }
    -- Separate Mandatory & Oath Favor caps in readiness
    local p1Json = makeValidPlan(ns, "Initiate", "Vigil", now - 500)
    local p1 = ns.decode(p1Json)
    local quests, ver, cred = {}, {}, {}
    local mCount = 0
    for _, id in ipairs(p1.mandatoryQuestIds) do
        quests[#quests+1] = id; ver[id] = true
        if mCount < 10 then cred[id] = ns.questFavor(id, true); mCount = mCount + 1 end
    end
    local extraOath = 0
    for _, id in ipairs(p1.electiveQuestIds) do
        quests[#quests+1] = id; ver[id] = true
        cred[id] = ns.questFavor(id, true) + 50
        extraOath = extraOath + cred[id]
    end
    local rCheck = ns.readiness({rank = "Initiate", quests = quests, verified = ver, credited = cred, entry = "2020-01-01", today = "2026-12-30", picks = true})
    check(not rCheck.ready, "readiness must require both Mandatory and Oath Favor targets separately")

    -- Re-admission from Squire -> Initiate clears stale state & Council filters prior-life Paths
    local admJson = ns.buildAdmission({character = "Vigil", reviewer = "Rumor", reference = "A1", notes = "back", admittedOn = "2026-12-20", now = now - 10})
    local sqOld = makeValidPlan(ns, "Squire", "Vigil", now - 1000, "Morth")
    local sqDec = ns.buildDecision(sqOld, nil, {outcome = "Approved", reference = "S1", notes = "ok", reviewer = "Rumor", now = now - 900})
    local initOld = makeValidPlan(ns, "Initiate", "Vigil", now - 2000)
    local initDec = ns.buildDecision(initOld, nil, {outcome = "Approved", reference = "I1", notes = "ok", reviewer = "Rumor", now = now - 1900})
    local cdb = {members = {vigil = {rank = "Squire", entry = "2026-01-01", mentor = "Morth", epicVerified = true}}, received = {}, petitions = {}}
    ns.receive(cdb, initDec, "Rumor", "Rumor", ro, true)
    ns.receive(cdb, sqDec, "Rumor", "Rumor", ro, true)
    ns.receive(cdb, admJson, "Rumor", "Rumor", ro, true)
    check(cdb.members.vigil.epicVerified == nil and cdb.members.vigil.mentor == nil, "re-admission clears Council epicVerified & mentor")
    check(ns.approvedPlan(cdb, "Vigil", "Initiate") == nil, "Council ignores prior-life Initiate Path after Squire re-admission")
    local mdb = {udlRank = "Squire", path = nil, planPicks = {x = true}, epicVerified = true, mentor = "Morth", judgments = {}}
    ns.receive(mdb, admJson, "Rumor", "Vigil", ro, true)
    check(mdb.planPicks == nil and mdb.epicVerified == nil and mdb.mentor == nil, "re-admission clears member state even when db.path is nil")

    -- importInbox / pathIsNext refuses Initiate Path after Squire promotion when db.path == nil
    local promDb = {udlRank = "Squire", path = nil, judgments = {}, decisions = {}}
    local imp = ns.importInbox(promDb, "Vigil", {initDec})
    check(imp == 0 and promDb.path == nil, "importInbox must refuse lower-rank Path when db.path is nil")

    -- P1 -> P2 -> P3 preserves carried verified judgments & credits, and P1 -> P2 accepts late P1 Verified review + Arch Lich undo
    local qShared = p1.mandatoryQuestIds[1]
    local qOnly1 = p1.mandatoryQuestIds[2]
    local path1 = {id = p1.draftId, rank = "Initiate", character = "Vigil", picks = true, quests = {qShared, qOnly1}}
    local path2 = {id = "P2-init", rank = "Initiate", character = "Vigil", picks = true, quests = {qOnly1}}
    local path3 = {id = "P3-init", rank = "Initiate", character = "Vigil", picks = true, quests = {qShared, qOnly1}}
    local sdb = {judgments = {}, credits = {}, decisions = {[p1.draftId] = {status = "Approved", json = initDec}}}
    ns.storePath(sdb, path1)
    sdb.judgments[qShared] = {status = "Verified", recordedAt = ns.timestamp(now - 200)}
    sdb.credits[qShared] = {favor = 10}
    ns.storePath(sdb, path2)
    check(sdb.judgments[qShared] == nil, "off-path judgment still removed from db.judgments")
    ns.storePath(sdb, path3)
    check(sdb.judgments[qShared] and sdb.judgments[qShared].status == "Verified", "returning to P3 restores carried Verified judgment")

    -- Duplicate petition does not wipe Rejected status on Council
    local pDup = ns.exportPetition(ns.petition(path1, qShared, "same proof"))
    local cdbDup = {received = {[p1.draftId] = {character = "Vigil", rank = "Initiate", status = "Approved", plan = p1Json}}, petitions = {}}
    local _, pKey = ns.receive(cdbDup, pDup, "Vigil", "Rumor", ro)
    local rejD = ns.buildJudgment(pDup, {outcome = "Rejected", reference = "R1", notes = "nope", reviewer = "Rumor", now = now - 20})
    ns.receive(cdbDup, rejD, "Rumor", "Rumor", ro)
    check(cdbDup.petitions[pKey].status == "Rejected", "deed rejected")
    ns.receive(cdbDup, pDup, "Vigil", "Rumor", ro)
    check(cdbDup.petitions[pKey].status == "Rejected" and cdbDup.petitions[pKey].judgment ~= nil, "replayed identical petition must not wipe Rejected status")

    -- Consensus recovery restores Path A carryover + Epic/Campaign/Rank
    local pAJson = makeValidPlan(ns, "Initiate", "Vigil", now - 400)
    local pBJson = makeValidPlan(ns, "Initiate", "Vigil", now - 300)
    local decA = ns.buildDecision(pAJson, nil, {outcome = "Approved", reference = "DA", notes = "ok", reviewer = "Rumor", now = now - 350})
    local decB = ns.buildDecision(pBJson, nil, {outcome = "Approved", reference = "DB", notes = "ok", reviewer = "Rumor", now = now - 250})
    local dA = ns.decode(pAJson)
    local qA = dA.mandatoryQuestIds[1]
    local petA = ns.exportPetition(ns.petition({id = dA.draftId, character = "Vigil", rank = "Initiate", quests = dA.mandatoryQuestIds}, qA, "proofA"))
    local judA = ns.buildJudgment(petA, {outcome = "Verified", reference = "JA", notes = "ok", reviewer = "Rumor", now = now - 320, picks = true})
    local credA = ns.buildCredit(judA, {reviewer = "Rumor", reference = "CA", now = now - 310, picks = true})
    local recBundle = '{"schema":"udl.recover-bundle","version":1,"character":"Vigil","records":['
        .. table.concat({ns.quote(decA), ns.quote(decB), ns.quote(judA), ns.quote(credA)}, ",") .. "]}"
    local recDb = {judgments = {}, recovery = {askedAt = now - 30}}
    ns.receive(recDb, recBundle, "Rumor", "Vigil", ro)
    ns.receive(recDb, recBundle, "Grave", "Vigil", ro)
    check(recDb.path and recDb.path.id == ns.decode(pBJson).draftId and recDb.credits and recDb.credits[qA],
        "consensus recovery must restore carried-over Path A deed and credit on Path B")
end)

-- 5. Linked-alt witness & examination checks, linked-alt vouching & whitespace place checks.
case("witness_alts_and_vouches", function()
    local c = newClient("Rumor")
    local ns, now = c.ns, c.env.time()
    local ro = {Rumor = {rank = "Inner Council", seat = "Officer"}, Morth = {rank = "Knight"}, Vigil = {rank = "Squire"}, Ash = {rank = "Squire"}}
    local db = {
        hellos = {
            morth = {character = "Morth", main = "Vigil", alts = {}},
            vigil = {character = "Vigil", alts = {morth = true, ash = true}},
            ash = {character = "Ash", main = "Vigil", alts = {}},
        },
        witness = {["vigil|e1"] = {Morth = true}},
    }
    local pJson = ns.exportPetition(ns.petition({id = "D1", character = "Vigil", rank = "Squire", quests = {"UDL-SE-0001"}}, "UDL-SE-0001", "Proof\n[BL-LOG e1] 2026-12-20 12:00 - Kill - with UDL: Morth"))
    local _, needed, met = ns.integrityReport(db, {character = "Vigil", questId = "UDL-SE-0001", json = pJson}, {}, ro)
    check(needed and not met, "linked Knight alt must not satisfy witness rule")
    local exam = ns.buildExamination(pJson, {recommendation = "Recommend approval", checks = {original = true, objectives = true, duplicate = true}, observations = "ok", knight = "Morth", reference = "E1", now = now})
    check(ns.receiveExamination(db, exam, ns.decode(exam), "Morth", "Inner Council", "Knight") == nil, "linked Knight alt cannot examine own alt")

    -- People vouches: linked alts blocked & whitespace place rejected
    local vdb = {hellos = db.hellos}
    local ctx = {who = "Morth", rank = "Knight", roster = ro, now = now}
    check(ns.PVE_RECORDS["udl.vouch"].take(vdb, {forName = "Vigil", place = "Stratholme", role = "Healer", at = now}, ctx) == nil, "linked alt cannot vouch for main")
    check(ns.PVE_RECORDS["udl.vouch"].take(vdb, {forName = "Rumor", place = "   ", role = "Healer", at = now}, ctx) == nil, "whitespace place rejected")
    ns.PVE_RECORDS["udl.vouch"].take(vdb, {forName = "Rumor", place = "Stratholme", role = "Healer", at = now}, ctx)
    ns.PVE_RECORDS["udl.vouch"].take(vdb, {forName = "Rumor", place = "Stratholme", role = "Healer", at = now}, {who = "Ash", rank = "Squire", roster = ro, now = now})
    local list = ns.vouchesFor(vdb, "Rumor")
    check(#list == 0 or list[1].n == 1, "two linked alts vouching same player must count once")
end)

-- 6. Raid plan organizer check, Raid loot RI rule guard, Reserve refusal own-seen & decoy timestamps.
case("raid_plan_loot_and_refusals", function()
    local c = newClient("Rumor")
    local ns, G, db, now = c.ns, c.ns.panel, c.ns.panelEnv.db, c.env.time()
    local ro = {Rumor = {rank = "Inner Council", seat = "Officer"}, Morth = {rank = "Knight"}, Vigil = {rank = "Squire"}, Bone = {rank = "Squire"}}

    -- Non-IC sender submitting raid-plan for unknown event via r.org
    local rpDb = {events = {}}
    local fakePlan = pveJson(ns, "udl.raid-plan", "Vigil", {event = "EV-fake", org = "Vigil", title = "MC", place = "Molten Core", starts = "2027-01-01 20:00", raid = {"Vigil"}, groups = {}, bench = {}}, now)
    check(ns.receivePve(rpDb, fakePlan, ns.decode(fakePlan), "Vigil", "Rumor", ro, now) == nil, "non-IC raid-plan for unknown event refused")

    -- RI rule override blocked
    db.events = {["EV-sr"] = {id = "EV-sr", kind = "Raid", place = "Molten Core", startsAt = "2027-01-01 20:00", organizer = "Morth"}}
    ns.pvePart(db, "rules")["EV-sr"] = {rule = "sr", n = 1, bonus = 0, starts = "2027-01-01 20:00", org = "Morth", at = now - 100, log = {}}
    G.rl = nil
    local oldGrp = G.rlGroup
    G.rlGroup = function() return {"Rumor", "Morth"} end
    local resBad = G.rlGroupHeard("RI:99:lc:12345:Fake Blade:0:EV-sr", "Morth")
    G.rlGroup = oldGrp
    check(resBad == nil and G.rl == nil, "RI message with mismatched rule must be ignored")

    -- Own on-time reserve survives late refusal, and decoy reservedAt does not block earlier refusal
    local oldRealm = ns.realmWhen
    ns.realmWhen = function() return "2027-01-01 19:00" end
    local rDb = {}
    ns.pvePart(rDb, "rules")["EV-sr"] = {rule = "sr", n = 1, bonus = 0, starts = "2027-01-01 20:00", org = "Rumor", at = now - 500, log = {}}
    local ownRes = pveJson(ns, "udl.raid-reserve", "Vigil", {event = "EV-sr", when = "2027-01-01 19:00", items = {{i = "Blade", id = 5}}}, now - 400)
    ns.receivePve(rDb, ownRes, ns.decode(ownRes), "Vigil", "Vigil", ro, now - 400)
    ns.realmWhen = function() return "2027-01-01 20:30" end
    local ref1 = pveJson(ns, "udl.reserve-refusal", "Rumor", {event = "EV-sr", subject = "Vigil", reservedAt = now - 400, starts = "2027-01-01 20:00", when = "2027-01-01 19:00", seen = "2027-01-01 20:30"}, now)
    ns.receivePve(rDb, ref1, ns.decode(ref1), "Rumor", "Vigil", ro, now)
    check(#ns.reservesOf(rDb, "EV-sr", "Vigil") > 0, "own on-time reserve must survive late refusal")

    -- Decoy refusal at now does not block refusal at now - 1000
    ns.realmWhen = function() return "2027-01-03 20:00" end
    local oDb = {}
    ns.pvePart(oDb, "rules")["EV-sr"] = {rule = "sr", n = 1, bonus = 0, starts = "2027-01-01 20:00", org = "Rumor", at = now - 2000, log = {}}
    for _, w in ipairs({"Morth", "Bone"}) do
        local dec = pveJson(ns, "udl.reserve-refusal", w, {event = "EV-sr", subject = "Vigil", reservedAt = now, starts = "2027-01-01 20:00", when = "2027-01-01 19:00", seen = "2027-01-03 20:00"}, now)
        ns.receivePve(oDb, dec, ns.decode(dec), w, "Rumor", ro, now)
    end
    for _, w in ipairs({"Morth", "Bone"}) do
        local realRef = pveJson(ns, "udl.reserve-refusal", w, {event = "EV-sr", subject = "Vigil", reservedAt = now - 1000, starts = "2027-01-01 20:00", when = "2027-01-01 19:00", seen = "2027-01-03 20:00"}, now + 5)
        ns.receivePve(oDb, realRef, ns.decode(realRef), w, "Rumor", ro, now + 5)
    end
    local lateRes = pveJson(ns, "udl.raid-reserve", "Vigil", {event = "EV-sr", when = "2027-01-01 19:00", items = {{i = "Blade", id = 5}}}, now - 1000)
    ns.realmWhen = function() return "2027-01-01 19:00" end
    ns.receivePve(oDb, lateRes, ns.decode(lateRes), "Vigil", "Rumor", ro, now + 10)
    ns.realmWhen = oldRealm
    check(#ns.reservesOf(oDb, "EV-sr", "Vigil") == 0, "decoy refusal must not immunize earlier late reserve")
end)

-- 7. Bone Deck card cap/weekly/participant/riteClose checks, Runs boss/minutes merge, Spelunker aliases, ntCtx leader level.
case("bonedeck_runs_and_spelunker", function()
    local c = newClient("Vigil")
    local ns, G, env, db, now = c.ns, c.ns.panel, c.env, c.ns.panelEnv.db, c.env.time()
    local ro = {Vigil = {rank = "Squire"}, Morth = {rank = "Knight"}}

    -- Rite record >5 cards capped, wrong weekly cleared, participant broken card enforced
    local rdb = {}
    local rBook = ns.rites(rdb)
    rBook.hand = {id = "H1", place = "The Deadmines", leader = "Morth", party = {"Morth", "Vigil"}, cards = {"chain", "silence"},
        accepted = {Morth = true, Vigil = true}, live = true, liveAt = now - 600, broken = {chain = true}, deaths = 2, locked = true, lockedAt = now - 600}
    ns.runs(rdb).list = {{place = "The Deadmines", kind = "party", start = now - 600, minutes = 20, bosses = {"Sneed", "Edwin VanCleef"}, with = {"Morth"}}}
    local manyCards = {"chain", "silence", "nores", "notrink", "unbuffed", "bare", "nobuffs", "noflask"}
    local recJ = ns.buildBoneRite("Morth", "record", {id = "H1", place = "The Deadmines", party = {"Morth", "Vigil"},
        cards = manyCards, kept = manyCards, bosses = 5, minutes = 20, deaths = 0, week = ns.riteWeek(now)}, now)
    local _, info = ns.receiveRite(rdb, ns.decode(recJ), "Morth", ro, now, "Vigil")
    local rec = info and info.rec
    check(rec and #rec.cards <= ns.RITE_HAND_MAX and rec.deaths >= 2 and rec.week == nil,
        "receiveRite must cap cards, enforce participant deaths, and validate weekly rite")
    for _, k in ipairs(rec.kept) do check(k ~= "chain", "participant broken card must not remain in kept") end

    -- Runs boss dedup, real-boss agreement, max minutes on merge
    local runDb = {}
    local rA = ns.buildRun("Vigil", {place = "The Deadmines", kind = "party", start = now - 2000, minutes = 30, bosses = {"Sneed"}, deaths = 0, with = {"Morth"}})
    local rB = ns.buildRun("Morth", {place = "The Deadmines", kind = "party", start = now - 2001, minutes = 5, bosses = {"Sneed"}, deaths = 0, with = {"Vigil"}})
    ns.receiveRun(runDb, ns.decode(rB), "Morth", ro, now)
    ns.receiveRun(runDb, ns.decode(rA), "Vigil", ro, now)
    check(runDb.guildRuns and runDb.guildRuns[1] and runDb.guildRuns[1].minutes == 30, "shorter minutes must not win merge")
    local runDb2 = {}
    local rFake = ns.buildRun("Morth", {place = "The Deadmines", kind = "party", start = now - 2000, minutes = 30, bosses = {"Sneed", "FakeBoss1", "FakeBoss2"}, deaths = 0, with = {"Vigil"}})
    ns.receiveRun(runDb2, ns.decode(rA), "Vigil", ro, now)
    ns.receiveRun(runDb2, ns.decode(rFake), "Morth", ro, now)
    check(not runDb2.guildRuns or #runDb2.guildRuns == 0, "unlisted extra bosses must fail runAgrees")

    -- Spelunker LEGACY_DUNGEONS alias & bosses
    check(ns.dungeonName("Excavation Site") == "Excavation Site: Wetlands", "Excavation Site alias present")
    for _, p in ipairs(ns.LEGACY_DUNGEONS) do
        if p.boss then
            local key = ns.dungeonName(p.place) or ns.placeKey(p.place)
            local def = ns.DUNGEON_BOSSES[key]
            local found = false
            for _, b in ipairs(def and def.bosses or {}) do if ns.plainName(b) == ns.plainName(p.boss) then found = true end end
            for _, w in ipairs(def and def.wings or {}) do
                if w.final and ns.plainName(w.final) == ns.plainName(p.boss) then found = true end
                for _, b in ipairs(w.bosses or {}) do if ns.plainName(b) == ns.plainName(p.boss) then found = true end end
            end
            check(found, "LEGACY_DUNGEONS boss missing from DUNGEON_BOSSES: " .. tostring(p.place) .. " / " .. tostring(p.boss))
        end
    end

    -- G.ntCtx reads UnitIsGroupLeader level
    local oldGrp, oldLead, oldLvl, oldEx = env.IsInGroup, env.UnitIsGroupLeader, env.UnitLevel, env.UnitExists
    env.IsInGroup = function() return true end
    env.UnitExists = function(u) return u == "player" or u == "party1" end
    env.UnitIsGroupLeader = function(u) return u == "party1" end
    env.UnitLevel = function(u) return u == "player" and 20 or 60 end
    local ctx = G.ntCtx({levels = {20, 60}})
    env.IsInGroup, env.UnitIsGroupLeader, env.UnitLevel, env.UnitExists = oldGrp, oldLead, oldLvl, oldEx
    check(ctx.lead == 60, "G.ntCtx must use actual group leader level")
end)

-- 8. Oracle stake mult/bounds/echo-protection and Draft case-insensitive pick refusal.
case("games_oracle_and_draft", function()
    local c = newClient("Rumor")
    local ns, now = c.ns, c.env.time()
    local ro = {Rumor = {rank = "Inner Council", seat = "Officer"}, Morth = {rank = "Knight"}, Vigil = {rank = "Squire"}, Bone = {rank = "Squire"}, Bramble = {rank = "Squire"}}

    local gdb = {}
    local p = {id = "P1", type = "bane", subject = "Foe", by = "Rumor", at = now - 600, closes = now + 3600, stakes = {}}
    ns.games(gdb).oracle.P1 = p
    -- Stake before p.at refused
    local earlyStake = ns.decode(ns.buildGame("Vigil", "stake", {id = "P1", side = "yes", souls = 10, mult = 150}, now - 700))
    check(ns.receiveGame(gdb, earlyStake, "Vigil", ro, now, "Rumor") == nil, "stake before p.at must be refused")

    -- Self-reported mult ignored
    local s1 = ns.decode(ns.buildGame("Morth", "stake", {id = "P1", side = "yes", souls = 20, mult = 150}, now - 500))
    ns.receiveGame(gdb, s1, "Morth", ro, now - 500, "Rumor")
    local expectedMult = ns.oracleMult(p, "yes")
    local s2 = ns.decode(ns.buildGame("Vigil", "stake", {id = "P1", side = "yes", souls = 10, mult = 150}, now - 400))
    ns.receiveGame(gdb, s2, "Vigil", ro, now - 400, "Rumor")
    check(p.stakes.Vigil and p.stakes.Vigil.mult == expectedMult and expectedMult < 150, "receiveGame must compute oracleMult instead of trusting record.mult")

    -- Own stake stamped on guild echo survives late peer refusal
    local vdb = {}
    ns.games(vdb).oracle.P1 = {id = "P1", type = "bane", subject = "Foe", by = "Rumor", at = now - 600, closes = now + 3600, stakes = {}}
    local ownStake = ns.decode(ns.buildGame("Vigil", "stake", {id = "P1", side = "yes", souls = 10, mult = 150}, now - 200))
    ns.receiveGame(vdb, ownStake, "Vigil", ro, now - 200, "Vigil") -- local write
    ns.receiveGame(vdb, ownStake, "Vigil", ro, now - 199, "Vigil") -- GUILD echo
    check(ns.games(vdb).oracle.P1.stakes.Vigil.seenAt == now - 199, "own stake echo stamps seenAt")
    for _, w in ipairs({"Morth", "Bone"}) do
        local ref = {schema = "udl.bonegame", version = 1, kind = "refusal", by = w, at = now + 2000,
            id = "P1", subject = "Vigil", stakedAt = now - 200, side = "yes", souls = 10}
        ns.receiveGame(vdb, ref, w, ro, now + 2000, "Vigil")
    end
    check(ns.games(vdb).oracle.P1.stakes.Vigil ~= nil, "echoed on-time own stake survives late peer refusal")

    -- Oracle kill after closes ignored
    ns.oracleNoteKill(gdb, "Foe", p.closes + 10)
    check(ns.oracleAnswer(gdb, p, p.closes + 20) == "no", "kill after p.closes must not answer yes")

    -- Draft lowercase pick refusal resolved case-insensitively
    local wk = ns.mondayWeek(now)
    local openEnd = ns.mondayStart(wk) + ns.DRAFT_PICK_DAYS * 86400
    local lateNow = openEnd + ns.lateGrace() + 60
    local ddb = {pve = {on = {{openEnd - 600, lateNow}}}}
    local latePick = ns.decode(ns.buildGame("Vigil", "pick", {week = wk, pick = "bramble"}, openEnd - 10))
    local rk, _, repJson = ns.receiveGame(ddb, latePick, "Vigil", ro, lateNow, "Rumor")
    local rep = repJson and ns.decode(repJson)
    check(rk == nil and rep and rep.pick == "Bramble", "late lowercase draft pick refusal must resolve canonical name")
end)

-- 9. Bounty debt protection, KoS catch-up auth & stamp removal, Mercy overwrite/battle/future-stamp, war-tag kill check, catch-up gank timestamp, Bounty input & Crown snapshot cleanup.
case("bounty_kos_strikes_and_mercy", function()
    local c = newClient("Rumor")
    local ns, G, env, pe, db, now = c.ns, c.ns.panel, c.env, c.ns.panelEnv, c.ns.panelEnv.db, c.env.time()
    local ro = {
        Grave = {rank = "Inner Council", seat = "Arch Lich"},
        Rumor = {rank = "Inner Council", seat = "Officer"},
        Morth = {rank = "Knight"},
        Vigil = {rank = "Squire"},
        Bone = {rank = "Recruit"},
    }
    -- Claimed bounty refuses backdated Withdrawn & KoS pledge=0 wipe
    local bdb = {}
    local bJson = ns.buildBounty({placer = "Morth", target = "FoeOne", gold = 50, reason = "gank", days = 7, today = "2026-12-20", clock = now - 500})
    local bObj = ns.decode(bJson)
    ns.receiveBounty(bdb, bJson, bObj, "Morth", "Rumor", ro)
    local clJson = ns.buildBountyClaim({id = bObj.id}, "Vigil", {target = "FoeOne", zone = "Durotar", at = now - 200, source = "honorable kill"}, now - 200)
    ns.receiveBounty(bdb, clJson, ns.decode(clJson), "Vigil", "Rumor", ro)
    local backW = ns.decode(bJson); backW.status = "Withdrawn"; backW.updatedAt = bObj.placedAt
    check(ns.receiveBounty(bdb, ns.toJson(backW), backW, "Morth", "Rumor", ro) == nil and ns.bountyOwed(bdb.bounties[bObj.id]),
        "backdated Withdrawn must not erase claimed bounty debt")

    -- Fractional gold & self-bounty rejected
    local fracB = ns.decode(bJson); fracB.id = "B-frac"; fracB.gold = 1.5
    check(ns.receiveBounty(bdb, ns.toJson(fracB), fracB, "Morth", "Rumor", ro) == nil, "fractional bounty gold rejected")
    local selfB = ns.decode(bJson); selfB.id = "B-self"; selfB.target = "Morth"
    check(ns.receiveBounty(bdb, ns.toJson(selfB), selfB, "Morth", "Rumor", ro) == nil, "self-bounty rejected")

    -- Non-Council KoS catch-up cannot supply pledges/claims/rounds or invent KOS-* bounties
    local kdb = {}
    local unauthFacts = ns.kosUnpack("c~KOS-fakefoe-0~Bone~FakeFoe~Durotar~" .. now .. "~honorable kill;p~KOS-fakefoe-0~Rumor~99999~" .. now)
    ns.kosTake(kdb, unauthFacts, "Bone", "Rumor", ro, now, true)
    check(not (kdb.bounties and kdb.bounties["KOS-fakefoe-0"]), "non-Council kos-mine must not create auto-bounty")

    -- Stale bounty-claim re-broadcast does not fire witness or spam notice
    local bid = "B-stale"
    db.bounties = {[bid] = {id = bid, target = "FoeStale", placer = "Morth", gold = 10, status = "Claimed", claim = "c1",
        claims = {c1 = {id = "c1", hunter = "Vigil", source = "honorable kill", killedAt = ns.timestamp(now - 86400), witnesses = {Rumor = true}}}}}
    G.seenTarget = {foestale = env.time()}; db.recentHK = env.time()
    local sentW, oldBroad = 0, pe.courier.broadcast
    pe.courier.broadcast = function(j) if tostring(j):find("bounty%-witness") then sentW = sentW + 1 end end
    pe.afterReceive("bounty-claim", bid .. "|c1")
    pe.courier.broadcast = oldBroad
    check(sentW == 0, "stale bounty-claim must not trigger witness")

    -- Mercy cannot be overwritten by Recruit; battle=1 & future stamp don't break/lock Mercy
    local mdb = {}
    local m1 = ns.buildMercy("Rumor", "Thorn", "spared", "ROGUE", now - 100)
    ns.receiveMercy(mdb, m1, ns.decode(m1), "Rumor", ro, now - 100, "2026-12-20")
    local m2 = ns.buildMercy("Bone", "Thorn", "override", "ROGUE", now - 90)
    check(ns.receiveMercy(mdb, m2, ns.decode(m2), "Bone", ro, now - 90, "2026-12-20") == nil, "active Mercy cannot be overwritten")
    ns.mercyEvent(mdb, {kind = "death", enemy = "Thorn", guess = 0, battle = 1, stamp = now - 50}, "Vigil", now - 50)
    check(ns.mercyOn(mdb, "Thorn", now - 40, "2026-12-20") ~= nil, "Guild Battle death must not break Mercy")
    ns.mercyEvent(mdb, {kind = "death", enemy = "Thorn", guess = 0, stamp = now + 86400}, "Vigil", now)
    check(ns.mercyOn(mdb, "Thorn", now + 1, "2026-12-20") ~= nil, "future-dated death must not break or lock Mercy")

    -- War-tag requires recent kill, not seen
    local wdb = {}
    local wd = ns.buildWarDeclare("Rumor", "Red Guild", "reason", "open", 0, now + 86400, now - 500)
    ns.receiveWarRecord(wdb, wd, ns.decode(wd), "Rumor", "Rumor", ro, true, now - 500)
    ns.noteWarEvent(wdb, ns.decode(ns.buildWarEvent("Vigil", "seen", "FoeSeen", "MAGE", "Durotar", now - 10)), "Vigil", now - 10)
    check(ns.receiveWarTag(wdb, ns.decode(ns.buildWarTag("Vigil", "FoeSeen", "Red Guild", "Durotar", now)), "Vigil", ro, now) == nil,
        "war-tag must reject seen event without kill")

    -- Catch-up gank marks do not create fresh Shield harm and require recent timestamps
    ns.harm = {}
    local oldMark = {schema = "udl.kos-catchup", version = 1, by = "Bone", to = "Rumor", at = now,
        marks = "Bone~killed~FoeOld~1411~5000~5000~Durotar~" .. (now - 3 * 86400)}
    ns.receiveCatchup(kdb, oldMark, "Bone", "Rumor", ro, now, {Bone = true})
    check(ns.shieldFor("FoeOld", "Vigil", now) == nil, "old catch-up gank must not grant Shield of the Fallen")

    -- kosStamp & clearStamp immediately clear now + 3600 adds/deaths
    local sdb2 = {}
    local addAhead = ns.buildKos("Morth", "AheadFoe", true, "gank", now + 3600)
    ns.receiveWar(sdb2, addAhead, ns.decode(addAhead), "Morth", "Rumor", ro, now)
    local delAt = ns.kosStamp(sdb2, "AheadFoe", now)
    local delJson = ns.buildKos("Rumor", "AheadFoe", false, "", delAt)
    ns.receiveWar(sdb2, delJson, ns.decode(delJson), "Rumor", "Rumor", ro, now)
    check(ns.kosFind(sdb2, "AheadFoe") == nil, "Council must immediately remove ahead-dated KoS add")

    -- Crown snapshot clears stale status & lost
    local hdb = {crown = {holder = "OldHolder", status = {zone = "Durotar", at = now}, lost = {by = "OldHolder", at = now}}, hunted = {asked = now - 5, foes = {}, skulls = {}}}
    local offH = {crown = {holder = nil}, hunted = {latest = now, foes = {}, skulls = {}}}
    local snap = ns.decode(ns.huntedSnapshot(offH, "Rumor", "Vigil", now))
    ns.receiveHunted(hdb, snap, "Rumor", "Vigil", ro, now)
    check(hdb.crown.status == nil and hdb.crown.lost == nil, "hunted snapshot clearing Crown must clear stale status and lost")
end)

-- 10. Needs relay quota/online guard, Calendar signup trim & ISO comingSince, Talk DNC/hold protection, Recruit report auth.
case("needs_calendar_talk_and_recruit", function()
    local c = newClient("Rumor")
    local ns, now = c.ns, c.env.time()
    local ro = {Rumor = {rank = "Inner Council", seat = "Officer"}, Morth = {rank = "Knight"}, Vigil = {rank = "Squire", online = false}, Bone = {rank = "Recruit", online = true}}

    -- Needs: relayed asks cannot block owner's direct asks, refused for online owner, not re-relayed
    local ndb = {}
    for i = 1, 3 do
        local rel = pveJson(ns, "udl.need-heard", "Bone", {id = "f" .. i, owner = "Vigil", kind = "A craft", text = "Fake " .. i, madeAt = now - 10 + i}, now)
        ns.receivePve(ndb, rel, ns.decode(rel), "Bone", "Rumor", ro, now)
    end
    local ownNeed = pveJson(ns, "udl.need", "Vigil", {id = "r1", kind = "A craft", text = "Real need"}, now)
    check(ns.receivePve(ndb, ownNeed, ns.decode(ownNeed), "Vigil", "Rumor", ro, now) ~= nil, "relayed asks must not block owner direct need")
    ro.Vigil.online = true
    local relOnline = pveJson(ns, "udl.need-heard", "Bone", {id = "f4", owner = "Vigil", kind = "A craft", text = "Online fake", madeAt = now}, now + 1)
    check(ns.receivePve(ndb, relOnline, ns.decode(relOnline), "Bone", "Rumor", ro, now + 1) == nil, "need-heard refused when owner is online")

    -- Calendar signup trim & ISO comingSince
    local cdb = {}
    local evJ = ns.buildEvent({organizer = "Rumor", kind = "Raid", place = "Molten Core", startsAt = "2027-01-01 20:00", size = 40, id = "EV-cal"})
    ns.receiveCalendar(cdb, evJ, ns.decode(evJ), "Rumor", "Rumor", ro)
    local s1 = ns.toJson({schema = "udl.event-signup", version = 1, eventId = "EV-cal", character = " Vigil", role = "Damage", status = "Coming", signedAt = ns.timestamp(now), comingSince = "!"})
    local s2 = ns.toJson({schema = "udl.event-signup", version = 1, eventId = "EV-cal", character = "Vigil ", role = "Damage", status = "Coming", signedAt = ns.timestamp(now + 1)})
    ns.receiveCalendar(cdb, s1, ns.decode(s1), "Vigil", "Rumor", ro)
    ns.receiveCalendar(cdb, s2, ns.decode(s2), "Vigil", "Rumor", ro)
    local cnt = 0
    for _ in pairs(cdb.signups["EV-cal"]) do cnt = cnt + 1 end
    check(cnt == 1 and cdb.signups["EV-cal"].vigil.since ~= "!", "signups must trim key and reject non-ISO comingSince")

    -- Talk: protect Do not contact & active hold
    local tdb = {}
    local roT = {Rumor = {rank = "Inner Council"}, Morth = {rank = "Knight"}, Vigil = {rank = "Squire"}}
    tdb.recruiters = {morth = true, vigil = true}
    local dnc = ns.buildInterested({name = "Prospect", by = "Rumor", status = "Do not contact", added = now - 100, changed = now - 50, recruiter = "", claimed = 0})
    ns.receiveInterested(tdb, ns.decode(dnc), "Rumor", "Rumor", roT, now - 50)
    local wipe = ns.buildInterested({name = "Prospect", by = "Rumor", status = "New", added = now - 100, changed = now - 10, recruiter = "", claimed = 0})
    check(ns.receiveInterested(tdb, ns.decode(wipe), "Vigil", "Rumor", roT, now - 10) == nil and ns.talkBook(tdb).people.prospect.status == "Do not contact",
        "non-IC recruiter must not erase Do not contact")
    local hold = ns.buildInterested({name = "Prospect2", by = "Morth", status = "New", added = now - 100, changed = now - 50, recruiter = "Morth", claimed = now - 50})
    ns.receiveInterested(tdb, ns.decode(hold), "Morth", "Rumor", roT, now - 50)
    local claimOther = ns.buildInterested({name = "Prospect2", by = "Vigil", status = "New", added = now - 100, changed = now - 10, recruiter = "Vigil", claimed = 1})
    check(ns.receiveInterested(tdb, ns.decode(claimOther), "Vigil", "Rumor", roT, now - 10) == nil, "claimed=1 must not override active hold")

    -- Recruit report auth checks entry.recruit
    local gdb = {activities = {ACT1 = {id = "ACT1", recruit = "Bone", knight = "Morth", title = "Task"}}}
    local otherRep = ns.toJson({schema = "udl.recruit-report", version = 1, id = "ACT1", recruit = "Vigil", report = "other report", reportedAt = ns.timestamp(now)})
    check(ns.receiveRecruit(gdb, otherRep, ns.decode(otherRep), "Vigil", "Morth", ro) == nil and gdb.activities.ACT1.report == nil,
        "other member cannot overwrite Recruit activity report")
end)

-- 11. Blood Pact cooldown, Bound Five race/since, Banner overwrite, Crown duel/glory, CityRaid raid-group, Battle UTF-8/done, Lure bite/zone.
case("bonds_banner_crown_cityraid_and_battle", function()
    local c = newClient("Rumor")
    local ns, G, now = c.ns, c.ns.panel, c.env.time()
    local ro = {Rumor = {rank = "Inner Council", seat = "Officer"}, Morth = {rank = "Knight"}, Vigil = {rank = "Squire"}, Bone = {rank = "Squire"}}

    -- Blood Pact 0-second dissolve & epoch-0 since
    local bdb = {}
    ns.receiveBond(bdb, ns.decode(ns.buildBond("Vigil", "pact", {to = "Morth", since = 1}, now - 100)), "Vigil", ro, now - 100, "Rumor")
    ns.receiveBond(bdb, ns.decode(ns.buildBond("Morth", "pact", {to = "Vigil", since = 1}, now - 90)), "Morth", ro, now - 90, "Rumor")
    local p = ns.pactOf(bdb, "Vigil")
    check(p and p.since >= now - 100, "epoch-0 pact since must not backdate to 1970")
    check(ns.receiveBond(bdb, ns.decode(ns.buildBond("Vigil", "pact", {to = "Bone", since = p.since + 1}, now)), "Vigil", ro, now, "Rumor") == nil,
        "Blood Pact must refuse immediate dissolve within PACT_WAIT")

    -- Bound Five since clamp
    local ldb = {}
    local grpId = "Rumor-" .. (now - 100)
    local b1 = pveJson(ns, "udl.bound", "Vigil", {group = grpId, on = true, since = 1}, now)
    ns.receivePve(ldb, b1, ns.decode(b1), "Vigil", "Rumor", ro, now)
    local row = ns.pvePart(ldb, "bound").vigil
    check(row and row.since >= now - 300, "Bound Five must clamp backdated since")

    -- Banner resists Knight override & backdated replacement
    local bndb = {}
    local bn1 = ns.buildBanner("raise", "Rumor", now - 100)
    ns.receiveBanner(bndb, bn1, ns.decode(bn1), "Rumor", ro, now - 100)
    local bn2 = ns.buildBanner("raise", "Morth", now - 101)
    check(ns.receiveBanner(bndb, bn2, ns.decode(bn2), "Morth", ro, now) == nil
        and bndb.banner.by == "Rumor", "Knight cannot replace active Inner Council Banner via backdating")

    -- Crown ignores duel/inst and caps glory
    local cdb = {}
    ns.crownNoteEvent(cdb, {kind = "kill", enemy = "Foe"}, "Vigil", now - 200)
    ns.crownNoteEvent(cdb, {kind = "death", enemy = "Foe", duel = 1}, "Vigil", now - 100)
    check(ns.crown(cdb).holder == "Vigil", "duel death must not strip Crown")
    ns.receiveCrown(cdb, ns.decode(ns.buildCrown("Vigil", "status", {zone = "Durotar", glory = 100000}, now)), "Vigil", ro, now)
    check((ns.crown(cdb).glory[ns.weekKey(now)].Vigil or 0) <= 10080, "Crown glory capped to valid week minutes")

    -- City Raid filters non-raid outsiders & duel=1
    local crDb, oldWith = {}, ns.cityWith
    ns.cityWith = function(who) return who == "Morth" end
    ns.cityHear(crDb, {kind = "kill", enemy = "Foe1", zone = "Stormwind City"}, "Bone", now)
    ns.cityHear(crDb, {kind = "kill", enemy = "Foe2", zone = "Stormwind City", duel = 1}, "Morth", now)
    ns.cityWith = oldWith
    check(ns.cityCount(crDb, "Stormwind City", now) == 0, "City Raid must ignore non-raid outsiders and duel kills")

    -- Battle UTF-8 names, finalized tally lock, 14-day cap
    local btDb = {}
    local bt = ns.newBattle({by = "Rumor", guild = "Red Guild", zone = "Ashenvale", radius = 0, when = "2026-12-20 20:00", start = now - 7200, minutes = 60, team = 10, rules = "", now = now - 8000})
    bt.status = "Accepted"
    ns.battles(btDb)[bt.id] = bt
    check(ns.battleFact(bt, "Vigil", "kill", "Élodie", "Red Guild", now - 5000, true), "battleFact accepts UTF-8 enemy")
    check(bt.tally.vigil.list[1].e ~= "", "battleFact must preserve UTF-8 enemy names")
    ns.battleDone(bt, "Vigil", now - 3000)
    local t1 = ns.buildTally(bt, "Vigil")
    ns.receiveTally(btDb, ns.decode(t1), "Vigil", ro, now - 3000)
    local fakeParts = {}
    for i = 1, 20 do fakeParts[i] = "k:Foe" .. i .. ":" .. (100 + i) end
    local t2 = ns.toJson({schema = "udl.battle-tally", version = 1, id = bt.id, by = "Vigil", done = 1, at = now - 1000, list = table.concat(fakeParts, ";")})
    ns.receiveTally(btDb, ns.decode(t2), "Vigil", ro, now - 1000)
    check(ns.battleScore(bt) == 1, "finalized battle tally must not be overwritten")

    -- Lure rejects empty bite & cross-zone/non-biter kills
    local lrDb = {}
    local openL = ns.buildBond("Morth", "lure-open", {zone = "Hillsbrad", spot = "Road", bait = "Vigil", snares = {"Morth"}}, now - 100)
    ns.receiveBond(lrDb, ns.decode(openL), "Morth", ro, now - 100, "Rumor")
    local lid = next(ns.bonds(lrDb).lures)
    check(ns.receiveBond(lrDb, ns.decode(ns.buildBond("Vigil", "lure-bite", {id = lid, enemy = ""}, now - 50)), "Vigil", ro, now - 50, "Rumor") == nil,
        "empty lure-bite enemy rejected")
    ns.receiveBond(lrDb, ns.decode(ns.buildBond("Vigil", "lure-bite", {id = lid, enemy = "RealBiter"}, now - 50)), "Vigil", ro, now - 50, "Rumor")
    local evOut = ns.bondNoteEvent(lrDb, {kind = "kill", enemy = "OtherFoe", zone = "Durotar"}, "Morth", now - 40)
    check(#evOut == 0, "lure must not score non-biter or cross-zone kill")
end)

-- 12. Hunger backdate/prune, Phylactery multi-death/0-boss/unproven-at-0, PvP cards BG/toggle, Blood Moon anti-farm, mid-combat reload.
case("souls_phylactery_vows_and_bloodmoon", function()
    local c = newClient("Vigil")
    local ns, G, env, pe, db, now = c.ns, c.ns.panel, c.env, c.ns.panelEnv, c.ns.panelEnv.db, c.env.time()

    -- Hunger late backdate rejected & old entries pruned
    local dayStart = now - now % 86400
    local win = ns.hungerDay(dayStart)[1]
    local hdb = {soulGuild = {hunger = {old1 = {by = "Morth", at = win.start - 20 * 86400}}}}
    ns.noteSoul(hdb, {by = "Morth", kind = "hunger", id = win.id, at = win.start + 600}, "Morth", win.start + 600)
    ns.noteSoul(hdb, {by = "Bone", kind = "hunger", id = win.id, at = win.start}, "Bone", win.start + 605)
    check(hdb.soulGuild.hunger[win.id].by == "Morth" and hdb.soulGuild.hunger.old1 == nil,
        "Hunger must block late backdate and prune expired entries")

    -- Phylactery in-run death preserved across later out-of-run death
    local pdb = {}
    local r = ns.phylLog(pdb, "Stratholme", "party", now - 500)
    ns.phylLogGroup(r, {{name = "Vigil", dead = true}}, now - 300)
    ns.phylLogGroup(r, {{name = "Vigil", dead = false}}, now - 100)
    ns.phylLogGroup(r, {{name = "Vigil", dead = true}}, now + 50)
    r.bosses["Baron Rivendare"] = now - 100
    check(ns.phylWitness(pdb, {kind = "party", place = "Stratholme", made = now - 500, first = now - 450, finish = now - 100, boss = "Baron Rivendare"}, "Vigil", "Vigil", now + 60) == "died",
        "later out-of-run death must not erase in-run death")

    -- 0-boss revisit does not hide unfinished run in ghostBeaten
    local mdb = {}
    ns.runs(mdb).list = {
        {place = "The Deadmines", start = now - 300, minutes = 3, bosses = {}},
        {place = "The Deadmines", start = now - 900, minutes = 10, bosses = {"Rhahk'Zor"}},
    }
    ns.pvePart(mdb, "ghost").thedeadmines = {by = "Morth", secs = 3600}
    check(ns.ghostBeaten(mdb, {place = "The Deadmines", start = now - 100}, "Edwin VanCleef", now) == nil,
        "0-boss revisit must not skip MEDAL_AGAIN")

    -- Unproven Phylactery deducts earned and stays visible at held == 0
    local tdb = {
        tally = {members = {vigil = {name = "Vigil", held = 0, earned = 100, at = now}}},
        phylactery = {payouts = {p1 = {id = "p1", who = "Vigil", bonus = 10, at = now - 1000}}, words = {}},
    }
    local board = ns.tallySoulBoard(tdb, "Rumor", {Vigil = {rank = "Squire"}}, now)
    check(board[1] and board[1].earned == 90 and board[1].unproven == 10, "unproven Phylactery must deduct earned even at held=0")

    -- PvP cards ignore BG kills & vwTick enforces alone even with pvpcards off
    ns.setFeature(db.ui, "pvpcards", true)
    ns.vowBook(db).hand = {day = ns.dayKey(now), cards = {"alone", "giant"}, broken = {}, kills = 0, locked = true, pay = 0, at = now}
    env.game.inInstance, env.game.kind = true, "pvp"
    check(G.vwKill(60, 65) == nil and ns.vowBook(db).hand.kills == 0, "PvP cards must not count BG kills")
    env.game.inInstance, env.game.kind = false, "none"
    ns.setFeature(db.ui, "pvpcards", false)
    local oldGrpSz = G.groupSize; G.groupSize = function() return 2 end
    G.vwTick()
    G.groupSize = oldGrpSz
    check(ns.vowBook(db).hand.broken.alone ~= nil, "vwTick must enforce broken cards even when pvpcards switch is off")

    -- Blood Moon honors soulsShut anti-farm cap
    db.bloodMoon = {by = "Rumor", at = now - 60, ends = now + 3000, mine = 0}
    local savedOldMu = G.oldMuKill
    G.oldMuKill = function() ns.soulsShut = true end
    local beforeBM = ns.souls(db).held
    G.onHonorKillGained(100)
    G.oldMuKill = savedOldMu
    ns.soulsShut = nil
    check(ns.souls(db).held == beforeBM and db.bloodMoon.mine == 0, "Blood Moon must honor soulsShut and not bump mine on 0 paid")

    -- PLAYER_LOGIN initializes G.inCombat during mid-combat reload
    local oldLock = env.InCombatLockdown
    env.InCombatLockdown = function() return true end
    G.inCombat = nil
    G.bookEvent(pe.frame, "PLAYER_LOGIN")
    env.InCombatLockdown = oldLock
    check(G.inCombat == true, "PLAYER_LOGIN must initialize G.inCombat when already in combat")
end)

-- 13. Poll closeAt/post-close votes, Left take auth, Social now forwarding, LastWord bounds, Kept undated rollback & blacklist prune.
case("polls_left_social_kept_and_lastword", function()
    local c = newClient("Rumor")
    local ns, now = c.ns, c.env.time()
    local ro = {Rumor = {rank = "Inner Council", seat = "Officer"}, Morth = {rank = "Knight"}, Vigil = {rank = "Squire"}, Bone = {rank = "Recruit"}}

    -- Poll close preserves postedAt and excludes post-close votes
    local pdb = {}
    local pJ = ns.buildPoll({by = "Rumor", question = "Test?", options = "Yes, No", clock = now - 500})
    local pO = ns.decode(pJ)
    ns.receiveCommunity(pdb, pJ, pO, "Rumor", "Rumor", ro)
    local lateV = ns.buildVote(pO.id, "Vigil", 1, now - 50)
    ns.receiveCommunity(pdb, lateV, ns.decode(lateV), "Vigil", "Rumor", ro)
    local clJ = ns.closePoll(pdb.polls[pO.id], now - 200)
    ns.receiveCommunity(pdb, clJ, ns.decode(clJ), "Rumor", "Rumor", ro)
    check(pdb.polls[pO.id].postedAt == pO.postedAt and ns.pollResults(pdb, pdb.polls[pO.id])[1] == 0,
        "closePoll must keep postedAt and exclude votes cast after closedAt")

    -- Left take checks sender auth & blocks self-take / backdate
    local ldb = {}
    check(ns.receiveLeftTake(ldb, nil, ns.decode(ns.buildLeftTake("Bone", "Bone", now)), "Bone", "Rumor", ro, now) == nil, "Recruit cannot take self")
    check(ns.receiveLeftTake(ldb, nil, ns.decode(ns.buildLeftTake("Bone", "Vigil", now)), "Bone", "Rumor", ro, now) == nil, "Recruit cannot take newcomer")
    ns.receiveLeftTake(ldb, nil, ns.decode(ns.buildLeftTake("Morth", "Bone", now)), "Morth", "Rumor", ro, now)
    ns.receiveLeftTake(ldb, nil, ns.decode(ns.buildLeftTake("Rumor", "Bone", 1)), "Rumor", "Rumor", ro, now)
    check(ns.leftBook(ldb).taken.bone.by == "Morth", "backdated at=1 cannot overwrite existing Left take")

    -- receiveSocial forwards now through Trackers wrapper & tightens THANKS_WEEKS
    local sdb = {}
    local oldT = ns.buildThanks("Morth", "Rumor", "Help", now - 21 * 86400)
    check(ns.receiveSocial(sdb, oldT, ns.decode(oldT), "Morth", "Rumor", ro, now) == nil, "3-week-old thanks rejected with forwarded now")

    -- LastWord bounds
    local lwDb = {}
    local stJ = ns.buildLastWord("stake", "Vigil", {enemy = "Foe", stake = 10}, now - 2000)
    local stO = ns.decode(stJ)
    ns.receiveLastWord(lwDb, stO, "Vigil", ro, now - 2000)
    check(ns.receiveLastWord(lwDb, ns.decode(ns.buildLastWord("claim", "Morth", {id = stO.id, enemy = "Foe"}, now + 500)), "Morth", ro, now) == nil,
        "future-dated lastword claim refused")
    ns.receiveLastWord(lwDb, ns.decode(ns.buildLastWord("claim", "Morth", {id = stO.id, enemy = "Foe"}, now - 10)), "Morth", ro, now)
    ns.receiveLastWord(lwDb, ns.decode(ns.buildLastWord("claim", "Bone", {id = stO.id, enemy = "Foe"}, now - 1900)), "Bone", ro, now)
    check(ns.lastWords(lwDb).all[stO.id].claim.by == "Morth", "deep backdated lastword claim must not steal existing claim")

    -- Kept undated rollback & blacklist remove pruning
    local kdb = {}
    local optOff = ns.buildOptOut("Vigil", false, now)
    ns.receive(kdb, optOff, "Vigil", "Rumor", ro)
    local optUndated = '{"schema":"udl.chronicle-optout","version":1,"character":"Vigil","out":true}'
    ns.receive(kdb, optUndated, "Vigil", "Rumor", ro)
    check(not (kdb.chronicleOptOut and kdb.chronicleOptOut["vigil"]), "undated opt-out must not roll back dated opt-out")
    local addBl = ns.buildBlacklist("Rumor", "add", "FoeBL", "bad", now - 200)
    local remBl = ns.buildBlacklist("Rumor", "remove", "FoeBL", "", now - 100)
    ns.keep(kdb, addBl, now - 200)
    ns.receiveWarRecord(kdb, addBl, ns.decode(addBl), "Rumor", "Rumor", ro, true, now - 200)
    ns.receiveWarRecord(kdb, remBl, ns.decode(remBl), "Rumor", "Rumor", ro, true, now - 100)
    local keptList = ns.keptRecords(kdb, now)
    for _, j in ipairs(keptList) do check(not j:find('"op":"add"'), "blacklist remove must prune superseded kept add") end
end)

-- 14. Escort server clock & roster level, Undo emptied list, Reasons wantedgear all=true, Frame confirmation, Fishing mob loot.
case("escort_undo_reasons_frames_and_fishing", function()
    local c = newClient("Rumor")
    local ns, G, env, db, now = c.ns, c.ns.panel, c.env, c.ns.panelEnv.db, c.env.time()

    -- Escort uses roster level instead of mismatched low level
    local edb = {}
    local ro = {Vigil = {rank = "Squire", level = 60}, Morth = {rank = "Knight", level = 60}}
    local esJ = ns.buildEscort("Vigil", "Durotar", "Stranglethorn Vale", 20, now)
    ns.receiveEscort(edb, ns.decode(esJ), "Vigil", ro, "Morth", now)
    local _, esObj = next(ns.escorts(edb))
    check(esObj and esObj.level == 60, "receiveEscort must use roster member level")

    -- Undo emptied list leaves no hole
    local root = {list = {"A", "B"}}
    local ch = ns.journalStart(root)
    table.remove(root.list, 1)
    ch = ns.journalEnd(ch)
    root.list[1] = nil -- externally emptied
    ns.journalUndo(ch)
    check(#root.list == 1 and root.list[1] == "A" and root.list[2] == nil, "journalUndo on emptied list must not leave sparse hole")

    -- dungeonReasons(all=true) honors wantedgear even when switch is off
    local rdb = {ui = {features = {wantedgear = false}}, pve = {wanted = {Vigil = {at = now, list = {{name = "HoJ", place = "Blackrock Depths", runs = 0}}}}}}
    check(#ns.dungeonReasons(rdb, "Vigil", "Blackrock Depths", true) > 0 and #ns.dungeonReasons(rdb, "Vigil", "Blackrock Depths") == 0,
        "dungeonReasons(all=true) must include wanted gear with switch off")

    -- Unverified portrait frame blocked by frameConfirmed / G.frameOf
    local fdb = {frames = {Vigil = "crown"}}
    check(not ns.frameConfirmed(fdb, "Vigil", "crown", now), "unverified crown frame must not confirm")
    db.frames = {Vigil = "crown"}; db.crown = nil
    check(G.frameOf("Vigil") == nil, "G.frameOf must hide unverified crown frame")

    -- Fishing contest ignores non-fishing mob loot
    local oldFishLoot = env.IsFishingLoot
    env.IsFishingLoot = function() return false end
    G.ntFishAt = env.time()
    G.ntLootOpen()
    check(not G.ntFishLoot and G.ntFishAt == nil, "non-fishing LOOT_OPENED must clear fishing window")
    env.IsFishingLoot = oldFishLoot
end)

-- 15. Guild lock on keybinds/links/launchers, helperRead G.can isolation, RANK_SCREENS.blooding.
case("guild_lock_links_rank_screens_and_helper_can", function()
    local c = newClient("Bone")
    local ns, G, env, pe, db = c.ns, c.ns.panel, c.env, c.ns.panelEnv, c.ns.panelEnv.db

    -- RANK_SCREENS.blooding blocks Recruit/Initiate & shutWho names Squires
    pe.roster[pe.me].rank = "Recruit"
    check(G.rankShut("blooding") == true and G.shutWho("blooding"):find("Squires", 1, true), "blooding gated in RANK_SCREENS")

    -- helperRead isolates G.can
    G.can = {probe = nil}
    local savedCan = G.can
    G.helperRead("automatic")
    check(G.can == savedCan and G.can.bagCount == nil and G.can.questLog == nil, "helperRead must isolate G.can")

    -- Guild lock blocks keybinds, alertCmd, tourStart, pinGo, onLauncherClick, linkClick, chatFilter
    local oldGuild = env.GetGuildInfo
    env.GetGuildInfo = function() return "Other Guild" end
    pe.frame:Hide()
    G.guildGone = true
    G.proof = nil
    env.UDLBlackLedger_CaptureProof()
    check(G.proof == nil, "CaptureProof keybind must respect guild lock")
    G.tour = nil; db.ui.tourOffered = nil
    G.tourStart()
    check(G.tour == nil and db.ui.tourOffered == nil, "tourStart must abort when frame stays hidden")
    local linkRes = G.linkClick("addon:UDLBlackLedger:oath:UDL-I-0001")
    check(linkRes == nil, "linkClick must refuse outside guild")
    local filt, msg = G.chatFilter(nil, nil, "[UDL Oath: Test]")
    check(not filt and msg == nil, "chatFilter must skip outside guild")
    env.GetGuildInfo = oldGuild; G.guildGone = nil
end)

-- 16. yardsApart(0,0), Bringme layer broadcast, Wipe Breather guild/run gate, Crew lead=true, sendChat guard.
case("yards_chat_bringme_breather_and_fillin", function()
    local c = newClient("Rumor")
    local ns, G, env, pe, db, now = c.ns, c.ns.panel, c.env, c.ns.panelEnv, c.ns.panelEnv.db, c.env.time()
    local ro = {Rumor = {rank = "Inner Council", level = 60, classFile = "PRIEST"}, Morth = {rank = "Knight", level = 60, classFile = "WARLOCK"}, Vigil = {rank = "Squire", level = 20, classFile = "WARRIOR"}}

    -- yardsApart(0, 0) returns nil & memberYards survives error
    check(ns.yardsApart(0, 0, 0.1, 0.1, 0.9, 0.9) == nil, "yardsApart(0,0) must return nil")
    local oldMap = env.C_Map
    env.C_Map = {GetMapWorldSize = function() return 0, 0 end, GetBestMapForUnit = function() return 1413 end, GetPlayerMapPosition = function() return {x = 0.5, y = 0.5} end}
    G.gm.setMember("Morth", {mapID = 1413, x = 0.9, y = 0.9, at = env.time()})
    local okY, dY = pcall(G.memberYards, "Morth")
    env.C_Map = oldMap
    check(okY and dY == nil, "memberYards must return nil on 0x0 world size")

    -- Bringme rejects broadcast to="" on layer: ask
    local brDb = {}
    local badLayer = ns.decode(ns.buildBring("Morth", "ask", "layer:Foe", now, ""))
    check(ns.receiveBring(brDb, badLayer, "Morth", "Rumor", ro, now) == nil, "broadcast layer ask with to='' must be refused")

    -- Wipe Breather rejects non-guild sender & outside-run message
    ns.runs(db).active = nil
    G.gp = {}
    G.bpGroupHeard("W:1:1", "Morth")
    check(G.gp.breath == nil, "Wipe Breather ignored outside active run")
    ns.runStart(db, env.time(), "Stratholme", "party", {"Morth"})
    G.bpGroupHeard("W:1:1", "StrangerPug")
    check(G.gp.breath == nil, "Wipe Breather ignored from non-guild sender")
    ns.runs(db).active = nil

    -- Crew lead=true requires cwBy + eligible level/class
    local fdb = {fillin = {mine = {place = "Stratholme", gone = {{role = "Healer"}}, at = now, asked = {}, yes = {}, invited = {}}}}
    local rLead = ns.decode(ns.buildFill("Vigil", "yes", "Stratholme", "Healer", nil, now))
    rLead.lead = true
    ns.receiveFill(fdb, rLead, "Vigil", ro, now)
    check(fdb.fillin.mine.asked.vigil == nil and fdb.fillin.mine.yes.vigil == nil,
        "Crew lead=true yes without cwBy and eligible level/class must be refused")

    -- G.sendChat guards chatLocked & throwing SendChatMessage
    local oldSend, oldLock = rawget(pe, "SendChatMessage"), G.chatLocked
    G.chatLocked = function() return true end
    local called = 0
    rawset(pe, "SendChatMessage", function() called = called + 1 end)
    local okS = G.sendChat("hi", "SAY")
    G.chatLocked = function() return false end
    rawset(pe, "SendChatMessage", function() error("locked") end)
    local okS2 = G.sendChat("hi", "SAY")
    rawset(pe, "SendChatMessage", oldSend); G.chatLocked = oldLock
    check(not okS and called == 0 and not okS2, "G.sendChat must block when chatLocked or SendChatMessage errors")
end)

-- 17. Ghost/tip future at & pinAt, Lands backdated done, avengeThank log, decreeNotice trim, Day One negative at.
case("ghost_tips_lands_thanks_decree_and_dayone", function()
    local c = newClient("Rumor")
    local ns, G, env, pe, db, now = c.ns, c.ns.panel, c.env, c.ns.panelEnv, c.ns.panelEnv.db, c.env.time()
    local ro = {Rumor = {rank = "Inner Council", seat = "Officer"}, Morth = {rank = "Knight"}, Vigil = {rank = "Squire"}}

    -- Ghost & Tip future clamping + tip pinAt ordering
    local gdb = {}
    local tipJ = ns.buildTip("Morth", "Mage", "Stand back", now + 86400)
    local _, tid = ns.receiveTip(gdb, ns.decode(tipJ), "Morth", ro, now)
    check(gdb.tips.Mage[tid].at <= now + 600, "future tip at must be clamped")
    ns.receiveTip(gdb, ns.decode(ns.buildTipMark("Rumor", "Mage", tid, "pin", now)), "Rumor", ro, now)
    ns.receiveTip(gdb, ns.decode(ns.buildTipMark("Rumor", "Mage", tid, "unpin", now - 20)), "Rumor", ro, now)
    check(gdb.tips.Mage[tid].pinned ~= nil, "older tip unpin must not overwrite newer pin")

    -- Lands first-to-finish resists done[map]=1 backdating
    local ldb = {}
    local ch1 = pveJson(ns, "udl.chart", "Morth", {z = {["1446"] = "0102"}, done = {["1446"] = now}}, now)
    ns.receivePve(ldb, ch1, ns.decode(ch1), "Morth", "Rumor", ro, now)
    local ch2 = pveJson(ns, "udl.chart", "Vigil", {z = {["1446"] = "0102"}, done = {["1446"] = 1}}, now + 5)
    ns.receivePve(ldb, ch2, ns.decode(ch2), "Vigil", "Rumor", ro, now + 5)
    check(ns.chartZone(ldb, 1446, 8).first == "Morth", "backdated done[map]=1 must not steal First to finish")

    -- avengeThank logs thanks deed
    local a = {by = "Morth", enemy = "Foe", at = env.time()}
    db.avengers = {a}
    local loggedThanks = false
    local oldLogDeed = G.logDeed
    G.logDeed = function(kind, ...) if kind == "thanks" then loggedThanks = true end return oldLogDeed(kind, ...) end
    G.avengeThank:Show()
    G.avengeThank:GetScript("OnClick")(G.avengeThank)
    G.logDeed = oldLogDeed
    check(a.thanked and loggedThanks, "avengeThank must log thanks deed")

    -- decreeNotice trims d.finish
    local oldDraft, oldText = G.decreeDraft, G.decreeText
    G.decreeDraft = function() return {finish = " 2020-01-01"} end
    G.decreeText = function() return "Test Decree\nBody text here" end
    local okDec, errDec = pcall(G.decreeNotice)
    G.decreeDraft, G.decreeText = oldDraft, oldText
    check(not okDec and tostring(errDec):find("past", 1, true), "decreeNotice must trim leading space on past finish date")

    -- Pve rejects at <= 0 & Day One rejects negative/backdated signup
    local udb = {}
    local d1 = pveJson(ns, "udl.day-one", "Rumor", {name = "Naxx", when = "2027-02-01 20:00", size = 40}, now)
    ns.receivePve(udb, d1, ns.decode(d1), "Rumor", "Rumor", ro, now)
    local neg = pveJson(ns, "udl.day-ready", "Vigil", {day = "naxx", yes = true, role = "Damage"}, -5)
    check(ns.receivePve(udb, neg, ns.decode(neg), "Vigil", "Rumor", ro, now) == nil, "negative at must be rejected by Pve")
    local back = pveJson(ns, "udl.day-ready", "Vigil", {day = "naxx", yes = true, role = "Damage"}, now - 7200)
    check(ns.receivePve(udb, back, ns.decode(back), "Vigil", "Rumor", ro, now) == nil, "pre-announcement day-ready must be rejected")
end)

-- 18. Match ISO parsing & replay dedup, Warfront defense check, Attunements UBRS/Emberstrife, Helped helpday/validation, Package & global _.
case("match_warfront_attune_helped_and_packaging", function()
    local c = newClient("Rumor")
    local ns, G, pe, db, now = c.ns, c.ns.panel, c.ns.panelEnv, c.ns.panelEnv.db, c.env.time()
    local ro = {Rumor = {rank = "Inner Council", seat = "Officer"}, Morth = {rank = "Knight"}, Vigil = {rank = "Squire"}}

    -- Match parses ISO war-event at and ignores replay
    local mdb = {}
    local wEv = ns.decode(ns.buildWarEvent("Morth", "kill", "FoeMatch", "MAGE", "Durotar", now - 400))
    ns.noteWarEvent(mdb, wEv, "Morth", now)
    ns.noteWarEvent(mdb, wEv, "Morth", now + 200)
    check(mdb.matchKills and #mdb.matchKills == 1 and mdb.matchKills[1].at == now - 400,
        "Match must parse ISO war-event timestamp and skip duplicate replay")

    -- Warfront successful defense does not emit captured
    local s1 = {{key = "k1", kind = "keep", name = "Keep", status = "held", holder = "Undead Lords"}}
    local s2 = {{key = "k1", kind = "keep", name = "Keep", status = "in_progress", holder = "Undead Lords", attacker = "Red Guild"}}
    local s3 = {{key = "k1", kind = "keep", name = "Keep", status = "held", holder = "Undead Lords"}}
    local _, p1 = ns.warfrontChanges(nil, s1, "Undead Lords")
    local e2, p2 = ns.warfrontChanges(p1, s2, "Undead Lords")
    local e3 = ns.warfrontChanges(p2, s3, "Undead Lords")
    check(#e2 == 1 and e2[1].kind == "attacked" and #e3 == 0, "successful defense must not emit captured")

    -- Attunements: Emberstrife & UBRS 4742 must not complete key
    local ubrs, ony
    for _, a in ipairs(ns.ATTUNEMENTS) do
        if a.key == "ubrs" then ubrs = a elseif a.key == "ony" then ony = a end
    end
    check(ony and ony.steps[10].quest == "Emberstrife" and ubrs and ubrs.steps[6].text:find("Emberstrife", 1, true), "Emberstrife spelling fixed")
    local adb = {}
    ns.attuneTurnedIn(adb, "Seal of Ascension", 4742)
    local st = ns.attuneState(adb, ubrs, {}, false)
    check(not st.done and not st.steps[6] and not st.steps[7], "turning in quest 4742 must not mark UBRS key complete")

    -- udl.helped enforces helpday setting and roster validation
    local hdb = {}
    ns.pvePart(hdb, "set").helpday = {v = 1, by = "Rumor", at = now - 100}
    local h1 = pveJson(ns, "udl.helped", "Morth", {place = "Stratholme", start = now - 1800, who = {"Vigil"}}, now - 900)
    local h2 = pveJson(ns, "udl.helped", "Morth", {place = "Stratholme", start = now - 600, who = {"Vigil"}}, now)
    check(ns.receivePve(hdb, h1, ns.decode(h1), "Morth", "Rumor", ro, now) ~= nil, "first helped accepted")
    check(ns.receivePve(hdb, h2, ns.decode(h2), "Morth", "Rumor", ro, now) == nil, "second helped refused when helpday=1")
    local hSelf = pveJson(ns, "udl.helped", "Morth", {place = "Stratholme", start = now - 300, who = {"Morth"}}, now + 5)
    check(ns.receivePve(hdb, hSelf, ns.decode(hSelf), "Morth", "Rumor", ro, now + 5) == nil, "self-help refused")

    -- Packaging excludes inbox scripts & no _ global leak
    local ph = assert(io.open("tools/package-curseforge.sh", "rb"))
    local psrc = ph:read("*a"); ph:close()
    check(psrc:find("Watch%-Inbox%.ps1") and psrc:find("Start%-Inbox%.cmd"), "package-curseforge.sh must exclude inbox helper scripts")
    rawset(pe, "_", nil)
    G.capScreen()
    check(rawget(pe, "_") == nil, "G.capScreen must not leak _ into panelEnv")
end)

local failed = 0
for i, item in ipairs(cases) do
    local ok, err = pcall(item.fn)
    if showAll then
        print(string.format("%2d. %-42s %s%s", i, item.name, ok and "PASS" or "FAIL", ok and "" or (" -- " .. tostring(err))))
    end
    if not ok then
        failed = failed + 1
        if not showAll then
            print(string.format("FAIL %2d. %s -- %s", i, item.name, tostring(err)))
        end
    end
end
if failed > 0 then
    error(failed .. " of " .. #cases .. " checks failed.", 0)
end
print("Area 2 audit passed: " .. #cases .. " checks.")

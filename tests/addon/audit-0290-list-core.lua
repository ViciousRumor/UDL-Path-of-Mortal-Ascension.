-- Core and Council list-action and draft-box regression suite (0.290.0).
-- Run from repository root: lua5.1 tests/addon/audit-0290-list-core.lua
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

local function openScreen(c, view)
    local env, G, pe = c.env, c.ns.panel, c.ns.panelEnv
    if not pe.frame:IsShown() then env.SlashCmdList.UDLBLACKLEDGER() end
    G.lsOpen = nil
    G.openView(view)
    pe.refresh()
end

local function openDetail(c, view)
    local env, G, pe = c.env, c.ns.panel, c.ns.panelEnv
    if not pe.frame:IsShown() then env.SlashCmdList.UDLBLACKLEDGER() end
    G.openView(view)
    G.lsOpen = view
    pe.refresh()
end

local function clickIn(parent, label)
    local function find(frame)
        if not frame or not frame.GetChildren then return nil end
        for _, child in ipairs({frame:GetChildren()}) do
            if child.kind == "Button" and child.GetText and child:GetText() == label then
                return child
            end
            local hit = find(child)
            if hit then return hit end
        end
    end
    local btn = assert(find(parent), "button not found in parent: " .. tostring(label))
    btn.scripts.OnClick(btn)
    return btn
end

local function typeInto(box, text)
    rawset(box, "text", tostring(text or ""))
    box.udlGiven = nil
    if box.scripts and box.scripts.OnTextChanged then
        box.scripts.OnTextChanged(box, true)
    end
end

local function makeClient(name, now)
    local c = newClient(name)
    local t = now or 1765500000
    c.env.time = function() return t end
    c.env.GetServerTime = function() return t end
    c.env.GetTime = function() return 100 end
    return c
end

local function countKeys(tbl)
    local n = 0
    for _ in pairs(tbl or {}) do n = n + 1 end
    return n
end

local function makeSquirePlan(ns, who, at)
    local r, picks, set, per, legacy = ns.PICK_RULES.Squire, {}, {}, {0, 0, 0}, 0
    local function add(id)
        if set[id] or #picks >= r.picks then return end
        local q = ns.catalog[id]
        set[id] = true; picks[#picks+1] = id
        per[ns.branchOf(q.activity)] = per[ns.branchOf(q.activity)] + 1
        if q.activity == "Legacy" then legacy = legacy + 1 end
    end
    local pool = ns.pickable("Squire")
    for _, id in ipairs(pool) do if ns.catalog[id].activity == "Legacy" and legacy < r.legacy then add(id) end end
    for _, id in ipairs(pool) do if per[ns.branchOf(ns.catalog[id].activity)] < r.perBranch then add(id) end end
    for _, id in ipairs(pool) do add(id) end
    local oaths, chosen, favor = {}, {}, 0
    for _ = 1, 20 do
        for _, id in ipairs(ns.questsFor("Squire", "Elective")) do
            if favor < ns.PICK_TARGETS.Squire.oath and not chosen[id] and ns.treeCanAdd("Squire", id, chosen) then
                chosen[id] = true; oaths[#oaths+1] = id; favor = favor + ns.catalog[id].favor
            end
        end
    end
    return ns.buildPlan({rank = "Squire", character = who, picks = picks, electives = oaths, mentor = "Morth", now = at})
end

-- 1. Seals detail screen: stale withdrawal during throttle + double-click + index shift.
test("seals_detail_stale_and_doubleclick", function()
    local c = makeClient("Rumor")
    local ns, pe, G = c.ns, c.ns.panelEnv, c.ns.panel
    local db, roster = pe.db, pe.roster

    local j1 = ns.buildAdmission({character = "Larch", reviewer = "Grave", reference = "ref1"})
    local j2 = ns.buildAdmission({character = "Maple", reviewer = "Grave", reference = "ref2"})
    local c2 = makeClient("Grave")
    local w1 = ns.seal(c2.ns.panelEnv.db, j1, {}, "Grave", c2.ns.panelEnv.roster)
    local w2 = ns.seal(c2.ns.panelEnv.db, j2, {}, "Grave", c2.ns.panelEnv.roster)
    db.seals = {}
    ns.receive(db, w1, "Grave", "Rumor", roster, false)
    ns.receive(db, w2, "Grave", "Rumor", roster, false)

    openDetail(c, "seals")
    local rows = ns.pendingSeals(db)
    check(#rows == 2, "expected 2 pending seals")
    local firstKey = rows[1].key
    local secondKey = rows[2].key

    -- Simulate external withdrawal of firstKey before refresh() runs.
    local wdJson = ns.buildWithdraw(firstKey, "Grave")
    ns.receiveWithdraw(db, ns.decode(wdJson), "Grave", "Rumor", roster)
    -- Click Seal while UI still thinks firstKey is displayed.
    pe.views.seals.seal.scripts.OnClick(pe.views.seals.seal)
    check(not db.seals[secondKey].sealers.Rumor, "stale seal click must NOT seal the shifted neighbor")
    check(tostring(pe.status:GetText()):find("changed", 1, true) ~= nil, "stale seal click must show plain change message")

    -- Now secondKey is displayed; double-click Withdraw on two own proposals must not withdraw the second.
    db.seals = {}
    local a1 = ns.buildAdmission({character = "Alder", reviewer = "Rumor", reference = "rA"})
    local a2 = ns.buildAdmission({character = "Pine", reviewer = "Rumor", reference = "rP"})
    local ka = ns.fingerprint(ns.minify(a1))
    local kb = ns.fingerprint(ns.minify(a2))
    ns.seal(db, a1, {}, "Rumor", roster)
    ns.seal(db, a2, {}, "Rumor", roster)
    openDetail(c, "seals")
    pe.views.seals.withdraw.scripts.OnClick(pe.views.seals.withdraw)
    pe.views.seals.withdraw.scripts.OnClick(pe.views.seals.withdraw)
    local withdrawnCount = (db.seals[ka].withdrawn and 1 or 0) + (db.seals[kb].withdrawn and 1 or 0)
    check(withdrawnCount == 1, "double-clicking Withdraw must withdraw only 1 proposal, got " .. withdrawnCount)
end)

-- 2. Seals pooled list row buttons: double-click and stale click.
test("seals_list_row_button_stale_and_doubleclick", function()
    local c = makeClient("Rumor")
    local ns, pe, G = c.ns, c.ns.panelEnv, c.ns.panel
    local db, roster = pe.db, pe.roster

    local a1 = ns.buildAdmission({character = "Alder", reviewer = "Rumor", reference = "rA"})
    local a2 = ns.buildAdmission({character = "Pine", reviewer = "Rumor", reference = "rP"})
    local ka = ns.fingerprint(ns.minify(a1))
    local kb = ns.fingerprint(ns.minify(a2))
    ns.seal(db, a1, {}, "Rumor", roster)
    ns.seal(db, a2, {}, "Rumor", roster)

    openScreen(c, "seals")
    local pane = pe.views.seals.lsPane
    check(pane and pane:IsShown() and #pane.rows >= 2, "lsSeals pane must show 2 rows")
    local r1 = pane.rows[1]
    local btn = r1.acts[1]
    check(btn and btn:IsShown(), "row 1 action button must be shown")
    btn.scripts.OnClick(btn)
    btn.scripts.OnClick(btn)
    local withdrawnCount = (db.seals[ka].withdrawn and 1 or 0) + (db.seals[kb].withdrawn and 1 or 0)
    check(withdrawnCount == 1, "double-clicking pooled row button must withdraw only 1 proposal, got " .. withdrawnCount)
end)

-- 3. Ranks: draft box per applicant + stale roster shift + double-click.
test("ranks_draft_and_stale_guard", function()
    local c = makeClient("Rumor")
    local ns, pe, G = c.ns, c.ns.panelEnv, c.ns.panel
    local db, roster = pe.db, pe.roster

    openDetail(c, "ranks")
    local rows = pe.rankRows()
    check(#rows >= 2 and rows[1].rank == "Recruit" and rows[2].rank == "Recruit", "expected 2 Recruits in ranks")
    local firstRecruit = rows[1].name
    local secondRecruit = rows[2].name

    typeInto(pe.rankReference, "Ref for " .. firstRecruit)
    clickIn(pe.views.ranks, "Next")
    check(pe.rankReference:GetText() == "", "rankReference must not carry over to next applicant, got: " .. tostring(pe.rankReference:GetText()))
    clickIn(pe.views.ranks, "Previous")
    check(pe.rankReference:GetText() == "Ref for " .. firstRecruit, "rankReference must restore draft for first applicant, got: " .. tostring(pe.rankReference:GetText()))

    -- Shift roster while on secondRecruit without refreshing UI.
    clickIn(pe.views.ranks, "Next")
    roster[firstRecruit] = nil
    pe.views.ranks.admit.scripts.OnClick(pe.views.ranks.admit)
    -- Double-click admit must not propose another applicant either.
    pe.views.ranks.admit.scripts.OnClick(pe.views.ranks.admit)
    check(countKeys(db.seals) <= 1, "admit double-click must propose at most 1 admission")
    -- Also test stale shift when roster removes firstRecruit and shifts third into secondRecruit's slot.
    db.seals = {}
    roster[firstRecruit] = {rank = "Recruit", full = firstRecruit .. "-Forever", display = firstRecruit, online = true}
    roster["Alder"] = {rank = "Recruit", full = "Alder-Forever", display = "Alder", online = true}
    openDetail(c, "ranks")
    local rBefore = pe.rankRows()
    local pickedName = rBefore[1].name
    -- Remove pickedName before refresh() runs.
    roster[pickedName] = nil
    pe.views.ranks.admit.scripts.OnClick(pe.views.ranks.admit)
    check(countKeys(db.seals) == 0, "stale admit must NOT propose the shifted neighbor when displayed recruit left")
end)

-- 4. Council, Deeds, Trials, Campaign Deeds stale & double-click + ls* row closures.
test("council_deeds_trials_cdeeds_guards", function()
    local c = makeClient("Rumor")
    local ns, pe, G = c.ns, c.ns.panelEnv, c.ns.panel
    local db, roster = pe.db, pe.roster

    -- Council: Share Mentor note stale check & lsCouncil row click.
    db.received = db.received or {}
    db.petitions = db.petitions or {}
    local p1 = makeSquirePlan(ns, "Vigil", 1765500000)
    local p2 = makeSquirePlan(ns, "Alder", 1765500010)
    local k1 = ns.fingerprint(p1)
    local k2 = ns.fingerprint(p2)
    local n1 = ns.buildMentorNote(p1, "Morth", "Vigil note")
    local n2 = ns.buildMentorNote(p2, "Morth", "Alder note")
    db.received[k1] = {character = "Vigil", rank = "Squire", plan = p1, note = n1, asCouncil = true, receivedAt = 100}
    db.received[k2] = {character = "Alder", rank = "Squire", plan = p2, note = n2, asCouncil = true, receivedAt = 200}

    openDetail(c, "council")
    check(pe.councilHeading:GetText():find("Vigil", 1, true) ~= nil, "council opened on Vigil")
    db.received[k1] = nil -- Vigil leaves before refresh() runs
    clickIn(pe.views.council, "Share Mentor note")
    check(countKeys(db.seals) == 0, "Share Mentor note must NOT propose sharing Alder's note when Vigil left")

    -- lsCouncil stale row open check.
    db.received[k1] = {character = "Vigil", rank = "Squire", plan = p1, note = n1, asCouncil = true, receivedAt = 100}
    openScreen(c, "council")
    local cRow1 = pe.views.council.lsPane.rows[1]
    db.received[k1] = nil
    cRow1.scripts.OnClick(cRow1)
    check(G.lsOpen ~= "council", "stale lsCouncil row click must NOT open shifted entry")

    -- Deeds: Ask witnesses double-click & stale + Authorize Favor stale + lsDeeds stale.
    local dec1 = ns.decode(ns.buildDecision(p1, nil, {outcome = "Approved", reference = "r1", reviewer = "Rumor"}))
    local dec2 = ns.decode(ns.buildDecision(p2, nil, {outcome = "Approved", reference = "r2", reviewer = "Rumor"}))
    local path1 = ns.approvedPath(dec1, ns.decode(p1).character)
    local path2 = ns.approvedPath(dec2, ns.decode(p2).character)
    local qid = path1.quests[1]
    local pet1 = ns.exportPetition(ns.petition(path1, qid, "Proof\n[BL-LOG a1] 2026-12-20 20:00 - Entered dungeon: Deadmines - with UDL: Morth"))
    local pet2 = ns.exportPetition(ns.petition(path2, qid, "Proof\n[BL-LOG a2] 2026-12-20 21:00 - Entered dungeon: Deadmines - with UDL: Morth"))
    local dk1, dk2 = ns.fingerprint(pet1), ns.fingerprint(pet2)
    db.petitions[dk1] = {character = "Vigil", rank = "Squire", questId = qid, json = pet1, receivedAt = 100}
    db.petitions[dk2] = {character = "Alder", rank = "Squire", questId = qid, json = pet2, receivedAt = 200}

    openDetail(c, "deeds")
    local outBefore = countKeys(db.outbox)
    pe.views.deeds.witnesses.scripts.OnClick(pe.views.deeds.witnesses)
    pe.views.deeds.witnesses.scripts.OnClick(pe.views.deeds.witnesses)
    check(countKeys(db.outbox) - outBefore == 1, "double-clicking Ask witnesses must send once, sent " .. (countKeys(db.outbox) - outBefore) .. " (status=" .. tostring(pe.status:GetText()) .. ")")

    -- Stale Authorize Favor when Vigil is removed before refresh().
    db.petitions[dk1].status = "Verified"
    db.petitions[dk1].judgment = ns.buildJudgment(pet1, {outcome = "Verified", reviewer = "Rumor", notes = "ok", reference = "ref1"})
    db.petitions[dk2].status = "Verified"
    db.petitions[dk2].judgment = ns.buildJudgment(pet2, {outcome = "Verified", reviewer = "Rumor", notes = "ok", reference = "ref2"})
    openDetail(c, "deeds")
    db.petitions[dk1] = nil
    pe.views.deeds.credit.scripts.OnClick(pe.views.deeds.credit)
    check(not db.petitions[dk2].creditProposed and not db.petitions[dk2].credit, "stale Authorize Favor must NOT credit shifted deed")

    -- Trials: Authorize 100 Favor stale check.
    local epicId = ns.questsFor("Squire", "Epic")[1]
    local ec1 = ns.buildEpicCustomization(ns.buildDecision(p1, nil, {outcome = "Approved", reference = "dref1", reviewer = "Rumor"}), {mentor = "Morth", questId = epicId, chapters = {"a","b","c","d","e","f"}, benefit = "b", evidence = "e", reference = "cref1"})
    local ec2 = ns.buildEpicCustomization(ns.buildDecision(p2, nil, {outcome = "Approved", reference = "dref2", reviewer = "Rumor"}), {mentor = "Morth", questId = epicId, chapters = {"a","b","c","d","e","f"}, benefit = "b", evidence = "e", reference = "cref2"})
    local er1 = ns.buildEpicReview(ec1, {outcome = "Approved", reviewer = "Rumor", reference = "er1", notes = "ok"})
    local er2 = ns.buildEpicReview(ec2, {outcome = "Approved", reviewer = "Rumor", reference = "er2", notes = "ok"})
    local ep1 = ns.buildEpicPetition(er1, {done = {true,true,true,true,true,true}, evidence = "done"})
    local ep2 = ns.buildEpicPetition(er2, {done = {true,true,true,true,true,true}, evidence = "done"})
    db.epics = {
        ["d1"] = {character = "Vigil", mentor = "Morth", status = "Verified", customization = ec1, review = er1, petition = ep1, judgment = ns.buildEpicJudgment(ep1, {outcome = "Verified", reviewer = "Rumor", reference = "eref1", notes = "ok"}), receivedAt = 100},
        ["d2"] = {character = "Alder", mentor = "Morth", status = "Verified", customization = ec2, review = er2, petition = ep2, judgment = ns.buildEpicJudgment(ep2, {outcome = "Verified", reviewer = "Rumor", reference = "eref2", notes = "ok"}), receivedAt = 200},
    }
    openDetail(c, "trials")
    local openTrialName = pe.trialsHeading:GetText()
    local goneId = openTrialName:find("Vigil", 1, true) and "d1" or "d2"
    local otherId = goneId == "d1" and "d2" or "d1"
    db.epics[goneId] = nil
    pe.views.trials.credit.scripts.OnClick(pe.views.trials.credit)
    check(not db.epics[otherId].creditProposed and not db.epics[otherId].credit, "stale Authorize 100 Favor must NOT credit shifted Epic Quest")
end)

-- 5. Operations: keepPick + Advance double-click + Assign stale + New campaign stability.
test("operations_advance_assign_and_doubleclick", function()
    local c = makeClient("Rumor")
    local ns, pe, G = c.ns, c.ns.panelEnv, c.ns.panel
    local db, roster = pe.db, pe.roster

    local op1Json = ns.buildOperation({campaign = ns.CAMPAIGNS[1], start = "2027-01-10", ["end"] = "2027-01-20", leader = "Morth", objectives = "Obj 1", reviewer = "Rumor", reference = "Ref 1", now = 1765500000})
    local op2Json = ns.buildOperation({campaign = ns.CAMPAIGNS[2], start = "2027-01-15", ["end"] = "2027-01-25", leader = "Morth", objectives = "Obj 2", reviewer = "Rumor", reference = "Ref 2", now = 1765500010})
    ns.receiveCampaign(db, op1Json, ns.decode(op1Json), "Rumor", "Rumor", roster)
    ns.receiveCampaign(db, op2Json, ns.decode(op2Json), "Rumor", "Rumor", roster)

    openDetail(c, "operations")
    local rows = pe.operationRows()
    check(#rows == 2, "expected 2 operations")
    local shownKey = rows[1].key
    local otherKey = rows[2].key

    -- Double-click Advance: must only advance shownKey once (Prepared -> Scheduled), NOT to Active.
    pe.views.operations.advance.scripts.OnClick(pe.views.operations.advance)
    pe.views.operations.advance.scripts.OnClick(pe.views.operations.advance)
    check(db.campaigns[shownKey].status == "Scheduled", "double-click Advance must stop at Scheduled, got " .. tostring(db.campaigns[shownKey].status))

    -- Assign on the SAME campaign must still work after Advance.
    c.env.UDLBlackLedgerOpMember:SetText("Vigil")
    pe.views.operations.assign.scripts.OnClick(pe.views.operations.assign)
    local assignedToShown = false
    for _, d in pairs(db.campaignDeeds or {}) do
        if d.operationCreatedAt == shownKey then assignedToShown = true end
    end
    check(assignedToShown, "Assign must still work on selected campaign after Advance")

    -- Stale removal before refresh(): Advance must NOT advance otherKey!
    db.campaigns[shownKey] = nil
    pe.views.operations.advance.scripts.OnClick(pe.views.operations.advance)
    check(db.campaigns[otherKey].status == "Prepared", "stale Advance must NOT advance shifted campaign")
end)

-- 6. Mentor, Chronicles, Witness, Campaign, Examine, Order, Activities.
test("order_and_path_list_guards", function()
    local c = makeClient("Morth")
    local ns, pe, G = c.ns, c.ns.panelEnv, c.ns.panel
    local db, roster = pe.db, pe.roster

    -- Mentor draft & stale guard.
    db.received = db.received or {}
    db.petitions = db.petitions or {}
    local p1 = makeSquirePlan(ns, "Vigil", 1765500000)
    local p2 = makeSquirePlan(ns, "Alder", 1765500010)
    local k1, k2 = ns.fingerprint(p1), ns.fingerprint(p2)
    db.received[k1] = {character = "Vigil", rank = "Squire", plan = p1, asMentor = true, receivedAt = 100}
    db.received[k2] = {character = "Alder", rank = "Squire", plan = p2, asMentor = true, receivedAt = 200}
    openDetail(c, "mentor")
    typeInto(pe.mentorNote, "Note for Vigil")
    clickIn(pe.views.mentor, "Next")
    check(pe.mentorNote:GetText() == "", "mentorNote must not carry over to Alder (heading=" .. tostring(pe.mentorHeading:GetText()) .. ")")
    clickIn(pe.views.mentor, "Previous")
    check(pe.mentorNote:GetText() == "Note for Vigil", "mentorNote must restore Vigil draft")
    db.received[k1] = nil
    pe.views.mentor.send.scripts.OnClick(pe.views.mentor.send)
    check(not db.received[k2].myNote, "stale mentor send must NOT attach Vigil note to Alder")

    -- Examine double-click guard (sent item sorts below unsent item).
    local dec1 = ns.decode(ns.buildDecision(p1, nil, {outcome = "Approved", reference = "r1", reviewer = "Rumor"}))
    local dec2 = ns.decode(ns.buildDecision(p2, nil, {outcome = "Approved", reference = "r2", reviewer = "Rumor"}))
    local path1 = ns.approvedPath(dec1, ns.decode(p1).character)
    local path2 = ns.approvedPath(dec2, ns.decode(p2).character)
    local qid = path1.quests[1]
    local e1 = ns.exportPetition(ns.petition(path1, qid, "ev1"))
    local e2 = ns.exportPetition(ns.petition(path2, qid, "ev2"))
    local ek1, ek2 = ns.fingerprint(e1), ns.fingerprint(e2)
    db.examinations = db.examinations or {}
    db.examinations[ek1] = {character = "Vigil", rank = "Squire", questId = qid, json = e1, receivedAt = 100}
    db.examinations[ek2] = {character = "Alder", rank = "Squire", questId = qid, json = e2, receivedAt = 200}
    openDetail(c, "examine")
    typeInto(pe.UDLBlackLedgerExamReference, "BL-EX-1")
    typeInto(pe.UDLBlackLedgerExamNotes, "Vigil ok")
    pe.views.examine.recommendation.scripts.OnClick(pe.views.examine.recommendation)
    local sendExam = clickIn(pe.views.examine, "Send examination")
    typeInto(pe.UDLBlackLedgerExamReference, "BL-EX-2")
    typeInto(pe.UDLBlackLedgerExamNotes, "Second ok")
    sendExam.scripts.OnClick(sendExam)
    check(db.examinations[ek1].sent and not db.examinations[ek2].sent, "double-click Send examination must only examine 1 deed")

    -- Chronicles keepPick when earlier alphabetical report arrives.
    roster["Alder"] = roster["Alder"] or {rank = "Squire", full = "Alder", display = "Alder", online = true}
    local chWeek = ns.chronicleWeek()
    local ch2 = ns.buildChronicle({character = "Vigil", rank = "Squire", week = chWeek, text = "Vigil report"})
    ns.receiveChronicle(db, ch2, ns.decode(ch2), "Vigil", "Morth", roster)
    openDetail(c, "chronicles")
    local ch1 = ns.buildChronicle({character = "Alder", rank = "Squire", week = chWeek, text = "Alder report"})
    ns.receiveChronicle(db, ch1, ns.decode(ch1), "Alder", "Morth", roster)
    pe.refresh()
    typeInto(pe.commentEditor, "Good work")
    pe.views.chronicles.comment.scripts.OnClick(pe.views.chronicles.comment)
    local vk = ns.chronicleKey("Vigil", chWeek)
    local ak = ns.chronicleKey("Alder", chWeek)
    check(next(db.chronicles[vk].comments or {}) ~= nil and next(db.chronicles[ak].comments or {}) == nil,
        "chronicles comment must stay on Vigil when Alder inserts ahead")

    -- Activities keepPick.
    local act1 = ns.buildRecruitActivity({recruit = "Bone", knight = "Morth", title = "Old Task", objectives = "o1", today = "2026-12-20"})
    ns.receiveRecruit(db, act1, ns.decode(act1), "Morth", "Morth", roster)
    local rep1 = ns.buildRecruitReport(act1, "Bone", "Done old")
    ns.receiveRecruit(db, rep1, ns.decode(rep1), "Bone", "Morth", roster)
    openDetail(c, "activities")
    local act1Id = pe.G.activityRows()[1].id
    c.env.time = function() return 1765500050 end
    local act2 = ns.buildRecruitActivity({recruit = "Ghoul", knight = "Morth", title = "New Task", objectives = "o2", today = "2026-12-20"})
    ns.receiveRecruit(db, act2, ns.decode(act2), "Morth", "Morth", roster)
    local rep2 = ns.buildRecruitReport(act2, "Ghoul", "Done new")
    ns.receiveRecruit(db, rep2, ns.decode(rep2), "Ghoul", "Morth", roster)
    pe.refresh()
    pe.views.activities.ack.scripts.OnClick(pe.views.activities.ack)
    check(db.activities[act1Id].ack and not db.activities[pe.G.activityRows()[1].id ~= act1Id and pe.G.activityRows()[1].id or ""].ack,
        "activities ack must stay on Old Task when New Task sorts to index 1")
end)

-- 7. Calendar: stale event, cancelled disappearance, and double-click Cancel event.
test("calendar_stale_cancelled_and_doubleclick", function()
    local c = makeClient("Rumor")
    local ns, pe, G = c.ns, c.ns.panelEnv, c.ns.panel
    local db, roster = pe.db, pe.roster

    local ev2 = ns.buildEvent({id = "EV-2", organizer = "Rumor", kind = "Raid", place = "Molten Core", title = "Later Raid", startsAt = "2027-01-20 20:00", size = 40, now = "2027-01-01 12:00"})
    local ev3 = ns.buildEvent({id = "EV-3", organizer = "Rumor", kind = "Raid", place = "BWL", title = "Third Raid", startsAt = "2027-01-25 20:00", size = 40, now = "2027-01-01 12:00"})
    ns.receiveCalendar(db, ev2, ns.decode(ev2), "Rumor", "Rumor", roster)
    ns.receiveCalendar(db, ev3, ns.decode(ev3), "Rumor", "Rumor", roster)
    local id2, id3 = ns.decode(ev2).id, ns.decode(ev3).id

    openScreen(c, "calendar")
    check(G.selectedEvent() and G.selectedEvent().id == id2, "calendar selected id2")

    -- Earlier event arrives without refresh(): Decline must still target id2, not id1!
    local ev1 = ns.buildEvent({id = "EV-1", organizer = "Rumor", kind = "Raid", place = "Onyxia's Lair", title = "Earlier Raid", startsAt = "2027-01-10 20:00", size = 40, now = "2027-01-01 12:00"})
    ns.receiveCalendar(db, ev1, ns.decode(ev1), "Rumor", "Rumor", roster)
    local id1 = ns.decode(ev1).id
    pe.views.calendar.decline.scripts.OnClick(pe.views.calendar.decline)
    check(db.signups[id2] and db.signups[id2].rumor and db.signups[id2].rumor.status == "Declined", "Decline must target id2")
    check(not (db.signups[id1] and db.signups[id1].rumor), "Decline must NOT target newly arrived id1")

    -- Cancel id2: refresh clears G.event instead of sliding to id3; double-click Cancel never cancels id3!
    pe.refresh()
    check(G.selectedEvent() and G.selectedEvent().id == id2, "calendar keepPick must keep id2")
    pe.views.calendar.cancel.scripts.OnClick(pe.views.calendar.cancel)
    check(db.events[id2].cancelled == true, "id2 must be cancelled")
    check(G.event == 0 and G.selectedEvent() == nil, "cancelled event disappearing must clear selection instead of sliding to next event")
    pe.views.calendar.cancel.scripts.OnClick(pe.views.calendar.cancel)
    check(not db.events[id3].cancelled, "double-click Cancel event must NOT cancel id3")
end)

-- 8. Polls, Ask, News, Bounties, Bone Games.
test("polls_ask_news_bounties_bonegames", function()
    local c = makeClient("Rumor")
    local ns, pe, G = c.ns, c.ns.panelEnv, c.ns.panel
    local db, roster = pe.db, pe.roster

    -- Polls: double-click Close poll must NOT close second poll.
    local pj1 = ns.buildPoll({id = "PL-1", question = "Poll one?", options = "Yes, No", by = "Rumor", clock = 1765500000})
    local pj2 = ns.buildPoll({id = "PL-2", question = "Poll two?", options = "Yes, No", by = "Rumor", clock = 1765500010})
    ns.receiveCommunity(db, pj1, ns.decode(pj1), "Rumor", "Rumor", roster)
    ns.receiveCommunity(db, pj2, ns.decode(pj2), "Rumor", "Rumor", roster)
    local pid1, pid2 = ns.decode(pj1).id, ns.decode(pj2).id
    openScreen(c, "polls")
    local firstPollId = G.pollIndex and ns.polls(db)[G.pollIndex].id
    local secondPollId = firstPollId == pid1 and pid2 or pid1
    pe.views.polls.close.scripts.OnClick(pe.views.polls.close)
    pe.views.polls.close.scripts.OnClick(pe.views.polls.close)
    check(db.polls[firstPollId].closed == true and not db.polls[secondPollId].closed,
        "double-click Close poll must close only 1 poll")

    -- Ask: vanished selected question preserves draft and blocks stale Answer it.
    local qj1 = ns.buildQuestion("Vigil", "vigil-q1", "Question one?", 1765500000)
    local qj2 = ns.buildQuestion("Vigil", "vigil-q2", "Question two?", 1765500010)
    ns.receiveSocial(db, qj1, ns.decode(qj1), "Vigil", "Rumor", roster)
    ns.receiveSocial(db, qj2, ns.decode(qj2), "Vigil", "Rumor", roster)
    G.askSelected = "vigil-q1"
    openScreen(c, "ask")
    typeInto(G.askBox, "Draft for q1")
    db.questions["vigil-q1"] = nil -- evicted before refresh()
    G.answerIt.scripts.OnClick(G.answerIt)
    check(#(db.questions["vigil-q2"].answers or {}) == 0, "stale Answer it must NOT attach draft to vigil-q2")
    check(G.askBox:GetText() == "Draft for q1", "draft in askBox must be preserved")
    check(G.askSelected == nil, "askSelected must clear when selected question vanishes")

    -- News: welcome / announce stay on selected item when newer item arrives.
    db.news = {}
    ns.addNews(db, {key = "n1", kind = "notice", text = "Old Notice", at = "2027-01-01 10:00", subject = "Bone"})
    openScreen(c, "news")
    ns.addNews(db, {key = "n2", kind = "notice", text = "New Notice", at = "2027-01-01 11:00", subject = "Ghoul"})
    c.env.chat = {}
    pe.views.news.announce.scripts.OnClick(pe.views.news.announce)
    local ann = c.env.chat[#c.env.chat] and c.env.chat[#c.env.chat].text or ""
    check(ann:find("Old Notice", 1, true) ~= nil and not ann:find("New Notice", 1, true), "announce must send Old Notice, not newly arrived New Notice (got: " .. ann .. ")")

    -- Bounties: double-click Withdraw must not withdraw second bounty; new bounty must not redirect pledge.
    local bToday = G.today()
    local bj1 = ns.buildBounty({placer = "Rumor", target = "OakEnemy", gold = 10, clock = 1765499980, reason = "r1", days = 7, today = bToday})
    local bj2 = ns.buildBounty({placer = "Rumor", target = "PineEnemy", gold = 10, clock = 1765499990, reason = "r2", days = 7, today = bToday})
    ns.receiveBounty(db, bj1, ns.decode(bj1), "Rumor", "Rumor", roster)
    ns.receiveBounty(db, bj2, ns.decode(bj2), "Rumor", "Rumor", roster)
    openScreen(c, "bounties")
    local bRows = G.boardRows()
    local bFirst, bSecond = bRows[1].id, bRows[2].id
    pe.views.bounties.withdraw.scripts.OnClick(pe.views.bounties.withdraw)
    pe.views.bounties.withdraw.scripts.OnClick(pe.views.bounties.withdraw)
    check(db.bounties[bFirst].status == "Withdrawn" and db.bounties[bSecond].status == "Open",
        "double-click Withdraw must withdraw only 1 bounty")

    -- Bone Games: double-click Seal Yes must NOT seal second ask prophecy; stale expire before refresh must not stake neighbor.
    ns.setFeature(db.ui, "oracle", true)
    local now = c.ns.panel.serverNow()
    local o1 = {id = "ask-1", type = "ask", text = "First ask?", by = "Morth", at = now - 7200, closes = now - 10, stakes = {}}
    local o2 = {id = "ask-2", type = "ask", text = "Second ask?", by = "Morth", at = now - 7100, closes = now - 10, stakes = {}}
    ns.games(db).oracle["ask-1"] = o1
    ns.games(db).oracle["ask-2"] = o2
    openScreen(c, "bonegames")
    local openO = ns.oracleOpen(db, now)
    local firstO = openO[1].id
    local secondO = openO[2].id
    G.bnSealYes.scripts.OnClick(G.bnSealYes)
    G.bnSealYes.scripts.OnClick(G.bnSealYes)
    check(ns.games(db).oracle[firstO].result == "yes" and ns.games(db).oracle[secondO].result == nil,
        "double-click Seal Yes must seal only 1 prophecy")
end)

-- 9. Wars, Battlegrounds, Duels, Reviews, Saga, Souls, Settings.
test("wars_bg_duels_reviews_saga_souls_settings", function()
    local c = makeClient("Rumor")
    local ns, pe, G = c.ns, c.ns.panelEnv, c.ns.panel
    local db, roster = pe.db, pe.roster

    -- Wars: battle selection pinned when newer challenge sorts ahead.
    ns.setFeature(db.ui, "guildbattles", true)
    G.battleMode = true
    local b1 = ns.newBattle({by = "Rumor", guild = "Guild One", zone = "Hillsbrad Foothills", radius = 0, when = "2027-01-10 20:00", start = 1765600000, minutes = 60, team = 10, rules = "", now = 1765500000})
    b1.tally = {}
    ns.battles(db)[b1.id] = b1
    openScreen(c, "wars")
    local b2 = ns.newBattle({by = "Rumor", guild = "Guild Two", zone = "Hillsbrad Foothills", radius = 0, when = "2027-01-20 20:00", start = 1765700000, minutes = 60, team = 10, rules = "", now = 1765500010})
    b2.tally = {}
    ns.battles(db)[b2.id] = b2
    pe.refresh()
    G.battleAcceptButton.scripts.OnClick(G.battleAcceptButton)
    check(b1.status == "Accepted" and b2.status == "Challenge", "Accepted must target b1, not newly sorted b2")

    -- Battlegrounds: warband selection pinned when newer warband sorts ahead.
    ns.setFeature(db.ui, "warbands", true)
    local wj1 = ns.buildWarband("Morth", "Band One", "Any", 10, 0, 1765500010)
    ns.receiveWarband(db, ns.decode(wj1), "Morth", roster, 1765500010)
    local wid1 = ns.decode(wj1).id
    openScreen(c, "battlegrounds")
    local wj2 = ns.buildWarband("Grave", "Band Zero", "Any", 10, 0, 1765500000)
    ns.receiveWarband(db, ns.decode(wj2), "Grave", roster, 1765500000)
    local wid2 = ns.decode(wj2).id
    local joinBtn = c.button("Join")
    joinBtn.scripts.OnClick(joinBtn)
    check(ns.warbandOf(db, "Rumor") and ns.warbandOf(db, "Rumor").id == wid1, "Join must join Band One, not newly sorted Band Zero")

    -- Duels: G.onSystemLine changing G.cupMatch must NOT award winner via stale G.dgWinA; dgJoin stale check.
    ns.setFeature(db.ui, "duels", true)
    local tj = ns.buildTourney("Rumor", "Cup One", "single", 1, "", "Arena", 1765500000)
    ns.receiveTourney(db, ns.decode(tj), "Rumor", roster, 1765500000)
    local tid = ns.decode(tj).id
    for _, f in ipairs({"Bone", "Ghoul", "Vigil", "Morth"}) do
        ns.receiveTourney(db, ns.decode(ns.buildTourneyMove(f, tid, "join")), f, roster, 1765500001)
    end
    ns.receiveTourney(db, ns.decode(ns.buildTourneyMove("Rumor", tid, "start", {seed = 1})), "Rumor", roster, 1765500002)
    openScreen(c, "duels")
    local tObj = G.myTourney(true)
    local m1 = tObj.rounds[1][1]
    local m2 = tObj.rounds[1][2]
    check(m1 and m2 and G.picks and G.picks.duels_match and G.picks.duels_match.id == (tObj.id .. "|" .. m1.id), "duels opened on m1")
    -- Open match advances to m2 (via cupMatch or completed m1) without refresh().
    G.cupMatch = m2.id
    G.dgWinA.scripts.OnClick(G.dgWinA)
    check(m1.winner == nil and m2.winner == nil, "stale dgWinA must NOT award win to m2 while showing m1")

    -- dgJoin stale tournament check.
    local tjOld = ns.buildTourney("Morth", "Old Cup", "single", 1, "", "Arena", 1765500000)
    ns.receiveTourney(db, ns.decode(tjOld), "Morth", roster, 1765500000)
    local oldCupId = ns.decode(tjOld).id
    openScreen(c, "duels")
    check(G.picks and G.picks.duels_cup and G.picks.duels_cup.id == oldCupId, "duels_cup pinned to Old Cup")
    local tjNew = ns.buildTourney("Grave", "Surprise Cup", "single", 1, "", "Arena", 1765500050)
    ns.receiveTourney(db, ns.decode(tjNew), "Grave", roster, 1765500050)
    local newCupId = ns.decode(tjNew).id
    G.dgJoin.scripts.OnClick(G.dgJoin)
    local inNew = false
    for _, f in ipairs(ns.tourneys(db)[newCupId].fighters) do if f == "Rumor" then inNew = true end end
    check(not inNew, "stale dgJoin must NOT sign up for Surprise Cup")

    -- Souls: Thank avenger must not thank newly arrived avenger or double-click second avenger.
    db.avengers = {
        {by = "Morth", enemy = "Oak", at = c.ns.panel.serverNow() - 60},
    }
    openScreen(c, "souls")
    table.insert(db.avengers, 1, {by = "Hollow", enemy = "Pine", at = c.ns.panel.serverNow() - 10})
    G.avengeThank.scripts.OnClick(G.avengeThank)
    check(not db.avengers[1].thanked and db.avengers[2].thanked, "Thank avenger must thank Morth (displayed), not Hollow")

    -- Settings: Confirm <alt> / Not mine stale shift & double-click.
    db.myAlts, db.refusedAlts = {}, {}
    ns.receive(db, ns.buildHello("Ghoul", "0.289.0", "Rumor", {}), roster["Ghoul"] and "Ghoul" or "Ghoul-Forever", "Rumor", roster)
    openScreen(c, "settings")
    G.settingsGoto("Characters")
    G.refreshSettings()
    check(G.confirmAltButton:GetText() == "Confirm Ghoul", "button shows Confirm Ghoul, got: " .. tostring(G.confirmAltButton:GetText()))
    ns.receive(db, ns.buildHello("Bone", "0.289.0", "Rumor", {}), roster["Bone"] and "Bone" or "Bone-Forever", "Rumor", roster)
    -- Click Confirm before refreshSettings() runs!
    G.confirmAltButton.scripts.OnClick(G.confirmAltButton)
    check(not (db.myAlts and db.myAlts.bone), "stale Confirm must NOT confirm newly arrived Bone")
    -- Now button shows Confirm Bone; double-clicking Confirm must NOT confirm Ghoul too!
    G.confirmAltButton.scripts.OnClick(G.confirmAltButton)
    G.confirmAltButton.scripts.OnClick(G.confirmAltButton)
    check(db.myAlts and db.myAlts.bone == "Bone" and not db.myAlts.ghoul,
        "double-clicking Confirm alt must confirm Bone only, not Ghoul")
end)

-- 10. Reviews, Saga, Witness, Campaign, Order Exams.
test("reviews_saga_and_order_guards", function()
    local c = makeClient("Rumor")
    local ns, pe, G = c.ns, c.ns.panelEnv, c.ns.panel
    local db, roster = pe.db, pe.roster
    local now = c.ns.panel.serverNow()

    -- Reviews: Answer must stay pinned to the selected ask when an earlier ask arrives.
    ns.setFeature(db.ui, "reviews", true)
    G.rv.answering = true
    local d = {killer = "Oak", class = "Warrior", zone = "The Barrens", at = now - 600}
    local rv1 = ns.decode(ns.buildReviewAsk("Vigil", "Rumor", d, "Why?", now - 100))
    ns.reviews(db).inbox[rv1.id] = rv1
    openScreen(c, "reviews")
    local rv2 = ns.decode(ns.buildReviewAsk("Hollow", "Rumor", d, "Earlier?", now - 200))
    ns.reviews(db).inbox[rv2.id] = rv2
    pe.refresh()
    typeInto(G.rvAnswer, "Keep moving")
    local ansBtn
    for _, w in ipairs(G.rvAnswerWidgets) do if w.kind == "Button" and w.text == "Answer" then ansBtn = w end end
    ansBtn.scripts.OnClick(ansBtn)
    check(rv1.answered and not rv2.answered, "reviews Answer must stay on rv1 when rv2 sorts ahead (status=" .. tostring(pe.status:GetText()) .. ")")

    -- Saga: Pin line must stay pinned to selected line when an earlier line arrives.
    ns.setFeature(db.ui, "scribe", true)
    local s = ns.saga(db)
    s.lines = {
        {id = "sg-1", text = "First line", at = now - 100, day = math.floor((now - 100) / 86400)},
    }
    openScreen(c, "saga")
    table.insert(s.lines, 1, {id = "sg-2", text = "Earlier line", at = now - 200, day = math.floor((now - 200) / 86400)})
    pe.refresh()
    G.sgPin.scripts.OnClick(G.sgPin)
    check(s.pins[1] and s.pins[1].id == "sg-1", "saga Pin line must stay on sg-1 when sg-2 inserts ahead")

    -- Order exams: Propose exam review must stay pinned to selected examination when an earlier one arrives.
    local p1 = makeSquirePlan(ns, "Vigil", now - 100)
    local p2 = makeSquirePlan(ns, "Alder", now - 200)
    local dec1 = ns.decode(ns.buildDecision(p1, nil, {outcome = "Approved", reference = "r1", reviewer = "Rumor"}))
    local dec2 = ns.decode(ns.buildDecision(p2, nil, {outcome = "Approved", reference = "r2", reviewer = "Rumor"}))
    local path1 = ns.approvedPath(dec1, ns.decode(p1).character)
    local path2 = ns.approvedPath(dec2, ns.decode(p2).character)
    local qid = path1.quests[1]
    local pet1 = ns.exportPetition(ns.petition(path1, qid, "ev1"))
    local pet2 = ns.exportPetition(ns.petition(path2, qid, "ev2"))
    local dk1, dk2 = ns.fingerprint(pet1), ns.fingerprint(pet2)
    local ex1 = ns.buildExamination(pet1, {knight = "Morth", recommendation = "Recommend approval", reference = "r1", observations = "o1", checks = {original = true, objectives = true, duplicate = true}})
    local ex2 = ns.buildExamination(pet2, {knight = "Morth", recommendation = "Recommend approval", reference = "r2", observations = "o2", checks = {original = true, objectives = true, duplicate = true}})
    db.petitions = db.petitions or {}
    db.petitions[dk1] = {character = "Vigil", rank = "Squire", questId = qid, json = pet1, receivedAt = now - 100, examinations = {Morth = ex1}}
    openDetail(c, "orderexams")
    db.petitions[dk2] = {character = "Alder", rank = "Squire", questId = qid, json = pet2, receivedAt = now - 200, examinations = {Morth = ex2}}
    pe.refresh()
    db.seals = {}
    clickIn(pe.views.orderexams, "Propose exam review")
    local _, sealRow = next(db.seals)
    check(sealRow and tostring(sealRow.json):find("Vigil", 1, true), "orderexams must propose review for Vigil, not newly arrived Alder")
end)

io.write(string.format("\naudit-0290-list-core: %d passed, %d failed\n", passed, #failed))
if #failed > 0 then os.exit(1) end

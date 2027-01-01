-- Records, seals and ranks audit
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
-- Verification checks for core Path, Deed, Epic, Seal, Death Review, and Campaign fixes.
-- Run from the addon repository root:
--   lua5.1 check.lua

local h = assert(io.open("tests/addon/panel.lua", "rb"), "run from repository root containing tests/addon/panel.lua")
local source = h:read("*a"):gsub("\r\n", "\n")
h:close()
local cut = assert(source:find("local vigil, morth, rumor = newClient", 1, true), "cannot locate newClient in tests/addon/panel.lua")
local newClient = assert(loadstring(source:sub(1, cut - 1) .. "return newClient"))()

local function cloneSaved(ns, db)
    local packed = ns.packRecords(db)
    local copy = ns.unpackRecords(packed)
    return ns.mendSaved(copy)
end

local function makeGuild(entries)
    local clients, byLower = {}, {}
    local simClock = 1765400000
    for _, e in ipairs(entries) do
        local c = newClient(e.name)
        c.env.time = function() return simClock end
        c.env.GetServerTime = function() return simClock end
        c.env.GetNumGuildMembers = function() return #entries end
        c.env.GetGuildRosterInfo = function(i)
            local m = entries[i]
            local full = m.full or (m.name .. "-Forever")
            return full, m.rank, m.index, 60, "Warrior", "Orgrimmar", "", "", m.online ~= false
        end
        c.pe = c.ns.panelEnv
        c.G = c.ns.panel
        c.event("GUILD_ROSTER_UPDATE")
        c.db = c.pe.db
        clients[e.name] = c
        byLower[e.name:lower()] = c
    end
    local function setRoster(newEntries)
        entries = newEntries
        for _, c in pairs(clients) do
            c.env.GetNumGuildMembers = function() return #entries end
            c.env.GetGuildRosterInfo = function(i)
                local m = entries[i]
                local full = m.full or (m.name .. "-Forever")
                return full, m.rank, m.index, 60, "Warrior", "Orgrimmar", "", "", m.online ~= false
            end
            c.event("GUILD_ROSTER_UPDATE")
        end
    end
    local function deliverAll()
        simClock = simClock + 5
        for _ = 1, 80 do
            local moved = false
            for senderName, c in pairs(clients) do
                if c.G and c.G.undoSettle then c.G.undoSettle() end
                for _, tick in ipairs(c.env.tickers or {}) do pcall(tick) end
                if c.pe.courier and c.pe.courier.flush then c.pe.courier.flush(200) end
                local sent = c.env.sent
                if #sent > 0 then
                    c.env.sent = {}
                    for _, msg in ipairs(sent) do
                        local prefix, text, dest = msg[1], msg[2], msg[3]
                        moved = true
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
    return {clients = clients, deliverAll = deliverAll, setRoster = setRoster, now = function() return simClock end, advance = function(s) simClock = simClock + (s or 5) end}
end

local function validSelections(ns, rank)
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
    for _, id in ipairs(ns.pickable(rank)) do
        if #picks < rule.picks then addPick(id) end
    end
    local chosen, electives, oathFavor = {}, {}, 0
    local changed = true
    while oathFavor < target.oath and changed do
        changed = false
        for _, id in ipairs(ns.questsFor(rank, "Elective")) do
            if not chosen[id] and ns.treeCanAdd(rank, id, chosen) then
                chosen[id] = true
                electives[#electives + 1] = id
                oathFavor = oathFavor + ns.catalog[id].favor
                changed = true
                if oathFavor >= target.oath then break end
            end
        end
    end
    return picks, pickSet, electives, chosen
end

local function sealAll(g, icNames)
    for _ = 1, 6 do
        local did = false
        for _, name in ipairs(icNames) do
            local c = g.clients[name]
            for _, row in ipairs(c.ns.pendingSeals(c.db)) do
                local already = false
                for s in pairs(row.entry.sealers or {}) do
                    if c.ns.sameName(s, name) then already = true end
                end
                if not already then
                    local ok = pcall(c.G.sealRow, row)
                    if ok then did = true end
                end
            end
        end
        g.deliverAll()
        if not did then break end
    end
end

local function openView(c, key)
    c.G.pagesWait = false
    if not c.env.UDLBlackLedgerFrame:IsShown() then c.env.SlashCmdList.UDLBLACKLEDGER() end
    c.G.showView(key)
    c.pe.refresh()
end

local function click(btn)
    local fn = btn and btn:GetScript("OnClick")
    assert(fn, "button has no OnClick")
    return fn(btn, "LeftButton")
end

local function findBtn(parent, label)
    for _, child in ipairs({parent:GetChildren()}) do
        if child.GetText and child:GetText() == label then return child end
    end
    return nil
end

local tests = {}
local function addTest(name, fn) tests[#tests + 1] = {name = name, fn = fn} end

-- 1. Bone Tree lock on Council deed review and integrity warning
addTest("test_bone_tree_council_lock_and_warning", function()
    local g = makeGuild({
        {name = "Morth", rank = "Arch Lich", index = 0},
        {name = "Vigil", rank = "Officer", index = 1},
        {name = "Bone", rank = "Officer", index = 1},
        {name = "Ash", rank = "Initiate", index = 4},
    })
    local morth, vigil, bone, ash = g.clients.Morth, g.clients.Vigil, g.clients.Bone, g.clients.Ash
    local picks, _, electives = validSelections(ash.ns, "Initiate")
    local planJson = ash.ns.buildPlan({rank = "Initiate", character = "Ash", picks = picks, electives = electives})
    assert(morth.ns.receive(morth.db, planJson, "Ash", "Morth", morth.pe.roster) == "plan")
    local decJson = morth.ns.buildDecision(planJson, nil, {outcome = "Approved", reference = "BL-PATH-1", notes = "Approved.", reviewer = "Morth"})
    for _, c in ipairs({morth, vigil, bone, ash}) do
        assert(c.ns.receive(c.db, decJson, "Morth", c.pe.me, c.pe.roster, true) == "decision")
    end
    -- Submit a locked Sworn Oath petition while 0 Marrow quests are verified
    local lockedElec = electives[1]
    local petJson = ash.ns.exportPetition(ash.ns.petition(ash.db.path, lockedElec, "Evidence code: UDL-TREE1\nAttempted early oath"))
    local kind, pkey = morth.ns.receive(morth.db, petJson, "Ash", "Morth", morth.pe.roster)
    assert(kind == "petition", "Council receives petition")

    -- Integrity report must include a Bone Tree warning
    local lines = morth.ns.integrityReport(morth.db, morth.db.petitions[pkey], morth.G.allPetitions(), morth.pe.roster)
    local hasWarn = false
    for _, line in ipairs(lines) do
        if line:find("Bone Tree:", 1, true) then hasWarn = true end
    end
    assert(hasWarn, "integrityReport must emit a Bone Tree warning for a locked Sworn Oath")

    -- Council Send judgment -> Verified must block and not create a seal proposal
    openView(morth, "deeds")
    local idx = 1
    for i, row in ipairs(morth.pe.petitionRows()) do if row.key == pkey then idx = i; break end end
    morth.G.lsOpenPage("deeds", function() morth.pe.deedIndex = idx; morth.pe.judgmentIndex = 1 end)
    morth.pe.deedReference:SetText("BL-REF-LOCK")
    morth.pe.deedNotes:SetText("Verified.")
    click(findBtn(morth.pe.views.deeds, "Send judgment"))
    local st = morth.pe.status:GetText() or ""
    assert(st:find("Marrow", 1, true) or st:find("Bone Tree", 1, true) or st:find("Mandatory", 1, true),
        "Verify on locked Sworn Oath must be blocked, got status: " .. st)
    assert(#morth.ns.pendingSeals(morth.db) == 0, "No seal proposal may be created for a locked Sworn Oath")

    -- Normal case: once branch Marrow is verified, Sworn Oath verification succeeds
    local elecBranch = morth.ns.branchOf(morth.ns.catalog[lockedElec].activity)
    for _, qid in ipairs(picks) do
        if morth.ns.branchOf(morth.ns.catalog[qid].activity) == elecBranch then
            local mp = ash.ns.exportPetition(ash.ns.petition(ash.db.path, qid, "Evidence code: UDL-MARR1\nDone"))
            local _, mk = morth.ns.receive(morth.db, mp, "Ash", "Morth", morth.pe.roster)
            local mj = morth.ns.buildJudgment(mp, {outcome = "Verified", reference = "BL-M", notes = "Verified.", reviewer = "Morth", picks = true})
            morth.ns.receive(morth.db, mj, "Morth", "Morth", morth.pe.roster, true)
            assert(morth.db.petitions[mk].status == "Verified")
        end
    end
    local lines2 = morth.ns.integrityReport(morth.db, morth.db.petitions[pkey], morth.G.allPetitions(), morth.pe.roster)
    for _, line in ipairs(lines2) do
        assert(not line:find("Bone Tree:", 1, true), "No Bone Tree warning once Marrow is verified: " .. line)
    end
end)

-- 2. Squire Mandatory Favor credit accepted when authorizing Council member lacks Path, and ternary fix
addTest("test_squire_mandatory_credit_without_path_on_council", function()
    local g = makeGuild({
        {name = "Morth", rank = "Arch Lich", index = 0},
        {name = "Vigil", rank = "Officer", index = 1},
        {name = "Bone", rank = "Officer", index = 1},
        {name = "Rumor", rank = "Squire", index = 3},
    })
    local morth, vigil, bone, rumor = g.clients.Morth, g.clients.Vigil, g.clients.Bone, g.clients.Rumor
    local picks, _, electives = validSelections(rumor.ns, "Squire")
    local diffMandId
    for _, id in ipairs(picks) do
        if rumor.ns.catalog[id].favor ~= 15 then diffMandId = id; break end
    end
    assert(diffMandId, "need Squire Mandatory quest with catalog favor ~= 15")
    local planJson = rumor.ns.buildPlan({rank = "Squire", character = "Rumor", mentor = "Morth", picks = picks, electives = electives})
    local decJson = morth.ns.buildDecision(planJson, nil, {outcome = "Approved", reference = "BL-SQ-P", notes = "Approved.", reviewer = "Morth"})
    assert(rumor.ns.receive(rumor.db, decJson, "Morth", "Rumor", rumor.pe.roster, true) == "decision")
    assert(rumor.db.path and rumor.db.path.picks == true)

    -- Deliver petition to IC; Vigil intentionally does NOT hold Rumor's Path in db.received
    local petJson = rumor.ns.exportPetition(rumor.ns.petition(rumor.db.path, diffMandId, "Evidence code: UDL-SQ1\nCompleted quest"))
    local pkey
    for _, ic in ipairs({morth, vigil, bone}) do
        local k, key = ic.ns.receive(ic.db, petJson, "Rumor", ic.pe.me, ic.pe.roster)
        assert(k == "petition")
        pkey = key
    end

    -- Vigil verifies & authorizes Favor (3 seals)
    openView(vigil, "deeds")
    local idx = 1
    for i, row in ipairs(vigil.pe.petitionRows()) do if row.key == pkey then idx = i; break end end
    vigil.G.lsOpenPage("deeds", function() vigil.pe.deedIndex = idx; vigil.pe.judgmentIndex = 1 end)
    vigil.pe.deedReference:SetText("BL-SQ-V")
    click(findBtn(vigil.pe.views.deeds, "Send judgment"))
    g.deliverAll()
    sealAll(g, {"Morth", "Vigil", "Bone"})
    assert(rumor.db.judgments[diffMandId] and rumor.db.judgments[diffMandId].status == "Verified")

    openView(vigil, "deeds")
    for i, row in ipairs(vigil.pe.petitionRows()) do if row.key == pkey then idx = i; break end end
    vigil.G.lsOpenPage("deeds", function() vigil.pe.deedIndex = idx end)
    vigil.pe.deedReference:SetText("BL-SQ-F")
    click(vigil.pe.views.deeds.credit)
    g.deliverAll()
    sealAll(g, {"Morth", "Vigil", "Bone"})

    -- Rumor must accept the credit and keep pick-15 Favor (15, never legacy 20)
    assert(rumor.db.credits and rumor.db.credits[diffMandId], "Squire must accept 3-seal Mandatory Favor credit even if authorizing Officer lacked the Path")
    assert(rumor.db.credits[diffMandId].favor == 15, "Squire must keep own Path amount (15), got " .. tostring(rumor.db.credits[diffMandId].favor))

    -- Reload check
    local reloaded = cloneSaved(rumor.ns, rumor.db)
    assert(reloaded.credits and reloaded.credits[diffMandId] and reloaded.credits[diffMandId].favor == 15, "credit survives reload")
end)

-- 3. Council Epic Trials stays on offering judgment after Revision required or Rejected
addTest("test_epic_trials_stays_on_offering_after_revision_or_reject", function()
    local g = makeGuild({
        {name = "Morth", rank = "Arch Lich", index = 0},
        {name = "Vigil", rank = "Officer", index = 1},
        {name = "Bone", rank = "Officer", index = 1},
        {name = "Grave", rank = "Knight", index = 2},
        {name = "Rumor", rank = "Squire", index = 3},
    })
    local morth, vigil, bone, grave, rumor = g.clients.Morth, g.clients.Vigil, g.clients.Bone, g.clients.Grave, g.clients.Rumor
    local picks, _, electives = validSelections(rumor.ns, "Squire")
    local firstEpic = rumor.pe.epicIds()[1]
    local planJson = rumor.ns.buildPlan({rank = "Squire", character = "Rumor", mentor = "Grave", epic = firstEpic, picks = picks, electives = electives})
    local decJson = morth.ns.buildDecision(planJson, nil, {outcome = "Approved", reference = "BL-E1", notes = "Approved.", reviewer = "Morth"})
    for _, c in ipairs({morth, vigil, bone, grave, rumor}) do
        c.ns.receive(c.db, planJson, "Rumor", c.pe.me, c.pe.roster)
        c.ns.receive(c.db, decJson, "Morth", c.pe.me, c.pe.roster, true)
    end
    local draftId = rumor.db.path.id
    local custJson = grave.ns.buildEpicCustomization(decJson, {
        mentor = "Grave", questId = firstEpic, reference = "BL-EC1",
        chapters = {"C1", "C2", "C3", "C4", "C5", "C6"},
        benefit = "Guild strength", evidence = "Dated proof",
    })
    for _, ic in ipairs({morth, vigil, bone}) do
        assert(ic.ns.receive(ic.db, custJson, "Grave", ic.pe.me, ic.pe.roster) == "epic")
    end
    local revJson = morth.ns.buildEpicReview(custJson, {outcome = "Approved", reviewer = "Morth", reference = "BL-ER1", notes = "Approved."})
    for _, c in ipairs({morth, vigil, bone, grave, rumor}) do
        assert(c.ns.receive(c.db, revJson, "Morth", c.pe.me, c.pe.roster, true) == "epic")
    end
    local petJson = rumor.ns.buildEpicPetition(revJson, {done = {true, true, true, true, true, true}, evidence = "Offering 1 evidence"})
    for _, ic in ipairs({morth, vigil, bone}) do
        assert(ic.ns.receive(ic.db, petJson, "Rumor", ic.pe.me, ic.pe.roster) == "epic")
    end

    -- IC sends Revision required on offering 1 via views.trials
    openView(morth, "trials")
    morth.G.lsOpenPage("trials", function() morth.pe.trialIndex = 1; morth.pe.trialOutcome = 2 end)
    morth.pe.trialReference:SetText("BL-EJ1")
    morth.pe.trialNotes:SetText("Add witness names.")
    click(findBtn(morth.pe.views.trials, "Send to Squire"))
    g.deliverAll()
    assert(morth.db.epics[draftId].status == "Revision required")

    -- Reopen views.trials: must stay in offering judgment mode ("Judgment: Verified"), NOT "Decision: Approved"
    openView(morth, "trials")
    morth.G.lsOpenPage("trials", function() morth.pe.trialIndex = 1; morth.pe.trialOutcome = 1 end)
    local btnText = morth.pe.views.trials.outcome:GetText()
    assert(btnText == "Judgment: Verified", "After Revision required on offering, views.trials must stay in Judgment mode, got: " .. tostring(btnText))

    -- Even if Arch Lich sends Rejected next, it must judge the offering (not undo approved chapters!)
    morth.pe.trialOutcome = 3
    morth.pe.refresh()
    morth.pe.trialReference:SetText("BL-EJ2")
    morth.pe.trialNotes:SetText("Rejected offering.")
    click(findBtn(morth.pe.views.trials, "Send to Squire"))
    g.deliverAll()
    local e = morth.db.epics[draftId]
    assert(e.status == "Rejected" and e.petition ~= nil and e.judgment ~= nil, "Judgment must stay on offering without wiping petition/judgment")
    assert(morth.ns.chaptersStand(e) == true, "Approved chapters must NOT be undone by offering judgment")
end)

-- 4. Demoted Officer's void seal must not count anywhere (withdraw, sealsLeft, describeSeal, pathSealLine, lsSeals)
addTest("test_demoted_officer_seal_excluded_everywhere", function()
    local rosterStart = {
        {name = "Morth", rank = "Arch Lich", index = 0},
        {name = "Vigil", rank = "Officer", index = 1},
        {name = "Bone", rank = "Officer", index = 1},
        {name = "Ash", rank = "Initiate", index = 4},
    }
    local g = makeGuild(rosterStart)
    local morth, vigil, bone, ash = g.clients.Morth, g.clients.Vigil, g.clients.Bone, g.clients.Ash
    local picks, _, electives = validSelections(ash.ns, "Initiate")
    local planJson = ash.ns.buildPlan({rank = "Initiate", character = "Ash", picks = picks, electives = electives})
    morth.ns.receive(morth.db, planJson, "Ash", "Morth", morth.pe.roster)
    vigil.ns.receive(vigil.db, planJson, "Ash", "Vigil", vigil.pe.roster)
    local decJson = vigil.ns.buildDecision(planJson, nil, {outcome = "Approved", reference = "BL-DEM1", notes = "Approved.", reviewer = "Vigil"})

    -- Vigil proposes (seal 1), Bone seals (seal 2)
    local w1, r1 = vigil.ns.seal(vigil.db, decJson, {Ash = true}, "Vigil", vigil.pe.roster)
    vigil.pe.courier.post(w1, r1, "Decision")
    g.deliverAll()
    local rowsB = bone.ns.pendingSeals(bone.db)
    assert(#rowsB == 1)
    bone.G.sealRow(rowsB[1])
    g.deliverAll()

    -- Demote Bone to Knight before Arch Lich Morth seals
    g.setRoster({
        {name = "Morth", rank = "Arch Lich", index = 0},
        {name = "Vigil", rank = "Officer", index = 1},
        {name = "Bone", rank = "Knight", index = 2},
        {name = "Ash", rank = "Initiate", index = 4},
    })
    local rowsM = morth.ns.pendingSeals(morth.db)
    assert(#rowsM == 1)
    local sealMsg = morth.G.sealRow(rowsM[1])
    g.deliverAll()

    -- Proposal must still need 1 Officer (Bone's seal is void)
    local rowsV = vigil.ns.pendingSeals(vigil.db)
    assert(#rowsV == 1 and not rowsV[1].entry.done, "Proposal must remain open when one Officer was demoted")
    assert(sealMsg:find("Still needs 1 Officer", 1, true), "sealRow message must reflect missing Officer, got: " .. tostring(sealMsg))
    local desc = vigil.ns.describeSeal(rowsV[1].entry, vigil.pe.roster)
    assert(desc:find("Still needs 1 Officer", 1, true), "describeSeal with roster must say Still needs 1 Officer, got: " .. desc)
    local line, cnt = vigil.ns.pathSealLine(vigil.db, "Ash", vigil.pe.roster)
    assert(cnt == 2 and line:find("Officers 1 of 2", 1, true), "pathSealLine must count 1 of 2 Officers, got: " .. tostring(line))

    -- Seals screen must allow proposer Vigil to withdraw, and lsSeals must show 2 of 3 seals + Withdraw proposal
    openView(vigil, "seals")
    local ls = vigil.G.lsSeals("seals")
    assert(ls.rows[1].chip == "2 of 3 seals", "lsSeals chip must show '2 of 3 seals', got: " .. tostring(ls.rows[1].chip))
    assert(ls.rows[1].acts[1][1] == "Withdraw proposal", "lsSeals must offer Withdraw proposal to proposer")
    vigil.G.lsOpenPage("seals", function() vigil.pe.sealIndex = 1 end)
    assert(vigil.pe.views.seals.withdraw:IsShown(), "Withdraw button must be shown when Officer was demoted")
    local wMsg = vigil.G.sealWithdraw(rowsV[1])
    assert(wMsg:find("Withdrawn", 1, true), "sealWithdraw must succeed")
end)

-- 5. Epic judgment arriving before epic-review restores entry.review so Squire can re-offer
addTest("test_epic_judgment_before_review_allows_reoffer", function()
    local g = makeGuild({
        {name = "Morth", rank = "Arch Lich", index = 0},
        {name = "Grave", rank = "Knight", index = 2},
        {name = "Rumor", rank = "Squire", index = 3},
    })
    local morth, grave, rumor = g.clients.Morth, g.clients.Grave, g.clients.Rumor
    local picks, _, electives = validSelections(rumor.ns, "Squire")
    local firstEpic = rumor.pe.epicIds()[1]
    local planJson = rumor.ns.buildPlan({rank = "Squire", character = "Rumor", mentor = "Grave", epic = firstEpic, picks = picks, electives = electives})
    local decJson = morth.ns.buildDecision(planJson, nil, {outcome = "Approved", reference = "BL-E5", notes = "Approved.", reviewer = "Morth"})
    assert(rumor.ns.receive(rumor.db, decJson, "Morth", "Rumor", rumor.pe.roster, true) == "decision")
    local custJson = grave.ns.buildEpicCustomization(decJson, {
        mentor = "Grave", questId = firstEpic, reference = "BL-EC5",
        chapters = {"C1", "C2", "C3", "C4", "C5", "C6"},
        benefit = "Guild strength", evidence = "Dated proof",
    })
    local revJson = morth.ns.buildEpicReview(custJson, {outcome = "Approved", reviewer = "Morth", reference = "BL-ER5", notes = "Approved."})
    local petJson = rumor.ns.buildEpicPetition(revJson, {done = {true, true, true, true, true, true}, evidence = "Offering 1"})
    local judgJson = morth.ns.buildEpicJudgment(petJson, {outcome = "Revision required", reviewer = "Morth", reference = "BL-EJ5", notes = "Add proof."})

    -- Deliver ONLY epic-judgment through ns.receive (no prior epic-review on Rumor)
    local k, draftId = rumor.ns.receive(rumor.db, judgJson, "Morth", "Rumor", rumor.pe.roster)
    assert(k == "epic", "ns.receive accepts standalone epic-judgment")
    assert(rumor.db.epics[draftId].review ~= nil, "receiveEpic must restore entry.review from embedded packet.review")

    -- Squire marks 6 chapters and sends re-offering through UI
    rumor.db.epicDone = {true, true, true, true, true, true}
    openView(rumor, "epic")
    rumor.pe.epicEditor:SetText("Offering 2 with added proof.")
    click(rumor.pe.views.epic.offer)
    assert((rumor.pe.status:GetText() or ""):find("Final offering sent", 1, true),
        "Squire re-offering must succeed, got: " .. tostring(rumor.pe.status:GetText()))

    -- Also verify old 0.285/0.287 save (entry.judgment present, entry.review nil) can still re-offer via Panel.lua:6524
    rumor.db.epics[draftId] = {character = "Rumor", mentor = "Grave", questId = firstEpic, status = "Revision required", judgment = judgJson}
    local reloaded = cloneSaved(rumor.ns, rumor.db)
    rumor.pe.db.epics = reloaded.epics
    openView(rumor, "epic")
    rumor.pe.epicEditor:SetText("Offering 3 after reload of older save.")
    click(rumor.pe.views.epic.offer)
    assert((rumor.pe.status:GetText() or ""):find("Final offering sent", 1, true),
        "Old save with judgment but nil review must still re-offer, got: " .. tostring(rumor.pe.status:GetText()))
end)

-- 6. Empty Deed evidence does not get evidence code appended by G.withCode
addTest("test_empty_evidence_code_not_appended", function()
    local g = makeGuild({
        {name = "Morth", rank = "Arch Lich", index = 0},
        {name = "Ash", rank = "Initiate", index = 4},
    })
    local morth, ash = g.clients.Morth, g.clients.Ash
    local picks, _, electives = validSelections(ash.ns, "Initiate")
    local planJson = ash.ns.buildPlan({rank = "Initiate", character = "Ash", picks = picks, electives = electives})
    local decJson = morth.ns.buildDecision(planJson, nil, {outcome = "Approved", reference = "BL-EV1", notes = "Approved.", reviewer = "Morth"})
    assert(ash.ns.receive(ash.db, decJson, "Morth", "Ash", ash.pe.roster, true) == "decision")
    local mandIdx
    for i, qid in ipairs(ash.db.path.quests) do
        local q = ash.ns.catalog[qid]
        if q and q.category == "Mandatory" and not q.finalStep then mandIdx = i; break end
    end
    ash.pe.selected = mandIdx
    openView(ash, "evidence")
    local emptyRes = ash.G.withCode("   \n  ")
    assert(not emptyRes:find("Evidence code:", 1, true), "G.withCode must not append code to whitespace-only text, got: " .. tostring(emptyRes))
    local nonEmptyRes = ash.G.withCode("Completed the deed.")
    assert(nonEmptyRes:find("Evidence code: UDL%-"), "G.withCode must still append code to non-empty text")
    -- End-to-end click on empty evidence must be rejected
    ash.pe.evidenceInput:SetText("   ")
    click(ash.G.sendButton)
    assert(not (ash.db.sentPetitions and ash.db.sentPetitions[ash.db.path.quests[mandIdx]]), "Blank evidence must not send a petition")
end)

-- 7. views.trials clears trialReference on send and isolates drafts per Squire
addTest("test_epic_trials_clears_reference_and_protects_drafts", function()
    local g = makeGuild({
        {name = "Morth", rank = "Arch Lich", index = 0},
        {name = "Vigil", rank = "Officer", index = 1},
        {name = "Bone", rank = "Officer", index = 1},
        {name = "Grave", rank = "Knight", index = 2},
        {name = "Lira", rank = "Squire", index = 3},
        {name = "Rumor", rank = "Squire", index = 3},
    })
    local morth, grave, lira, rumor = g.clients.Morth, g.clients.Grave, g.clients.Lira, g.clients.Rumor
    local function setupEpic(sq, ref)
        local picks, _, electives = validSelections(sq.ns, "Squire")
        local ep = sq.pe.epicIds()[1]
        local pj = sq.ns.buildPlan({rank = "Squire", character = sq.pe.me, mentor = "Grave", epic = ep, picks = picks, electives = electives})
        local dj = morth.ns.buildDecision(pj, nil, {outcome = "Approved", reference = ref, notes = "Approved.", reviewer = "Morth"})
        morth.ns.receive(morth.db, pj, sq.pe.me, "Morth", morth.pe.roster)
        morth.ns.receive(morth.db, dj, "Morth", "Morth", morth.pe.roster, true)
        local cj = grave.ns.buildEpicCustomization(dj, {mentor = "Grave", questId = ep, reference = ref .. "-C",
            chapters = {"C1", "C2", "C3", "C4", "C5", "C6"}, benefit = "B", evidence = "E"})
        assert(morth.ns.receive(morth.db, cj, "Grave", "Morth", morth.pe.roster) == "epic")
        return sq.ns.decode(pj).draftId
    end
    local liraId = setupEpic(lira, "BL-L")
    local rumorId = setupEpic(rumor, "BL-R")

    openView(morth, "trials")
    local liraIdx, rumorIdx = 1, 2
    for i, r in ipairs(morth.pe.trialRows()) do
        if r.draftId == liraId then liraIdx = i elseif r.draftId == rumorId then rumorIdx = i end
    end
    morth.G.lsOpenPage("trials", function() morth.pe.trialIndex = liraIdx; morth.pe.trialOutcome = 2 end)
    morth.pe.trialReference:SetText("BL-LIRA-REF")
    morth.pe.trialNotes:SetText("Fix chapter 2 for Lira.")
    -- Switching to Rumor must clear Lira's reference and notes (draft isolation)
    morth.pe.trialIndex = rumorIdx
    morth.pe.refresh()
    assert(morth.pe.trialReference:GetText() == "", "Switching trial row must isolate trialReference, got: " .. morth.pe.trialReference:GetText())
    assert(morth.pe.trialNotes:GetText() == "", "Switching trial row must isolate trialNotes, got: " .. morth.pe.trialNotes:GetText())

    -- Switching back to Lira restores Lira's draft; sending clears BOTH trialNotes and trialReference
    morth.pe.trialIndex = liraIdx
    morth.pe.refresh()
    morth.pe.trialReference:SetText("BL-LIRA-REF")
    morth.pe.trialNotes:SetText("Fix chapter 2 for Lira.")
    click(findBtn(morth.pe.views.trials, "Send to Squire"))
    assert(morth.pe.trialReference:GetText() == "", "Send to Squire must clear trialReference, got: " .. morth.pe.trialReference:GetText())
    assert(morth.pe.trialNotes:GetText() == "", "Send to Squire must clear trialNotes")
end)

-- 8. Leftover db.path after promotion to Knight/IC or demotion to Recruit hides Path cards
addTest("test_leftover_path_hidden_for_promoted_or_demoted_rank", function()
    local g = makeGuild({
        {name = "Morth", rank = "Arch Lich", index = 0},
        {name = "Rumor", rank = "Squire", index = 3},
        {name = "Ash", rank = "Initiate", index = 4},
    })
    local morth, rumor, ash = g.clients.Morth, g.clients.Rumor, g.clients.Ash
    local sPicks, _, sElec = validSelections(rumor.ns, "Squire")
    local sPlan = rumor.ns.buildPlan({rank = "Squire", character = "Rumor", mentor = "Morth", picks = sPicks, electives = sElec})
    local sDec = morth.ns.buildDecision(sPlan, nil, {outcome = "Approved", reference = "BL-S", notes = "Approved.", reviewer = "Morth"})
    assert(rumor.ns.receive(rumor.db, sDec, "Morth", "Rumor", rumor.pe.roster, true) == "decision")
    assert(rumor.db.path ~= nil)

    local iPicks, _, iElec = validSelections(ash.ns, "Initiate")
    local iPlan = ash.ns.buildPlan({rank = "Initiate", character = "Ash", picks = iPicks, electives = iElec})
    local iDec = morth.ns.buildDecision(iPlan, nil, {outcome = "Approved", reference = "BL-I", notes = "Approved.", reviewer = "Morth"})
    assert(ash.ns.receive(ash.db, iDec, "Morth", "Ash", ash.pe.roster, true) == "decision")
    ash.db.udlRank, ash.db.rankMet = "Initiate", "Initiate"

    -- Normal case: Squire and Initiate see their Path cards
    rumor.pe.refresh(); ash.pe.refresh()
    assert(rumor.pe.cards.path:IsShown() and ash.pe.cards.path:IsShown(), "Active Squire and Initiate must see Path cards")

    -- Promote Rumor to Knight and demote Ash to Recruit in roster (leaving leftover db.path)
    g.setRoster({
        {name = "Morth", rank = "Arch Lich", index = 0},
        {name = "Rumor", rank = "Knight", index = 2},
        {name = "Ash", rank = "Recruit", index = 5},
    })
    rumor.pe.refresh(); ash.pe.refresh()
    for _, key in ipairs({"path", "quests", "evidence", "judgments", "favor", "readiness"}) do
        assert(not rumor.pe.cards[key]:IsShown(), "Promoted Knight with leftover db.path must not see card: " .. key)
        assert(not ash.pe.cards[key]:IsShown(), "Demoted Recruit with leftover db.path must not see card: " .. key)
    end
end)

-- 9. Death Review refuses a Mentor below Knight with one plain line
addTest("test_death_review_rejects_mentor_below_knight", function()
    local g = makeGuild({
        {name = "Morth", rank = "Knight", index = 2},
        {name = "Rumor", rank = "Squire", index = 3},
        {name = "Ash", rank = "Initiate", index = 4},
    })
    local morth, rumor, ash = g.clients.Morth, g.clients.Rumor, g.clients.Ash
    -- Ash has a PvP death and a Mentor who is currently a Squire (demoted or below Knight)
    ash.db.mentor = "Rumor"
    ash.ns.warRecord(ash.db).deaths = {{at = g.now() - 60, killer = "Foe", class = "Rogue", zone = "Hillsbrad", level = 60, pvp = true}}
    openView(ash, "reviews")
    ash.G.rvReviewer:SetText("Rumor")
    ash.G.rvQuestion:SetText("How could I live?")
    click(findBtn(ash.pe.views.reviews, "Ask for review"))
    local st = ash.pe.status:GetText() or ""
    assert(st:find("Only Knights and Inner Council", 1, true), "Sender must reject Squire Mentor with plain reason, got: " .. st)
    assert(next(ash.ns.reviews(ash.db).mine) == nil, "No review request may be saved or sent to a Squire")

    -- Receiver side through ns.receive must also reject when receiver is below Knight
    local askJson = ash.ns.buildReviewAsk("Ash", "Rumor", ash.ns.warRecord(ash.db).deaths[1], "How could I live?", g.now())
    local kBad, whyBad = rumor.ns.receive(rumor.db, askJson, "Ash", "Rumor", rumor.pe.roster)
    assert(kBad == nil and tostring(whyBad):find("only Knights and Inner Council", 1, true), "Receiver below Knight must reject review-ask")

    -- Normal case: asking Knight Morth succeeds and delivers via ns.receive
    ash.G.rvReviewer:SetText("Morth")
    ash.G.rvQuestion:SetText("How could I live?")
    click(findBtn(ash.pe.views.reviews, "Ask for review"))
    g.deliverAll()
    assert(next(morth.ns.reviews(morth.db).inbox) ~= nil, "Knight Morth must receive valid Death Review ask")
end)

-- 10. Self-leader Inner Council member does not queue Courier whispers to themselves
addTest("test_self_leader_council_skips_self_whisper", function()
    local g = makeGuild({
        {name = "Morth", rank = "Arch Lich", index = 0},
        {name = "Vigil", rank = "Officer", index = 1},
        {name = "Rumor", rank = "Squire", index = 3},
    })
    local morth, rumor = g.clients.Morth, g.clients.Rumor
    local opPrep = morth.ns.buildOperation({campaign = "The Long Shadow", leader = "Morth", start = "2026-12-01", ["end"] = "2026-12-31", objectives = "Hold", reviewer = "Morth", reference = "BL-OP"})
    local opJson = morth.ns.advanceOperation(opPrep, {reviewer = "Morth", reference = "BL-OP2"})
    assert(morth.ns.receive(morth.db, opJson, "Morth", "Morth", morth.pe.roster, true) == "campaign")
    assert(rumor.ns.receive(rumor.db, opJson, "Morth", "Rumor", rumor.pe.roster, true) == "campaign")

    -- Assign quest as self-leader Morth
    openView(morth, "operations")
    morth.G.lsOpenPage("operations", function() morth.pe.opIndex = 1 end)
    morth.pe.UDLBlackLedgerOpMember:SetText("Rumor")
    morth.pe.UDLBlackLedgerOpReference:SetText("BL-ASG")
    click(morth.pe.views.operations.assign)
    if morth.G.undoSettle then morth.G.undoSettle() end
    for _, item in pairs(morth.db.outbox or {}) do
        for dest in pairs(item.to or {}) do
            assert(not morth.ns.sameName(dest, "Morth"), "Campaign assign must not queue whisper to self: " .. tostring(dest))
        end
    end
    g.deliverAll()

    -- Rumor submits campaign petition; self-leader Morth sends Revision required
    local _, deed = next(rumor.db.campaignDeeds)
    local cpJson = rumor.ns.buildCampaignPetition(deed.assignment, {evidence = "Scouted all three matches."})
    assert(morth.ns.receive(morth.db, cpJson, "Rumor", "Morth", morth.pe.roster) == "campaign-petition")
    openView(morth, "cdeeds")
    morth.G.lsOpenPage("cdeeds", function() morth.pe.cdeedIndex = 1; morth.pe.cdeedOutcome = 2 end)
    morth.pe.UDLBlackLedgerCDeedReference:SetText("BL-CJ1")
    morth.pe.UDLBlackLedgerCDeedNotes:SetText("Add scoreboard.")
    click(findBtn(morth.pe.views.cdeeds, "Send campaign judgment"))
    if morth.G.undoSettle then morth.G.undoSettle() end
    for _, item in pairs(morth.db.outbox or {}) do
        for dest in pairs(item.to or {}) do
            assert(not morth.ns.sameName(dest, "Morth"), "Campaign judgment must not queue whisper to self: " .. tostring(dest))
        end
    end
end)

-- 11. Third seal of a Favor credit arriving before its deed is accepted (A:), not refused (R:)
addTest("test_held_third_seal_acknowledged_not_refused", function()
    local g = makeGuild({
        {name = "Morth", rank = "Arch Lich", index = 0},
        {name = "Vigil", rank = "Officer", index = 1},
        {name = "Bone", rank = "Officer", index = 1},
        {name = "Ash", rank = "Initiate", index = 4},
    })
    local morth, vigil, bone, ash = g.clients.Morth, g.clients.Vigil, g.clients.Bone, g.clients.Ash
    local picks, _, electives = validSelections(ash.ns, "Initiate")
    local planJson = ash.ns.buildPlan({rank = "Initiate", character = "Ash", picks = picks, electives = electives})
    local decJson = morth.ns.buildDecision(planJson, nil, {outcome = "Approved", reference = "BL-H1", notes = "Approved.", reviewer = "Morth"})
    assert(ash.ns.receive(ash.db, decJson, "Morth", "Ash", ash.pe.roster, true) == "decision")
    local mandId = picks[1]
    local petJson = ash.ns.exportPetition(ash.ns.petition(ash.db.path, mandId, "Evidence code: UDL-HOLD1\nDone"))
    local judgJson = morth.ns.buildJudgment(petJson, {outcome = "Verified", reference = "BL-HV1", notes = "Verified.", reviewer = "Morth", picks = true})
    local credJson = morth.ns.buildCredit(judgJson, {reference = "BL-HF1", reviewer = "Morth", picks = true})

    -- Send all 3 seals of the Favor credit to Ash BEFORE the Verified judgment arrives
    local wrap = morth.ns.buildSeal(credJson, {Ash = true})
    local id1 = morth.pe.courier.post(wrap, {Ash = true}, "Sealed record")
    local id2 = vigil.pe.courier.post(wrap, {Ash = true}, "Sealed record")
    local id3 = bone.pe.courier.post(wrap, {Ash = true}, "Sealed record")
    g.deliverAll()

    -- None of the three senders may see a refusal (R:) in their outbox!
    local s1 = morth.db.outbox[id1] and morth.db.outbox[id1].to.Ash
    local s2 = vigil.db.outbox[id2] and vigil.db.outbox[id2].to.Ash
    local s3 = bone.db.outbox[id3] and bone.db.outbox[id3].to.Ash
    assert(s1 and s1.done and not s1.refused, "Morth seal must be acknowledged, not refused: " .. tostring(s1 and s1.refused))
    assert(s2 and s2.done and not s2.refused, "Vigil seal must be acknowledged, not refused: " .. tostring(s2 and s2.refused))
    assert(s3 and s3.done and not s3.refused, "Bone seal must be acknowledged, not refused: " .. tostring(s3 and s3.refused))

    -- Reload Ash while credit is held, then deliver the Verified judgment seals -> credit lands automatically!
    local reloaded = cloneSaved(ash.ns, ash.db)
    ash.pe.db.seals = reloaded.seals
    local wrapJ = morth.ns.buildSeal(judgJson, {Ash = true})
    morth.pe.courier.post(wrapJ, {Ash = true}, "Sealed record")
    vigil.pe.courier.post(wrapJ, {Ash = true}, "Sealed record")
    bone.pe.courier.post(wrapJ, {Ash = true}, "Sealed record")
    g.deliverAll()
    assert(ash.db.credits and ash.db.credits[mandId] and ash.db.credits[mandId].favor == 10,
        "Held credit must apply automatically after reload once Verified judgment lands")
end)

local only = arg and arg[1]
local passed, failed = 0, 0
for _, t in ipairs(tests) do
    if not only or only == t.name then
        local ok, err = pcall(t.fn)
        if ok then
            passed = passed + 1
            io.write("[PASS] " .. t.name .. "\n")
        else
            failed = failed + 1
            io.write("[FAIL] " .. t.name .. " -> " .. tostring(err) .. "\n")
        end
    end
end
io.write(string.format("\nSummary: %d passed, %d failed\n", passed, failed))
if failed > 0 then os.exit(1) end
end)

_run_section("path", function()
-- Targeted regression checks for Path evidence, rank guards, ready check, and Oath links.
-- Runnable from copy-4de54dc6 (must fail before fixes) or helper clone repo (must pass after fixes).
-- Synthetic data only.

local h = assert(io.open("tests/addon/panel.lua", "rb"), "run from repository root")
local source = h:read("*a"):gsub("\r\n", "\n")
h:close()
local cut = assert(source:find("local vigil, morth, rumor = newClient", 1, true), "cannot locate newClient cut point")
local newClient = assert(loadstring(source:sub(1, cut - 1) .. "return newClient"))()

local passed, failed = 0, 0
local errors = {}

local function check(cond, msg)
    if not cond then error(msg or "assertion failed", 2) end
end

local function runTest(name, fn)
    local ok, err = pcall(fn)
    if ok then
        passed = passed + 1
        io.write(string.format("[PASS] %s\n", name))
    else
        failed = failed + 1
        errors[#errors + 1] = name .. ": " .. tostring(err)
        io.write(string.format("[FAIL] %s -> %s\n", name, tostring(err)))
    end
end

local function pick15SquirePath(ns, who)
    local picks, chosen = {}, {}
    local byBranch = {0, 0, 0}
    local legacy = 0
    for _, id in ipairs(ns.pickable("Squire")) do
        local q = ns.catalog[id]
        local b = ns.branchOf(q.activity)
        if q.activity == "Legacy" and legacy < ns.PICK_RULES.Squire.legacy and byBranch[b] < 5 then
            picks[id] = true
            legacy = legacy + 1
            byBranch[b] = byBranch[b] + 1
        end
    end
    for _, id in ipairs(ns.pickable("Squire")) do
        local n = 0
        for _ in pairs(picks) do n = n + 1 end
        if n >= ns.PICK_RULES.Squire.picks then break end
        if not picks[id] then
            local q = ns.catalog[id]
            local b = ns.branchOf(q.activity)
            if byBranch[b] < 5 then
                picks[id] = true
                byBranch[b] = byBranch[b] + 1
            end
        end
    end
    local oathFavor = 0
    local targetOath = ns.pathTarget("Squire", true).oath
    local electives = {}
    for _, id in ipairs(ns.questsFor("Squire", "Elective")) do
        local q = ns.catalog[id]
        if q and not q.retired then electives[#electives + 1] = id end
    end
    table.sort(electives, function(a, b)
        local qa, qb = ns.catalog[a], ns.catalog[b]
        if qa.favor ~= qb.favor then return qa.favor < qb.favor end
        return a < b
    end)
    for _, id in ipairs(electives) do
        local q = ns.catalog[id]
        if oathFavor < targetOath and not chosen[id] and ns.treeCanAdd("Squire", id, chosen) then
            chosen[id] = true
            oathFavor = oathFavor + q.favor
        end
    end
    return picks, chosen
end

local function makeGuildRoster(whoRank)
    return {
        Vigil = {rank = whoRank or "Squire", level = 60, class = "Priest", classFile = "PRIEST", online = true, full = "Vigil-Forever"},
        Rumor = {rank = "Inner Council", seat = "Arch Lich", level = 60, class = "Warlock", classFile = "WARLOCK", online = true, full = "Rumor-Forever"},
        Morth = {rank = "Inner Council", seat = "Officer", level = 60, class = "Warrior", classFile = "WARRIOR", online = true, full = "Morth-Forever"},
        Bone = {rank = "Inner Council", seat = "Officer", level = 60, class = "Rogue", classFile = "ROGUE", online = true, full = "Bone-Forever"},
        Grave = {rank = "Knight", level = 60, class = "Mage", classFile = "MAGE", online = true, full = "Grave-Forever"},
    }
end

local function installApprovedPath(c, rank, picksFlag)
    local ns, db, penv = c.ns, c.ns.panelEnv.db, c.ns.panelEnv
    local r = makeGuildRoster(rank)
    penv.roster = r
    local picks, chosen = pick15SquirePath(ns, "Vigil")
    local quests, mandatory = {}, {}
    if picksFlag then
        for id in pairs(picks) do
            quests[#quests + 1] = id
            mandatory[#mandatory + 1] = id
        end
        for id in pairs(chosen) do quests[#quests + 1] = id end
        table.sort(quests)
        table.sort(mandatory)
    else
        for _, id in ipairs(ns.questsFor(rank, "Mandatory")) do
            local q = ns.catalog[id]
            if q and not q.retired then quests[#quests + 1] = id end
        end
        for id in pairs(chosen) do quests[#quests + 1] = id end
    end
    local draftId = "bl-check-" .. rank .. "-" .. (picksFlag and "p15" or "fixed")
    db.path = {
        id = draftId,
        character = "Vigil",
        rank = rank,
        mentor = rank == "Squire" and "Grave" or nil,
        picks = picksFlag and true or nil,
        mandatory = picksFlag and mandatory or nil,
        quests = quests,
        storedAt = c.env.time() - 3600,
    }
    return quests, r
end

-- Check 1: Empty or tag-only deed evidence must not send a blank petition containing only the evidence code.
runTest("empty_deed_evidence_blocked_even_with_code", function()
    local c = newClient("Vigil")
    local ns, db, G, penv = c.ns, c.ns.panelEnv.db, c.ns.panel, c.ns.panelEnv
    local quests = installApprovedPath(c, "Squire", true)
    local qid = quests[1]
    penv.selected = 1
    penv.refresh()
    db.evidenceCodes = {[db.path.id .. "/" .. qid] = "UDL-CHECK1"}

    -- Blank input must fail sendEvidence and not queue any deed petition
    penv.evidenceInput:SetText("   ")
    local okBlank, errBlank = pcall(G.sendEvidence)
    check(not okBlank, "blank evidenceInput must fail sendEvidence even when evidence code exists")
    check(tostring(errBlank):find("Describe your proof first", 1, true) ~= nil,
        "expected plain proof prompt, got: " .. tostring(errBlank))
    check(not (db.sentPetitions and db.sentPetitions[qid]), "blank evidence must not record sentPetitions")

    -- Tag-only input must also fail
    penv.evidenceInput:SetText("[BL-LOG fake] 2026-01-01 00:00 - typed")
    local okTag = pcall(G.sendEvidence)
    check(not okTag, "tag-only evidenceInput must fail sendEvidence")

    -- Valid evidence still sends with code and delivers cleanly through ns.receive on Council
    penv.evidenceInput:SetText("Cleared the dungeon with guildmates on Friday evening.")
    local okGood, msgGood = pcall(G.sendEvidence)
    check(okGood and type(msgGood) == "string", "valid evidence must send: " .. tostring(msgGood))
    local petJson = penv.petitionOutput:GetText()
    check(petJson:find("UDL-CHECK1", 1, true) ~= nil, "valid evidence must keep evidence code, got: " .. tostring(petJson))

    local council = newClient("Rumor")
    local cns, cdb, cpenv = council.ns, council.ns.panelEnv.db, council.ns.panelEnv
    cpenv.roster = makeGuildRoster("Squire")
    local kind, key = cns.receive(cdb, petJson, "Vigil", "Rumor", cpenv.roster)
    check(kind == "petition" and key ~= nil, "peer Council ns.receive must accept valid petition, got " .. tostring(kind) .. " " .. tostring(key))

    -- Reload preserves sent petition cleanly
    local reloaded = ns.mendSaved(ns.copyTable(db))
    check(reloaded.sentPetitions and reloaded.sentPetitions[qid] ~= nil, "sentPetitions survives reload")
end)

-- Check 2: Leftover db.path after promotion to Knight/Inner Council or demotion to Recruit must block sendEvidence and hide My Path tracker.
runTest("leftover_path_after_rank_change_blocked_and_tracker_hidden", function()
    local c = newClient("Vigil")
    local ns, db, G, penv = c.ns, c.ns.panelEnv.db, c.ns.panel, c.ns.panelEnv
    installApprovedPath(c, "Squire", true)
    db.ui.trackers = db.ui.trackers or {}
    db.ui.trackers.path = {shown = true}
    G.drawTracker("path")
    check(G.trackerFrames.path and G.trackerFrames.path:IsShown(), "Squire with approved Path sees My Path tracker")

    -- Promote Vigil to Knight while db.path remains saved (also test saved shape after reload/mendSaved)
    penv.roster = makeGuildRoster("Knight")
    db = ns.mendSaved(ns.copyTable(db))
    penv.db = db
    G.drawTracker("path")
    check(not (G.trackerFrames.path and G.trackerFrames.path:IsShown()),
        "My Path tracker must hide after promotion to Knight with leftover db.path")

    penv.selected = 1
    penv.evidenceInput:SetText("Trying to send old Squire evidence after Knight promotion.")
    local okKnight, errKnight = pcall(G.sendEvidence)
    check(not okKnight, "Knight with leftover db.path must not be able to sendEvidence")
    check(tostring(errKnight):find("walk no Path", 1, true) ~= nil, "expected Knight refusal, got: " .. tostring(errKnight))
    check(G.evidenceMain() == nil, "evidenceMain must return nil for Knight with leftover db.path")

    -- Also verify Inner Council and demoted Recruit
    penv.roster = makeGuildRoster("Inner Council")
    G.drawTracker("path")
    check(not (G.trackerFrames.path and G.trackerFrames.path:IsShown()), "My Path tracker must hide for Inner Council")
    check(not pcall(G.sendEvidence), "Inner Council with leftover db.path must not sendEvidence")

    penv.roster = makeGuildRoster("Recruit")
    G.drawTracker("path")
    check(not (G.trackerFrames.path and G.trackerFrames.path:IsShown()), "My Path tracker must hide for demoted Recruit")
    check(not pcall(G.sendEvidence), "demoted Recruit with leftover db.path must not sendEvidence")
end)

-- Check 3: ns.readyCheck must reject invalid Bone Tree choices and self-mentor names while keeping line count invariants.
runTest("ready_check_enforces_tree_validity_and_rejects_self_mentor", function()
    local c = newClient("Vigil")
    local ns, db, G, penv = c.ns, c.ns.panelEnv.db, c.ns.panel, c.ns.panelEnv
    penv.roster = makeGuildRoster("Squire")
    local picks, validChosen = pick15SquirePath(ns, "Vigil")

    -- Baseline line-count invariants (empty choices -> 5 lines Squire, 4 lines Initiate)
    local emptySq, rEmptySq = ns.readyCheck("Squire", {}, {}, "")
    check(#emptySq == 5 and not rEmptySq and emptySq[5][1] == "A Knight Mentor named", "Squire empty readyCheck keeps 5 lines")
    local emptyIn, rEmptyIn = ns.readyCheck("Initiate", {}, {}, "")
    check(#emptyIn == 4 and not rEmptyIn, "Initiate empty readyCheck keeps 4 lines")

    -- Valid tree + real Mentor -> ready
    local _, okValid = ns.readyCheck("Squire", picks, validChosen, "Grave", "Vigil")
    check(okValid == true, "valid picks, valid tree, and non-self Mentor must be ready")

    -- Invalid Bone Tree: pick one locked high-row Oath in branch 1 with 0 lower-row Oaths in branch 1,
    -- then reach target Oath Favor using Oaths from other branches so Favor >= needOath while treeValid is false.
    local badChosen, badFavor, lockedBranch = {}, 0, nil
    local needOath = ns.pathTarget("Squire", true).oath
    for _, id in ipairs(ns.questsFor("Squire", "Elective")) do
        local q = ns.catalog[id]
        if q and not q.retired then
            local b = ns.branchOf(q.activity)
            local rows = ns.treeRows("Squire", b)
            if rows and #rows >= 2 and q.favor > rows[1] then
                badChosen[id] = true
                badFavor = badFavor + q.favor
                lockedBranch = b
                break
            end
        end
    end
    for _, id in ipairs(ns.questsFor("Squire", "Elective")) do
        local q = ns.catalog[id]
        if badFavor < needOath and q and not q.retired and not badChosen[id] and ns.branchOf(q.activity) ~= lockedBranch then
            badChosen[id] = true
            badFavor = badFavor + q.favor
        end
    end
    check(lockedBranch ~= nil and badFavor >= needOath and not ns.treeValid("Squire", badChosen),
        "fixture must have enough Favor (" .. tostring(badFavor) .. "/" .. tostring(needOath) .. ") but invalid tree")
    local treeLines, okBadTree = ns.readyCheck("Squire", picks, badChosen, "Grave", "Vigil")
    check(okBadTree == false, "readyCheck must return ready=false when ns.treeValid is false")
    check(#treeLines <= 6, "readyCheck lines must stay within 6 mark slots, got " .. #treeLines)

    -- Self-mentor must be rejected when character is supplied (and via planPageDraw)
    local selfLines, okSelf = ns.readyCheck("Squire", picks, validChosen, "Vigil", "Vigil")
    check(okSelf == false and selfLines[5][2] == false, "readyCheck must reject self-mentor name")

    -- Verify UI planPageDraw wires `me` into readyCheck and hides ready button on self-mentor
    penv.planRank = "Squire"
    db.planPicks = {}
    for id in pairs(picks) do db.planPicks[id] = true end
    db.planChoices = {}
    for id in pairs(validChosen) do db.planChoices[id] = true end
    penv.mentorInput:SetText("Vigil")
    G.planPageMode = "ready"
    G.planPageDraw()
    check(G.planPage and G.planPage.ready == false, "planPageDraw must report ready=false when Mentor is self")
    check(G.planNextStep("Squire", false):find("other than yourself", 1, true) ~= nil,
        "planNextStep must guide away from self-mentor, got: " .. tostring(G.planNextStep("Squire", false)))
end)

-- Check 4: G.linkClick reports planned-Path Mandatory Favor on pick-15 / no-Path, and preserves legacy Favor on old 0.285.0 fixed Paths.
runTest("link_click_uses_planned_mandatory_favor_and_keeps_legacy_fixed_path", function()
    local c = newClient("Vigil")
    local ns, db, G, penv = c.ns, c.ns.panelEnv.db, c.ns.panel, c.ns.panelEnv
    penv.roster = makeGuildRoster("Squire")
    ns.setFeature(db.ui, "chatlinks", true)

    -- Find a Mandatory Squire quest whose catalog favor differs from pick-15 favor
    local sampleId, sampleQ
    for _, id in ipairs(ns.pickable("Squire")) do
        local q = ns.catalog[id]
        if q and q.favor ~= ns.questFavor(id, true) then
            sampleId, sampleQ = id, q
            break
        end
    end
    check(sampleId ~= nil, "expected a Mandatory quest whose pick-15 favor differs from legacy catalog favor")
    local pickFav = ns.questFavor(sampleId, true)
    local link = "addon:UDLBlackLedger:Oath:" .. sampleId

    -- Case A: no Path yet (planning pick-15) -> must show pick-15 Favor
    db.path = nil
    local msgNone = G.linkClick(link)
    check(msgNone and msgNone:find(tostring(pickFav) .. " Favor", 1, true) ~= nil,
        "linkClick with no Path must show pick-15 Favor (" .. tostring(pickFav) .. "), got: " .. tostring(msgNone))

    -- Case B: approved pick-15 Path -> must show pick-15 Favor
    installApprovedPath(c, "Squire", true)
    local msgP15 = G.linkClick(link)
    check(msgP15 and msgP15:find(tostring(pickFav) .. " Favor", 1, true) ~= nil,
        "linkClick on pick-15 Path must show pick-15 Favor (" .. tostring(pickFav) .. "), got: " .. tostring(msgP15))

    -- Case C: old 0.285.0 fixed Path (picks == nil) -> must preserve legacy catalog Favor
    installApprovedPath(c, "Squire", false)
    db = ns.mendSaved(ns.copyTable(db))
    penv.db = db
    local msgFixed = G.linkClick(link)
    check(msgFixed and msgFixed:find(tostring(sampleQ.favor) .. " Favor", 1, true) ~= nil,
        "linkClick on old fixed Path must preserve legacy Favor (" .. tostring(sampleQ.favor) .. "), got: " .. tostring(msgFixed))
end)

io.write(string.format("\n=== check.lua: %d passed, %d failed ===\n", passed, failed))
if failed > 0 then os.exit(1) end
end)

_run_section("recovery", function()
-- verification script ()
-- Runnable from any Black Ledger repository root via:
--   Set-Location <repo-root>; C:\Lua51\lua5.1.exe <path-to-check.lua>
-- Strictly ASCII. Routes arriving records through ns.receive.

local h = assert(io.open("tests/addon/panel.lua", "rb"), "run from a Black Ledger repo root")
local source = h:read("*a"):gsub("\r\n", "\n")
h:close()
local cut = assert(source:find("local vigil, morth, rumor = newClient", 1, true), "cannot locate newClient")
local newClient = assert(loadstring(source:sub(1, cut - 1) .. "return newClient"))()

local NOW = 1765400000 -- matches simulated clock in tests/addon/panel.lua

local BASE_SPECS = {
    Grave  = {rank = "Inner Council", seat = "Arch Lich", level = 60, class = "Warlock", online = true},
    Rumor  = {rank = "Inner Council", seat = "Officer",   level = 60, class = "Priest",  online = true},
    Hollow = {rank = "Inner Council", seat = "Officer",   level = 60, class = "Rogue",   online = true},
    Morth  = {rank = "Knight",        seat = nil,         level = 60, class = "Warrior", online = true},
    Vigil  = {rank = "Squire",        seat = nil,         level = 60, class = "Hunter",  online = true},
    Bone   = {rank = "Initiate",      seat = nil,         level = 45, class = "Shaman",  online = true},
    Ash    = {rank = "Initiate",      seat = nil,         level = 30, class = "Druid",   online = true},
}
local NAMES = {"Grave", "Rumor", "Hollow", "Morth", "Vigil", "Bone", "Ash"}
local CLIENTS = {}
for _, name in ipairs(NAMES) do CLIENTS[name] = newClient(name) end

local function makeRoster()
    local out = {}
    for rn, rm in pairs(BASE_SPECS) do
        out[rn] = {
            rank = rm.rank, seat = rm.seat, level = rm.level,
            class = rm.class, classFile = rm.class:upper(), online = rm.online,
            zone = "Undercity", note = "", officerNote = "",
            rankName = rm.seat or rm.rank, display = rn, full = rn .. "-Forever",
        }
    end
    return out
end

local function resetAll()
    for _, name in ipairs(NAMES) do
        local c = CLIENTS[name]
        local db = c.ns.panelEnv.db
        local ui = db.ui
        for k in pairs(db) do if k ~= "ui" then db[k] = nil end end
        db.ui = ui or {}
        c.ns.mendSaved(db)
        local r = c.ns.panelEnv.roster
        for k in pairs(r) do r[k] = nil end
        for rn, rm in pairs(makeRoster()) do r[rn] = rm end
    end
    return CLIENTS
end

local function cloneSaved(ns, db)
    local packed = ns.packRecords(db)
    local copy = ns.unpackRecords(packed)
    local mended = ns.mendSaved(copy)
    return mended
end

local function buildValidPlan(ns, character, rank, mentor, now)
    local r = ns.PICK_RULES[rank]
    local pool = ns.pickable(rank)
    local picked, picks, branches, legacy = {}, {}, {0, 0, 0}, 0
    local function addPick(id)
        if picked[id] then return end
        picked[id] = true
        picks[#picks + 1] = id
        local q = ns.catalog[id]
        local b = ns.branchOf(q.activity)
        branches[b] = branches[b] + 1
        if q.activity == "Legacy" then legacy = legacy + 1 end
    end
    for _, id in ipairs(pool) do
        if legacy < r.legacy and ns.catalog[id].activity == "Legacy" then addPick(id) end
    end
    for b = 1, 3 do
        for _, id in ipairs(pool) do
            if branches[b] < r.perBranch and ns.branchOf(ns.catalog[id].activity) == b then addPick(id) end
        end
    end
    for _, id in ipairs(pool) do
        if #picks < r.picks then addPick(id) end
    end
    local need = ns.oathFloor(rank, true)
    local sortedE = {}
    for _, id in ipairs(ns.questsFor(rank, "Elective")) do sortedE[#sortedE + 1] = id end
    table.sort(sortedE, function(a, b)
        local fa, fb = ns.catalog[a].favor or 0, ns.catalog[b].favor or 0
        if fa ~= fb then return fa < fb end
        return a < b
    end)
    local chosen, chosenSet, favor = {}, {}, 0
    for _ = 1, 6 do
        for _, id in ipairs(sortedE) do
            if favor >= need then break end
            if not chosenSet[id] then
                chosenSet[id] = true
                if not ns.treeValid or ns.treeValid(rank, chosenSet) then
                    chosen[#chosen + 1] = id
                    favor = favor + (ns.catalog[id].favor or 0)
                else
                    chosenSet[id] = nil
                end
            end
        end
    end
    return ns.buildPlan({
        character = character, rank = rank, mentor = mentor,
        picks = picks, electives = chosen, now = now or NOW,
    })
end

local function makePetitionJson(ns, draftId, character, rank, questId, now)
    return ns.toJson({
        schema = "udl.deed-petition", version = 1,
        draftId = draftId, character = character, rank = rank, questId = questId,
        evidence = "Completed with guild witness",
        submittedAt = ns.timestamp(now or NOW),
        status = "Submitted", authority = "Unverified manual record",
    })
end

local function findEpicQuestId(ns)
    for id, q in pairs(ns.catalog) do
        if q.category == "Epic" then return id end
    end
    error("no epic quest in catalog")
end

local function makeEpicCust(ns, decJson, epicId, mentor, ref, now)
    local chapters = {}
    for i = 1, #ns.EPIC_CHAPTERS do chapters[i] = "Complete chapter " .. i end
    return ns.buildEpicCustomization(decJson, {
        questId = epicId, mentor = mentor, chapters = chapters,
        benefit = "Lasting guild strength", evidence = "Six chapter screenshots",
        reference = ref, now = now,
    })
end

local function makeEpicPet(ns, revJson, evidence, now)
    local done = {}
    for i = 1, #ns.EPIC_CHAPTERS do done[i] = true end
    return ns.buildEpicPetition(revJson, {done = done, evidence = evidence, now = now})
end

local function check(ok, msg)
    if not ok then error(msg or "check failed", 2) end
end

local passed, failed = 0, {}
local function runTest(name, fn)
    local ok, err = pcall(fn)
    if ok then
        passed = passed + 1
        io.write("[PASS] " .. name .. "\n")
    else
        failed[#failed + 1] = {name = name, err = tostring(err)}
        io.write("[FAIL] " .. name .. " -> " .. tostring(err) .. "\n")
    end
end

-- =============================================================================
-- 1. Guild Recovery: credits restore AFTER all judgments (multi-pass),
--    Arch Lich requirement preserved, reload and old-save compatibility kept.
-- =============================================================================
local function test_guild_recovery_epic_and_campaign_favor()
    local clients = resetAll()
    local rumor, grave, hollow, vigil = clients.Rumor, clients.Grave, clients.Hollow, clients.Vigil
    local ns = rumor.ns
    local rDb, rRoster = rumor.ns.panelEnv.db, rumor.ns.panelEnv.roster
    local vDb, vRoster = vigil.ns.panelEnv.db, vigil.ns.panelEnv.roster

    -- Build a full Squire record set on Inner Council (Path + Deed + Deed Credit + Epic + Epic Credit + Campaign + Campaign Credit)
    local planJson = buildValidPlan(ns, "Vigil", "Squire", "Morth", NOW - 300)
    local plan = ns.decode(planJson)
    local decJson = ns.buildDecision(planJson, nil, {
        outcome = "Approved", reference = "REC-PATH", notes = "Approved", reviewer = "Rumor", now = NOW - 290,
    })

    local qid = plan.mandatoryQuestIds[1]
    local petJson = makePetitionJson(ns, plan.draftId, "Vigil", "Squire", qid, NOW - 280)
    local jJson = ns.buildJudgment(petJson, {
        outcome = "Verified", reference = "REC-DEED", notes = "Verified", reviewer = "Rumor", picks = true, now = NOW - 270,
    })
    local cJson = ns.buildCredit(jJson, {
        reference = "REC-CRED", reviewer = "Rumor", picks = true, now = NOW - 260,
    })

    -- Epic Quest review + judgment + 100 Epic Favor credit
    local epicId = findEpicQuestId(ns)
    local custJson = makeEpicCust(ns, decJson, epicId, "Morth", "REC-CUST", NOW - 250)
    local epRevJson = ns.buildEpicReview(custJson, {
        outcome = "Approved", reference = "REC-EPREV", notes = "Chapters approved", reviewer = "Rumor", now = NOW - 240,
    })
    local epPetJson = makeEpicPet(ns, epRevJson, "All six chapters complete", NOW - 230)
    local epJudgJson = ns.buildEpicJudgment(epPetJson, {
        outcome = "Verified", reference = "REC-EPJUDG", notes = "Epic verified", reviewer = "Rumor", now = NOW - 220,
    })
    local epCredJson = ns.buildEpicCredit(epJudgJson, {
        reference = "REC-EPCRED", reviewer = "Rumor", now = NOW - 210,
    })

    -- Campaign operation + assignment + petition + judgment + Campaign Favor credit
    local campName = ns.CAMPAIGNS[1]
    local cQuests = ns.campaignQuests(campName, "Squire")
    check(#cQuests > 0, "campaign has Squire quests")
    local opJson = ns.buildOperation({
        campaign = campName, start = "2025-12-01", ["end"] = "2025-12-20",
        leader = "Morth", objectives = "Hold the frontier", reviewer = "Rumor", reference = "REC-OP", now = NOW - 200,
    })
    local opSched = ns.advanceOperation(opJson, {reviewer = "Rumor", reference = "REC-OP2", now = NOW - 195})
    local asgJson = ns.buildAssignment(opSched, {
        character = "Vigil", rank = "Squire", questId = cQuests[1],
        reviewer = "Rumor", reference = "REC-ASG", now = NOW - 190,
    })
    local cPetJson = ns.buildCampaignPetition(asgJson, {evidence = "Frontier held", now = NOW - 180})
    local cJudgJson = ns.buildCampaignJudgment(cPetJson, nil, {
        outcome = "Verified", reference = "REC-CJUDG", notes = "Campaign verified", reviewer = "Rumor", now = NOW - 170,
    })
    local cCredJson = ns.buildCampaignCredit(cJudgJson, {
        reference = "REC-CCRED", reviewer = "Rumor", now = NOW - 160,
    })

    -- Populate both Rumor and Grave (and Hollow for Arch Lich guard test) via ns.receive (sealed)
    local allRecords = {
        planJson, decJson, petJson, jJson, cJson,
        custJson, epRevJson, epPetJson, epJudgJson, epCredJson,
        opJson, opSched, asgJson, cPetJson, cJudgJson, cCredJson,
    }
    for _, pair in ipairs({{"Rumor", rumor}, {"Grave", grave}, {"Hollow", hollow}}) do
        local oname, officer = pair[1], pair[2]
        local odb, oros = officer.ns.panelEnv.db, officer.ns.panelEnv.roster
        for _, recJson in ipairs(allRecords) do
            local rec = ns.decode(recJson)
            local sender = "Rumor"
            if rec.schema == "udl.ascension-plan" or rec.schema == "udl.deed-petition"
                or rec.schema == "udl.epic-petition" or rec.schema == "udl.campaign-petition" then
                sender = "Vigil"
            elseif rec.schema == "udl.epic-customization" then
                sender = "Morth"
            end
            local rk, rwhy = ns.receive(odb, recJson, sender, oname, oros, true)
            check(rk ~= nil, "seed " .. tostring(rec.schema) .. " on " .. oname .. " failed: " .. tostring(rwhy))
        end
    end

    -- Case A: Two Officers WITHOUT Arch Lich must NOT restore sealed approvals (rule stays intact)
    local reqJson = ns.buildRecoverRequest("Vigil", NOW - 50)
    local bRumor = ns.receiveRecoverRequest(rDb, ns.decode(reqJson), "Vigil", "Rumor", rRoster)
    local bHollow = ns.receiveRecoverRequest(hollow.ns.panelEnv.db, ns.decode(reqJson), "Vigil", "Hollow", hollow.ns.panelEnv.roster)
    local bGrave = ns.receiveRecoverRequest(grave.ns.panelEnv.db, ns.decode(reqJson), "Vigil", "Grave", grave.ns.panelEnv.roster)
    check(bRumor and bHollow and bGrave, "Council members produce recovery bundles")

    vDb.recovery = {askedAt = NOW - 40}
    for line in bRumor:gmatch("[^\n]+") do ns.receive(vDb, line, "Rumor", "Vigil", vRoster) end
    for line in bHollow:gmatch("[^\n]+") do ns.receive(vDb, line, "Hollow", "Vigil", vRoster) end
    check(vDb.path == nil and vDb.epicCredit == nil and ns.campaignFavor(vDb, "Vigil") == 0,
        "two Officers without Arch Lich must not restore sealed records")

    -- Case B: Standard 2-Council recovery (Officer Rumor + Arch Lich Grave) MUST restore Path, Deed Credit, Epic Credit, AND Campaign Credit!
    vDb.recovery = {askedAt = NOW - 30}
    vDb.path, vDb.decisions, vDb.judgments, vDb.credits = nil, nil, nil, nil
    vDb.epics, vDb.epicVerified, vDb.epicCredit = nil, nil, nil
    vDb.campaignDeeds = nil
    for line in bRumor:gmatch("[^\n]+") do
        local k, why = ns.receive(vDb, line, "Rumor", "Vigil", vRoster)
        check(k == "recover-bundle", "Rumor bundle accepted: " .. tostring(why))
    end
    for line in bGrave:gmatch("[^\n]+") do
        local k, why = ns.receive(vDb, line, "Grave", "Vigil", vRoster)
        check(k == "recover-bundle", "Grave bundle accepted: " .. tostring(why))
    end

    check(vDb.path and vDb.path.id == plan.draftId, "Path restored on 2-Council recovery")
    check(vDb.credits and vDb.credits[qid] ~= nil, "Deed Favor credit restored on 2-Council recovery")
    check(vDb.epicVerified == true, "Epic verification restored on 2-Council recovery")
    check(vDb.epicCredit and vDb.epicCredit.favor == 100, "100 Epic Favor credit restored on 2-Council recovery")
    check(ns.campaignFavor(vDb, "Vigil") > 0, "Campaign Favor credit restored on 2-Council recovery")

    -- Reload persistence check
    local reloaded = cloneSaved(ns, vDb)
    check(reloaded.epicCredit and reloaded.epicCredit.favor == 100, "recovered Epic credit survives reload")
    check(ns.campaignFavor(reloaded, "Vigil") > 0, "recovered Campaign Favor survives reload")
end

-- =============================================================================
-- 2. Member Record: saveMemberEntry preserves fixedPath, and Fill from the Ledger
--    clears stale fixedPath when switching from a fixed-Path member to pick-15.
-- =============================================================================
local function test_member_record_fixed_path_preservation()
    local clients = resetAll()
    local rumor = clients.Rumor
    local G, pe, ns, db = rumor.ns.panel, rumor.ns.panelEnv, rumor.ns, rumor.ns.panelEnv.db

    -- Seed an older 0.285.0-style fixed-Mandatory Path for Initiate Bone
    local fixedInit = {
        schema = "udl.ascension-plan", version = 1, draftId = "D-FIXED-INIT",
        character = "Bone", rank = "Initiate",
        mandatoryQuestIds = ns.questsFor("Initiate", "Mandatory"),
        electiveQuestIds = {ns.questsFor("Initiate", "Elective")[1]},
        plannedElectiveFavor = ns.catalog[ns.questsFor("Initiate", "Elective")[1]].favor,
        status = "Draft", requiredApprovals = {"Inner Council"},
        createdAt = ns.timestamp(NOW - 5000),
    }
    local decFixed = ns.toJson({
        schema = "udl.ascension-council-review", version = 1, status = "Approved",
        draft = fixedInit,
        review = {role = "Inner Council", reviewer = "Rumor", reference = "R-FIX", notes = "Ok", recordedAt = ns.timestamp(NOW - 4000)},
    })
    db.received = db.received or {}
    db.received["D-FIXED-INIT"] = {
        character = "Bone", rank = "Initiate", status = "Approved",
        plan = ns.toJson(fixedInit), decision = decFixed, asCouncil = true,
    }
    db.members = db.members or {}
    db.members.bone = {rank = "Initiate", entry = "2025-11-01"}

    -- Seed a pick-15 Path for Initiate Ash via ns.receive
    local pickPlanJson = buildValidPlan(ns, "Ash", "Initiate", nil, NOW - 200)
    local decPick = ns.buildDecision(pickPlanJson, nil, {
        outcome = "Approved", reference = "R-PICK", notes = "Ok", reviewer = "Rumor", now = NOW - 100,
    })
    check(ns.receive(db, pickPlanJson, "Ash", "Rumor", pe.roster) == "plan", "Ash pick-15 plan received")
    check(ns.receive(db, decPick, "Rumor", "Rumor", pe.roster, true) == "decision", "Ash pick-15 decision received")
    db.members.ash = {rank = "Initiate", entry = "2025-12-01"}

    -- Step A: prefill + saveMemberEntry for fixed-Path Initiate Bone must keep target = "180"
    local preBone = ns.prefillRecord(db, "Bone", pe.roster)
    check(preBone.fixedPath == true, "prefillRecord marks fixedPath=true for older fixed-Mandatory Path")
    check(ns.recordTotals(preBone).target == 180, "live totals show 180 for fixed-Path Initiate")
    local savedBone, why = ns.saveMemberEntry(db, "record", preBone, "Rumor", NOW)
    check(savedBone ~= nil, "saveMemberEntry succeeded: " .. tostring(why))
    check(savedBone.fields.target == "180", "saved fixed-Path Initiate target must be 180, got " .. tostring(savedBone.fields.target))
    check(ns.entryText(savedBone):find("/ 180", 1, true) ~= nil, "entryText displays / 180")

    -- Step B: UI Fill from the Ledger for Bone, then switch character to pick-15 Ash (Keep fields) + Fill from the Ledger
    G.openView("memberrecord")
    local fillBtn
    for _, kid in ipairs({pe.views.memberrecord:GetChildren()}) do
        if kid.GetText and kid:GetText() == "Fill from the Ledger" then fillBtn = kid; break end
    end
    check(fillBtn and fillBtn.scripts and fillBtn.scripts.OnClick, "found Fill from the Ledger button")

    local d = G.formDraft("memberrecord")
    d.character = "Bone"
    pe.views.memberrecord.shown = true
    G.refreshForm("memberrecord")
    fillBtn.scripts.OnClick(fillBtn, "LeftButton")
    check(d.fixedPath == true and ns.recordTotals(d).target == 180, "Fill from the Ledger sets fixedPath for Bone")

    -- Switch to pick-15 Initiate Ash keeping old fields, then click Fill from the Ledger again
    d.character = "Ash"
    G.FORMS.memberrecord.widgets.character.syncing = true
    G.FORMS.memberrecord.widgets.character:SetText("Ash")
    G.FORMS.memberrecord.widgets.character.syncing = false
    fillBtn.scripts.OnClick(fillBtn, "LeftButton")
    check(d.fixedPath ~= true, "Fill from the Ledger must clear stale fixedPath for pick-15 Ash")
    check(ns.recordTotals(d).target == 350, "Ash target must be 350 after Fill from the Ledger, got " .. tostring(ns.recordTotals(d).target))

    -- Reload persistence check
    local reloaded = cloneSaved(ns, db)
    local entries = ns.memberEntries(reloaded, "Bone", "record")
    check(#entries == 1 and entries[1].fields.target == "180", "fixed-Path saved record survives reload with target 180")
end

-- =============================================================================
-- 3. Member Record prefillRecord respects member.resetAt when scanning db.epics
-- =============================================================================
local function test_member_record_epic_readmission_reset()
    local clients = resetAll()
    local rumor = clients.Rumor
    local pe, ns, db = rumor.ns.panelEnv, rumor.ns, rumor.ns.panelEnv.db

    -- Old life: Vigil had a verified & credited Epic Quest before re-admission
    local epicId = findEpicQuestId(ns)
    local oldPlanJson = buildValidPlan(ns, "Vigil", "Squire", "Morth", NOW - 9000)
    local oldDec = ns.buildDecision(oldPlanJson, nil, {
        outcome = "Approved", reference = "OLD-PATH", notes = "Ok", reviewer = "Rumor", now = NOW - 8950,
    })
    local oldCust = makeEpicCust(ns, oldDec, epicId, "Morth", "OLD-CUST", NOW - 8900)
    local oldRev = ns.buildEpicReview(oldCust, {
        outcome = "Approved", reference = "OLD-R", notes = "Ok", reviewer = "Rumor", now = NOW - 8800,
    })
    local oldPet = makeEpicPet(ns, oldRev, "Old proof", NOW - 8700)
    local oldJudg = ns.buildEpicJudgment(oldPet, {
        outcome = "Verified", reference = "OLD-J", notes = "Ok", reviewer = "Rumor", now = NOW - 8600,
    })
    local oldCred = ns.buildEpicCredit(oldJudg, {
        reference = "OLD-C", reviewer = "Rumor", now = NOW - 8500,
    })
    ns.receive(db, oldPlanJson, "Vigil", "Rumor", pe.roster)
    ns.receive(db, oldDec, "Rumor", "Rumor", pe.roster, true)
    ns.receive(db, oldCust, "Morth", "Rumor", pe.roster)
    ns.receive(db, oldRev, "Rumor", "Rumor", pe.roster, true)
    ns.receive(db, oldPet, "Vigil", "Rumor", pe.roster)
    ns.receive(db, oldJudg, "Rumor", "Rumor", pe.roster, true)
    ns.receive(db, oldCred, "Rumor", "Rumor", pe.roster, true)

    -- Normal case (before re-admission, old 0.285.0 save with no resetAt): epicFavor IS 100
    db.members = {vigil = {rank = "Squire", entry = "2025-10-01"}}
    local preNormal = ns.prefillRecord(db, "Vigil", pe.roster)
    check(preNormal.epicFavor == "100", "normal non-reset Squire still gets 100 Epic Favor")

    -- Re-admission (via ns.receive of udl.admission at a later date sets member.resetAt)
    local admJson = ns.buildAdmission({
        character = "Vigil", reviewer = "Rumor", reference = "READMIT-1",
        admittedOn = "2025-12-05", now = NOW - 1000,
    })
    check(ns.receive(db, admJson, "Rumor", "Rumor", pe.roster, true) == "admission", "re-admission accepted")
    check(type(db.members.vigil.resetAt) == "string", "re-admission sets member.resetAt")

    -- Promoted back to Squire after re-admission, new approved Squire Path with NO Epic Quest yet
    local promoJson = ns.buildPromotion({
        character = "Vigil", from = "Initiate", mentor = "Morth",
        reviewer = "Rumor", reference = "PROMO-NEW", effectiveOn = "2025-12-08", now = NOW - 500,
    })
    check(ns.receive(db, promoJson, "Rumor", "Rumor", pe.roster, true) == "promotion", "new promotion accepted")
    local newPlanJson = buildValidPlan(ns, "Vigil", "Squire", "Morth", NOW - 300)
    local newDec = ns.buildDecision(newPlanJson, nil, {
        outcome = "Approved", reference = "NEW-PATH", notes = "Ok", reviewer = "Rumor", now = NOW - 200,
    })
    check(ns.receive(db, newPlanJson, "Vigil", "Rumor", pe.roster) == "plan", "new plan accepted")
    check(ns.receive(db, newDec, "Rumor", "Rumor", pe.roster, true) == "decision", "new decision accepted")

    -- Also test a legacy untimed db.epics entry from a pre-reset life
    db.epics["OLD-UNTIMED-DRAFT"] = {character = "Vigil", mentor = "Morth", credit = '{"schema":"udl.favor-credit"}', status = "Verified"}

    local preAfterReset = ns.prefillRecord(db, "Vigil", pe.roster)
    check(preAfterReset.epicFavor == "0",
        "re-admitted Squire must NOT inherit pre-reset Epic Favor, got " .. tostring(preAfterReset.epicFavor))

    -- Reload persistence check
    local reloaded = cloneSaved(ns, db)
    check(ns.prefillRecord(reloaded, "Vigil", pe.roster).epicFavor == "0",
        "re-admitted Squire still gets 0 Epic Favor after reload")

    -- Post-reset Epic credit on new life MUST count (even if Squire switches to a 2nd post-reset Squire Path!)
    local newCust = makeEpicCust(ns, newDec, epicId, "Morth", "NEW-CUST", NOW - 150)
    local newRev = ns.buildEpicReview(newCust, {
        outcome = "Approved", reference = "NEW-ER", notes = "Ok", reviewer = "Rumor", now = NOW - 140,
    })
    local newPet = makeEpicPet(ns, newRev, "New proof", NOW - 130)
    local newJudg = ns.buildEpicJudgment(newPet, {
        outcome = "Verified", reference = "NEW-EJ", notes = "Ok", reviewer = "Rumor", now = NOW - 120,
    })
    local newCred = ns.buildEpicCredit(newJudg, {
        reference = "NEW-EC", reviewer = "Rumor", now = NOW - 110,
    })
    ns.receive(db, newCust, "Morth", "Rumor", pe.roster)
    ns.receive(db, newRev, "Rumor", "Rumor", pe.roster, true)
    ns.receive(db, newPet, "Vigil", "Rumor", pe.roster)
    ns.receive(db, newJudg, "Rumor", "Rumor", pe.roster, true)
    ns.receive(db, newCred, "Rumor", "Rumor", pe.roster, true)
    check(ns.prefillRecord(db, "Vigil", pe.roster).epicFavor == "100",
        "post-reset Epic credit must count as 100 Epic Favor")
end

-- =============================================================================
-- 4. Campaign operation calendar dates: reject impossible dates on build & receive
-- =============================================================================
local function test_campaign_operation_calendar_dates()
    local clients = resetAll()
    local rumor, vigil = clients.Rumor, clients.Vigil
    local ns = rumor.ns
    local vDb, vRoster = vigil.ns.panelEnv.db, vigil.ns.panelEnv.roster
    local campName = ns.CAMPAIGNS[1]

    -- Invalid dates must be refused by ns.buildOperation
    local badPairs = {
        {"2026-02-31", "2026-03-05"},
        {"2026-02-29", "2026-03-01"}, -- 2026 is not a leap year
        {"2026-04-31", "2026-05-05"},
        {"2026-01-01", "2026-99-99"},
        {"2026-00-10", "2026-01-10"},
        {"2026-01-00", "2026-01-10"},
        {"2026-13-01", "2026-13-05"},
        {"1900-02-29", "1900-03-01"}, -- century non-leap year
    }
    for _, p in ipairs(badPairs) do
        local ok = pcall(ns.buildOperation, {
            campaign = campName, start = p[1], ["end"] = p[2],
            leader = "Morth", objectives = "Hold the line",
            reviewer = "Rumor", reference = "CAMP-BAD", now = NOW,
        })
        check(not ok, "buildOperation must reject impossible dates " .. p[1] .. " .. " .. p[2])
    end

    -- Forged / peer udl.campaign-operation with impossible dates or end < start must be refused by ns.receive
    local forgedCases = {
        {start = "2026-02-31", ["end"] = "2026-99-99"},
        {start = "2026-02-29", ["end"] = "2026-03-01"},
        {start = "2026-04-31", ["end"] = "2026-05-01"},
        {start = "2025-12-20", ["end"] = "2025-12-10"}, -- end before start
    }
    for i, fc in ipairs(forgedCases) do
        local forged = ns.toJson({
            schema = "udl.campaign-operation", version = 1,
            campaign = campName, start = fc.start, ["end"] = fc["end"],
            leader = "Morth", objectives = "Forged dates",
            authorization = {role = "Inner Council", reviewer = "Rumor", reference = "F-" .. i},
            status = "Prepared", authority = "Unverified manual record",
            createdAt = ns.timestamp(NOW - 50 - i), favorAwarded = false,
        })
        local k = ns.receive(vDb, forged, "Rumor", "Vigil", vRoster)
        check(k == nil, "ns.receive must reject impossible campaign dates " .. fc.start .. " .. " .. fc["end"])
    end

    -- Valid dates (including leap day 2024-02-29 and normal range) must succeed and survive reload
    local leapOp = ns.buildOperation({
        campaign = campName, start = "2024-02-29", ["end"] = "2024-03-05",
        leader = "Morth", objectives = "Leap day campaign",
        reviewer = "Rumor", reference = "CAMP-LEAP", now = NOW - 20,
    })
    local kLeap, keyLeap = ns.receive(vDb, leapOp, "Rumor", "Vigil", vRoster)
    check(kLeap == "campaign", "leap day operation accepted via ns.receive")

    local goodOp = ns.buildOperation({
        campaign = campName, start = "2025-12-10", ["end"] = "2025-12-20",
        leader = "Morth", objectives = "Valid winter campaign",
        reviewer = "Rumor", reference = "CAMP-OK", now = NOW - 10,
    })
    local kGood, keyGood = ns.receive(vDb, goodOp, "Rumor", "Vigil", vRoster)
    check(kGood == "campaign", "valid operation accepted via ns.receive")
    local reloaded = cloneSaved(ns, vDb)
    check(reloaded.campaigns and reloaded.campaigns[keyLeap] and reloaded.campaigns[keyGood],
        "valid campaigns survive reload")
end

runTest("test_guild_recovery_epic_and_campaign_favor", test_guild_recovery_epic_and_campaign_favor)
runTest("test_member_record_fixed_path_preservation", test_member_record_fixed_path_preservation)
runTest("test_member_record_epic_readmission_reset", test_member_record_epic_readmission_reset)
runTest("test_campaign_operation_calendar_dates", test_campaign_operation_calendar_dates)

io.write(string.format("\n=== check.lua: %d passed, %d failed ===\n", passed, #failed))
if #failed > 0 then os.exit(1) end
end)

_run_section("people", function()
-- Verification checks for concern close ID matching, closed concern row status, and demoted Gatekeeper handling.
-- Run with working directory set to the target repository root:
--   lua5.1 check.lua

local h = assert(io.open("tests/addon/panel.lua", "rb"), "run from repository root containing tests/addon/panel.lua")
local source = h:read("*a"):gsub("\r\n", "\n")
h:close()
local cut = assert(source:find("local vigil, morth, rumor = newClient", 1, true), "newClient cut point not found")
local newClient = assert(loadstring(source:sub(1, cut - 1) .. "return newClient"))()

local function makeClient(me, rank, extraRoster, seat)
    local c = newClient(me)
    local r = c.ns.panelEnv.roster
    for k in pairs(r) do r[k] = nil end
    r[me] = {
        rank = rank,
        seat = seat,
        full = me .. "-Forever",
        display = me,
        online = true,
        class = "Warrior",
        classFile = "WARRIOR",
        level = 60,
        zone = "Undercity",
        rankName = seat or rank,
        index = seat == "Arch Lich" and 0 or 1,
        gm = seat == "Arch Lich",
    }
    for k, v in pairs(extraRoster or {}) do r[k] = v end
    return c
end

local function cloneSaved(ns, db)
    local packed = ns.packRecords(db)
    local copy = ns.unpackRecords(packed)
    local mended = ns.mendSaved(copy)
    return mended
end

local function check(cond, msg)
    if not cond then error(msg or "check failed", 2) end
end

local passed, failed = 0, 0
local runAll = arg[1] == "--all"

local function runCheck(name, fn)
    local ok, err = pcall(fn)
    if ok then
        passed = passed + 1
        print(string.format("[PASS] %s", name))
    else
        failed = failed + 1
        print(string.format("[FAIL] %s: %s", name, tostring(err)))
        if not runAll then os.exit(1) end
    end
end

-- 1. Concern close matches across fallback n:<name> and real GUID player IDs, handles early close and reload,
--    and never closes another member's concern sharing the same short ID.
runCheck("check_concern_close_pid_upgrade_and_isolation", function()
    local c = makeClient("Hollow", "Inner Council", {
        Rumor = {rank = "Inner Council", seat = "Officer", full = "Rumor-Forever", display = "Rumor", online = true},
        Grave = {rank = "Inner Council", seat = "Arch Lich", full = "Grave-Forever", display = "Grave", online = true, gm = true},
        Bone  = {rank = "Squire", full = "Bone-Forever", display = "Bone", online = true},
        Ash   = {rank = "Squire", full = "Ash-Forever", display = "Ash", online = true},
    }, "Officer")
    local ns, ro = c.ns, c.ns.panelEnv.roster
    local now = c.env.time()

    -- Case A: Bone raises concern under fallback pid "n:bone", Ash raises a separate concern with same id "idupg1".
    -- Peer Rumor (0.287.0 format without forName) sends udl.concern-close with Bone's real GUID "Player-1-0001".
    -- Ash's concern must stay open; after Bone's GUID arrives via udl.skills (triggering idMove), Bone's concern must close.
    local dbA = {}
    local cBone = ns.toJson({schema = "udl.concern", version = 1, by = "Bone", at = now - 60, pid = "n:bone", id = "idupg1", text = "Bone issue"})
    local cAsh  = ns.toJson({schema = "udl.concern", version = 1, by = "Ash",  at = now - 55, pid = "n:ash",  id = "idupg1", text = "Ash issue"})
    check(ns.receive(dbA, cBone, "Bone", "Hollow", ro) == "pve", "Bone concern accepted")
    check(ns.receive(dbA, cAsh,  "Ash",  "Hollow", ro) == "pve", "Ash concern accepted")

    local closeGuid = ns.toJson({schema = "udl.concern-close", version = 1, by = "Rumor", at = now - 40, id = "idupg1", pid = "Player-1-0001"})
    check(ns.receive(dbA, closeGuid, "Rumor", "Hollow", ro) == "pve", "GUID close accepted or queued")
    check(not dbA.pve.concerns["n:ash#idupg1"].closed, "Ash concern with same id must remain open")

    -- Reload while waiting close is pending, then upgrade Bone's pid via udl.skills.
    dbA = cloneSaved(ns, dbA)
    local skillsBone = ns.toJson({schema = "udl.skills", version = 1, by = "Bone", at = now - 30, pid = "Player-1-0001", teach = {}, learn = {}})
    check(ns.receive(dbA, skillsBone, "Bone", "Hollow", ro) == "pve", "Bone GUID skills record accepted")
    local movedBone = dbA.pve.concerns["Player-1-0001#idupg1"]
    check(movedBone and movedBone.closed ~= nil, "Bone concern must be closed after GUID upgrade moves it")
    check(not dbA.pve.concerns["n:ash#idupg1"].closed, "Ash concern must still remain open after Bone upgrade")
    check(not (dbA.waitingConcernCloses and next(dbA.waitingConcernCloses)), "waiting close cleared once applied")

    -- Case B: Reverse order -- concern already stored under real GUID "Player-1-0002", close arrives with fallback "n:bone".
    local dbB = {}
    local cBoneGuid = ns.toJson({schema = "udl.concern", version = 1, by = "Bone", at = now - 50, pid = "Player-1-0002", id = "idupg2", text = "Second issue"})
    local cAshSame  = ns.toJson({schema = "udl.concern", version = 1, by = "Ash",  at = now - 49, pid = "Player-1-0003", id = "idupg2", text = "Other member issue"})
    check(ns.receive(dbB, cBoneGuid, "Bone", "Hollow", ro) == "pve", "GUID concern accepted")
    check(ns.receive(dbB, cAshSame,  "Ash",  "Hollow", ro) == "pve", "Ash GUID concern accepted")
    local closeFallback = ns.toJson({schema = "udl.concern-close", version = 1, by = "Rumor", at = now - 20, id = "idupg2", pid = "n:bone"})
    check(ns.receive(dbB, closeFallback, "Rumor", "Hollow", ro) == "pve", "fallback close accepted")
    check(dbB.pve.concerns["Player-1-0002#idupg2"].closed ~= nil, "fallback n:bone close must close Bone's GUID concern")
    check(not dbB.pve.concerns["Player-1-0003#idupg2"].closed, "fallback n:bone close must never close Ash's concern")

    -- Case C: Legacy save has Bone's concern under "n:bone#idold1" and Bone's GUID is already bound; GUID close closes it immediately.
    local dbC = {pve = {concerns = {["n:bone#idold1"] = {pid = "n:bone", id = "idold1", from = "Bone", text = "Legacy", at = now - 300}},
        ids = {byId = {["Player-1-0004"] = "Bone"}, byName = {bone = "Player-1-0004"}}}}
    local closeKnown = ns.toJson({schema = "udl.concern-close", version = 1, by = "Rumor", at = now - 10, id = "idold1", pid = "Player-1-0004"})
    check(ns.receive(dbC, closeKnown, "Rumor", "Hollow", ro) == "pve", "close for known GUID accepted")
    check(dbC.pve.concerns["n:bone#idold1"].closed ~= nil, "known GUID close must immediately close legacy n:bone concern")

    -- Case D: Early close with GUID arrives BEFORE Bone's concern (which arrives with fallback n:bone) and before Ash's concern.
    local dbD = {}
    local earlyGuidClose = ns.toJson({schema = "udl.concern-close", version = 1, by = "Rumor", at = now - 45, id = "idearly", pid = "Player-1-0005"})
    check(ns.receive(dbD, earlyGuidClose, "Rumor", "Hollow", ro) == "pve", "early GUID close queued")
    dbD = cloneSaved(ns, dbD)
    local cAshEarly  = ns.toJson({schema = "udl.concern", version = 1, by = "Ash",  at = now - 40, pid = "n:ash",  id = "idearly", text = "Ash early"})
    local cBoneEarly = ns.toJson({schema = "udl.concern", version = 1, by = "Bone", at = now - 39, pid = "n:bone", id = "idearly", text = "Bone early"})
    check(ns.receive(dbD, cAshEarly,  "Ash",  "Hollow", ro) == "pve", "Ash early concern kept")
    check(ns.receive(dbD, cBoneEarly, "Bone", "Hollow", ro) == "pve", "Bone early concern kept")
    check(not dbD.pve.concerns["n:ash#idearly"].closed, "early GUID close must not close Ash's concern")
    local skBone5 = ns.toJson({schema = "udl.skills", version = 1, by = "Bone", at = now - 10, pid = "Player-1-0005", teach = {}, learn = {}})
    check(ns.receive(dbD, skBone5, "Bone", "Hollow", ro) == "pve", "Bone GUID learned")
    check(dbD.pve.concerns["Player-1-0005#idearly"].closed ~= nil, "early GUID close applies when Bone's GUID is learned")
    check(not dbD.pve.concerns["n:ash#idearly"].closed, "Ash's concern remains untouched")
end)

-- 2. Closed concern row keeps its right-hand "Closed" status text on My guild record -> Concern.
runCheck("check_closed_concern_row_status_text", function()
    local c = makeClient("Bone", "Squire", {
        Rumor = {rank = "Inner Council", seat = "Officer", full = "Rumor-Forever", display = "Rumor", online = true},
    })
    local ns, G, pe, db = c.ns, c.ns.panel, c.ns.panelEnv, c.ns.panelEnv.db
    local now = c.env.time()
    ns.setFeature(db.ui, "concerns", true)

    -- Bone sends two concerns; one is received (open), one is closed via ns.receive.
    local out = ns.pvePart(db, "concernsOut")
    out["copen1"]   = {text = "Open concern item", at = now - 100, sent = now - 100, received = now - 90}
    out["cclosed1"] = {text = "Closed concern item", at = now - 80, sent = now - 80, received = now - 70}
    local closeJson = ns.toJson({schema = "udl.concern-close", version = 1, by = "Rumor", at = now - 20, id = "cclosed1", pid = "n:bone"})
    check(ns.receive(db, closeJson, "Rumor", "Bone", pe.roster) == "pve", "close notice received by sender")
    check(out["cclosed1"].closed ~= nil, "sender concern marked closed")

    -- Survives reload before rendering
    local reloaded = cloneSaved(ns, db)
    for k in pairs(db) do if k ~= "ui" then db[k] = nil end end
    for k, v in pairs(reloaded) do if k ~= "ui" then db[k] = v end end

    G.subTab = G.subTab or {}
    G.subTab.myrecord = "concern"
    G.openView("myrecord")
    G.concernPane()

    -- Inspect rendered row frames (r.text and r.count) inside UDLBlackLedgerConcernScroll
    local P = G.subPanes.myrecord.concern
    check(P ~= nil, "concern pane built")
    local foundClosedRight, foundOpenRight = nil, nil
    for _, w in ipairs(c.env.frames or {}) do
        local tf, cf = rawget(w, "text"), rawget(w, "count")
        if type(tf) == "table" and type(cf) == "table" then
            local t = rawget(tf, "text")
            local r = rawget(cf, "text")
            if type(t) == "string" and t:find("Closed concern item", 1, true) then foundClosedRight = r end
            if type(t) == "string" and t:find("Open concern item", 1, true) then foundOpenRight = r end
        end
    end
    check(foundOpenRight == "Received", "open received concern row must show 'Received' (got: " .. tostring(foundOpenRight) .. ")")
    check(foundClosedRight == "Closed", "closed concern row must show right-hand status 'Closed' (got: " .. tostring(foundClosedRight) .. ")")
end)

-- 3. Demoted Gatekeeper can be cleared while demoted and does not silently reactivate on re-promotion.
runCheck("check_demoted_gatekeeper_clear_and_no_reactivation", function()
    local c = makeClient("Grave", "Inner Council", {
        Rumor  = {rank = "Inner Council", seat = "Officer", full = "Rumor-Forever", display = "Rumor", online = true},
        Hollow = {rank = "Inner Council", seat = "Officer", full = "Hollow-Forever", display = "Hollow", online = true},
        Kell   = {rank = "Inner Council", seat = "Officer", full = "Kell-Forever", display = "Kell", online = true},
        Bone   = {rank = "Squire", full = "Bone-Forever", display = "Bone", online = true},
    }, "Arch Lich")
    local ns, G, pe, db = c.ns, c.ns.panel, c.ns.panelEnv, c.ns.panelEnv.db
    local now = c.env.time()
    ns.setFeature(db.ui, "concerns", true)
    ns.setFeature(db.ui, "undo", false)

    -- 1. Seal Officer Kell as Gatekeeper through ns.receive (3-seat consensus).
    local gkJson = ns.buildGatekeeper("Grave", "Kell", now - 200)
    check(ns.receive(db, gkJson, "Grave", "Grave", pe.roster, false) == "people-vote", "vote 1")
    check(ns.receive(db, gkJson, "Rumor", "Grave", pe.roster, false) == "people-vote", "vote 2")
    check(ns.receive(db, gkJson, "Hollow", "Grave", pe.roster, false) == "gatekeeper", "vote 3 adopts Kell")
    check(ns.gatekeeperName(db, pe.roster) == "Kell", "Kell is active Gatekeeper")

    -- 2. Demote Kell to Knight.
    pe.roster.Kell.rank, pe.roster.Kell.seat = "Knight", nil
    check(ns.gatekeeperName(db, pe.roster) == nil, "demoted Kell is not active Gatekeeper")

    -- 3. Re-promote Kell to Officer WITHOUT a new 3-seal vote -> must NOT silently reactivate (also after reload).
    local dbAfterDemote = cloneSaved(ns, db)
    pe.roster.Kell.rank, pe.roster.Kell.seat = "Inner Council", "Officer"
    check(ns.gatekeeperName(dbAfterDemote, pe.roster) == nil, "re-promoted Kell must not silently reactivate without a new seal")
    check(not ns.concernReader(dbAfterDemote, pe.roster, "Kell") or pe.roster.Kell.rank == "Inner Council", "concernReader stays consistent")

    -- 4. While Kell is demoted, Arch Lich opens Watch, leaves gateBox empty, and clears Gatekeeper via gatekeeperPropose.
    pe.roster.Kell.rank, pe.roster.Kell.seat = "Knight", nil
    G.openView("watch")
    G.watchGate()
    G.gateBox:SetText("")
    local okClear, msgClear = pcall(G.gatekeeperPropose)
    check(okClear and tostring(msgClear):find("No Gatekeeper", 1, true),
        "Arch Lich must be able to clear demoted Gatekeeper while demoted: " .. tostring(msgClear))

    -- 5. Sealed empty Gatekeeper clears db.gatekeeper; afterwards empty box refuses to clear again.
    local clearJson = ns.buildGatekeeper("Grave", "", now - 50)
    check(ns.receive(db, clearJson, "Grave", "Grave", pe.roster, true) == "people-sealed", "sealed clear adopted")
    G.gateBox:SetText("")
    local okAgain, whyAgain = pcall(G.gatekeeperPropose)
    check(not okAgain and tostring(whyAgain):find("Nobody is Gatekeeper", 1, true),
        "empty box after clearing must refuse: " .. tostring(whyAgain))

    -- 6. Fresh 3-seal vote naming re-promoted Kell DOES reactivate Kell cleanly.
    pe.roster.Kell.rank, pe.roster.Kell.seat = "Inner Council", "Officer"
    local gkNew = ns.buildGatekeeper("Grave", "Kell", now - 10)
    check(ns.receive(db, gkNew, "Grave", "Grave", pe.roster, true) == "people-sealed", "fresh seal adopted")
    check(ns.gatekeeperName(db, pe.roster) == "Kell", "freshly sealed Kell becomes active Gatekeeper")
end)

print(string.format("SUMMARY: %d passed, %d failed", passed, failed))
if failed > 0 then os.exit(1) end
end)

_run_section("pve", function()
-- verification checks (run with Set-Location to target repo root).
-- Routes all arriving records through ns.receive and uses synthetic names only.

local h = assert(io.open("tests/addon/panel.lua", "rb"), "run from repo root containing tests/addon/panel.lua")
local source = h:read("*a"):gsub("\r\n", "\n")
h:close()
local cut = assert(source:find("local vigil, morth, rumor = newClient", 1, true), "cannot locate newClient in panel.lua")
local newClient = assert(loadstring(source:sub(1, cut - 1) .. "return newClient"))()

local passed, failed = 0, {}
local function check(ok, msg)
    if not ok then error(msg or "assertion failed", 2) end
end

local function runTest(name, fn)
    local ok, err = pcall(fn)
    if ok then
        passed = passed + 1
        io.write("[PASS] " .. name .. "\n")
    else
        failed[#failed + 1] = {name = name, err = tostring(err)}
        io.write("[FAIL] " .. name .. " -> " .. tostring(err) .. "\n")
    end
end

local function reloadDb(ns, db)
    local packed = ns.packRecords(db)
    local copy = ns.unpackRecords(packed)
    local mended = ns.mendSaved(copy)
    return mended
end

-- 1. Guild Hunt result for an away member when sent by Arch Lich or Officer without the event on file.
local function check_hunt_result_for_away_member()
    local c = newClient("Vigil")
    local ns = c.ns
    local T0 = c.env.time() - 10000
    local now = c.env.time()
    local roster = {
        Grave = {rank = "Inner Council", seat = "Arch Lich", online = true},
        Rumor = {rank = "Inner Council", seat = "Officer", online = true},
        Morth = {rank = "Knight", online = true},
        Vigil = {rank = "Squire", online = true},
        Bone = {rank = "Recruit", online = true},
    }

    -- Officer result without event on file must be accepted immediately via ns.receive
    local dbOff = {events = {}, signups = {}}
    local offJson = ns.toJson({
        schema = "udl.hunt-result", version = 1, id = "EV-AWAY-1", by = "Rumor",
        place = "Ashenvale", title = "Guild hunt: Ashenvale",
        from = T0, to = T0 + 7200, at = now, kills = 14, hunters = 4, top = "Morth:6;Vigil:5;Bone:3",
    })
    local kOff = ns.receive(dbOff, offJson, "Rumor", "Vigil", roster)
    check(kOff == "hunt", "Officer hunt result without event must be accepted, got " .. tostring(kOff))
    check(dbOff.guildHunts and dbOff.guildHunts["EV-AWAY-1"] and dbOff.guildHunts["EV-AWAY-1"].res
        and dbOff.guildHunts["EV-AWAY-1"].res.kills == 14,
        "Officer hunt result must populate guildHunts")
    local chron = ns.huntChronicle(dbOff, T0 - 100, now + 86400, now)
    check(#chron == 1 and chron[1]:find("14 kills", 1, true) ~= nil, "War Chronicle must show accepted hunt result")

    -- Reload persistence check
    local reloaded = reloadDb(ns, dbOff)
    check(reloaded.guildHunts and reloaded.guildHunts["EV-AWAY-1"] and reloaded.guildHunts["EV-AWAY-1"].res
        and reloaded.guildHunts["EV-AWAY-1"].res.kills == 14,
        "Accepted hunt result must survive reload")

    -- Arch Lich result without event on file must also be accepted immediately
    local dbArch = {events = {}, signups = {}}
    local archJson = ns.toJson({
        schema = "udl.hunt-result", version = 1, id = "EV-AWAY-2", by = "Grave",
        place = "Hillsbrad Foothills", title = "Guild hunt: Hillsbrad Foothills",
        from = T0, to = T0 + 7200, at = now, kills = 9, hunters = 3, top = "Morth:5;Vigil:4",
    })
    local kArch = ns.receive(dbArch, archJson, "Grave", "Vigil", roster)
    check(kArch == "hunt" and dbArch.guildHunts["EV-AWAY-2"] and dbArch.guildHunts["EV-AWAY-2"].res.kills == 9,
        "Arch Lich hunt result without event must be accepted")

    -- Non-officer (maker or member) without event on file must STILL wait as before
    local dbWait = {events = {}, signups = {}}
    local knightJson = ns.toJson({
        schema = "udl.hunt-result", version = 1, id = "EV-AWAY-3", by = "Morth",
        place = "Ashenvale", title = "Guild hunt: Ashenvale",
        from = T0, to = T0 + 7200, at = now, kills = 11, hunters = 3, top = "Morth:7;Vigil:4",
    })
    local kWait = ns.receive(dbWait, knightJson, "Morth", "Vigil", roster)
    check(kWait == "hunt-waiting", "Non-council hunt result without event must still wait, got " .. tostring(kWait))
    check(not (dbWait.guildHunts and dbWait.guildHunts["EV-AWAY-3"]), "Waiting result must not enter guildHunts")

    -- Old save compatibility (no waitingHuntResults field) + peer message from older build
    local oldDb = {events = {}, signups = {}, guildHunts = {}}
    check(ns.receive(oldDb, offJson, "Rumor", "Vigil", roster) == "hunt", "Old save receives Officer hunt result cleanly")
end

-- 2. Home / Plan pathSent recognizes delivered Path when Officer has a two-word surname on the guild roster.
local function check_path_sent_after_officer_surname()
    local c = newClient("Bone")
    local ns, pe, G = c.ns, c.ns.panelEnv, c.ns.panel

    -- Real Forever scenario: Bone sends Path (or upgraded save from before surname) while Officer Rumor is listed as
    -- "Rumor", delivery succeeds via Courier, then guild roster shows Officer with surname "Rumor Shadowbane".
    -- Own row on roster is first name ("Bone"), other Officer has full two-word name ("Rumor Shadowbane").
    local db = pe.db
    db.path = nil
    db.decisions = {}
    local draftId = "bl-test-bone-plan"
    local deliveryId = pe.courier.post('{"schema":"udl.ascension-plan","version":1,"draftId":"' .. draftId .. '"}', {Rumor = true}, "Path")
    db.myPlan = {draftId = draftId, json = "{}", delivery = deliveryId}
    -- Mark delivered to "Rumor" in the real courier outbox (as acknowledged before surname or in upgraded 0.285 save)
    db.outbox[deliveryId].to = {Rumor = {done = true, last = c.env.time()}}

    -- Update real guild roster so own row is first name and Officer row is two-word surname
    pe.roster = {
        Bone = {name = "Bone", rank = "Initiate", online = true},
        ["Rumor Shadowbane"] = {name = "Rumor Shadowbane", rank = "Inner Council", seat = "Officer", online = true},
    }

    -- Check via real Home screen "What should I do now" path (ns.pathSent + ns.whatNow)
    local sent = ns.pathSent(db, pe.courier, pe.roster)
    check(sent == true, "pathSent must return true when delivered to two-word Officer, got " .. tostring(sent))
    local nowItem = ns.whatNow({
        counts = {}, titles = G.titles, rank = "Initiate", hasPath = false, pathSent = sent, tasks = {},
    })
    check(nowItem and nowItem.text == ns.PATH_SENT_LINE .. ". It waits for 3 seals",
        "Home next step must say Path is with Inner Council, got " .. tostring(nowItem and nowItem.text))

    -- Also verify waiting status with two-word surname Officer (when not yet delivered)
    db.outbox[deliveryId].to = {Rumor = {done = false, last = c.env.time()}}
    check(ns.pathSent(db, pe.courier, pe.roster) == ns.PATH_WAIT_LINE,
        "pathSent waiting branch must recognize two-word Officer")
end

-- 3. ns.saveSignup preserves the specific refusal reason when withdrawing after Race/Contest start.
local function check_signup_withdraw_reason()
    local c = newClient("Vigil")
    local ns = c.ns
    local now = c.env.time()
    local roster = {
        Morth = {rank = "Knight", online = true},
        Vigil = {rank = "Squire", online = true},
    }
    local db = {events = {}, signups = {}}
    local evJson = ns.buildEvent({
        id = "EV-RACE-1", organizer = "Morth", kind = "Race night", place = "The Barrens",
        title = "Barrens Sprint", startsAt = "2026-12-10 19:00", ends = "2026-12-10 21:00",
        size = 20, from = now - 600, to = now + 6600, clock = now - 3600,
    })
    check(ns.receive(db, evJson, "Morth", "Vigil", roster) == "event", "Race night event received via ns.receive")
    local ev = db.events["EV-RACE-1"]

    -- Sign up Coming before start via ns.receive
    local preJson = ns.buildSignup(ev, "Vigil", "Damage", "Coming", "", now - 1200)
    check(ns.receive(db, preJson, "Vigil", "Vigil", roster) == "signup", "Pre-start Coming signup accepted")

    -- Attempt to withdraw after race start via ns.saveSignup
    local ok, err = pcall(ns.saveSignup, db, ev, "Vigil", "Damage", "Declined", roster)
    check(not ok, "Withdrawing after race start must fail")
    check(tostring(err):find("cannot withdraw once the race or contest has started", 1, true) ~= nil,
        "saveSignup must preserve specific withdraw refusal reason, got: " .. tostring(err))

    -- Normal signup before start still works
    local evFutureJson = ns.buildEvent({
        id = "EV-RACE-2", organizer = "Morth", kind = "Race night", place = "The Barrens",
        title = "Future Sprint", startsAt = "2027-01-10 19:00", ends = "2027-01-10 21:00",
        size = 20, from = now + 3600, to = now + 10800, clock = now,
    })
    check(ns.receive(db, evFutureJson, "Morth", "Vigil", roster) == "event", "Future race event received")
    local savedJson = ns.saveSignup(db, db.events["EV-RACE-2"], "Vigil", "Damage", "Coming", roster)
    check(type(savedJson) == "string" and db.signups["EV-RACE-2"].vigil.status == "Coming", "Normal saveSignup succeeds")
end

-- 4. Extra bosses in later reports of an already confirmed run count ONLY when two members report them,
--    and are not dropped when a partial pair confirmed first (nor added by a single reporter alone).
local function check_confirmed_run_extra_bosses()
    local c = newClient("Vigil")
    local ns = c.ns
    local now = c.env.time()
    local start = now - 2000
    local roster = {
        Vigil = {rank = "Squire", online = true},
        Morth = {rank = "Knight", online = true},
        Rumor = {rank = "Inner Council", seat = "Officer", online = true},
        Bone = {rank = "Initiate", online = true},
    }
    local dmAll = {}
    for _, b in ipairs(ns.DUNGEON_BOSSES["Deadmines"].bosses) do dmAll[#dmAll + 1] = b end
    local dmPart = {dmAll[1], dmAll[2]}
    local dmThree = {dmAll[1], dmAll[2], dmAll[3]}

    local function runJson(by, with, bosses, minutes, s)
        return ns.buildRun(by, {
            place = "Deadmines", kind = "party", start = s or start,
            minutes = minutes, deaths = 0, bosses = bosses, with = with,
        }, now)
    end

    -- Case A: Partial pair (Vigil + Morth) confirms first, then Rumor (1st full) arrives, then Bone (2nd full) arrives.
    local dbA = {pve = {mastery = {seeded = true, list = {}}}}
    check(ns.receive(dbA, runJson("Vigil", {"Morth", "Rumor", "Bone"}, dmPart, 10, start), "Vigil", "Vigil", roster) == "run-waiting", "1st partial waits")
    check(ns.receive(dbA, runJson("Morth", {"Vigil", "Rumor", "Bone"}, dmPart, 11, start + 2), "Morth", "Vigil", roster) == "run", "2nd partial confirms")
    check(#dbA.guildRuns == 1 and #dbA.guildRuns[1].bosses == 2, "Partial pair confirms 2 bosses")
    check(ns.masteryBook(dbA).Deadmines == nil, "Partial run must not increment Mastery")

    -- 1st full reporter alone MUST NOT promote extra bosses or increment Mastery
    ns.receive(dbA, runJson("Rumor", {"Vigil", "Morth", "Bone"}, dmAll, 25, start + 5), "Rumor", "Vigil", roster)
    check(#dbA.guildRuns[1].bosses == 2, "Single extra-boss reporter must NOT add bosses alone, got " .. #dbA.guildRuns[1].bosses)
    check(ns.masteryBook(dbA).Deadmines == nil, "Single extra-boss reporter must NOT increment Mastery")

    -- Duplicate from same reporter MUST NOT self-confirm
    ns.receive(dbA, runJson("Rumor", {"Vigil", "Morth", "Bone"}, dmAll, 26, start + 6), "Rumor", "Vigil", roster)
    check(#dbA.guildRuns[1].bosses == 2, "Duplicate from same reporter must NOT self-confirm extra bosses")

    -- Reload between 1st and 2nd full reporter must preserve pending extra bosses
    dbA = reloadDb(ns, dbA)

    -- 2nd distinct full reporter confirms the extra bosses and increments Mastery
    ns.receive(dbA, runJson("Bone", {"Vigil", "Morth", "Rumor"}, dmAll, 24, start + 4), "Bone", "Vigil", roster)
    check(#dbA.guildRuns[1].bosses == #dmAll, "2nd full reporter must confirm all " .. #dmAll .. " bosses, got " .. #dbA.guildRuns[1].bosses)
    check(dbA.guildRuns[1].minutes >= 25, "Confirmed full run must keep max minutes >= 25, got " .. tostring(dbA.guildRuns[1].minutes))
    check(ns.masteryBook(dbA).Deadmines and ns.masteryBook(dbA).Deadmines.n == 1,
        "Confirmed full clear after partial pair must increment Mastery to 1")

    -- Case B: Interleaved order [Partial1, Full1, Partial2, Full2] must also confirm all bosses & Mastery
    local dbB = {pve = {mastery = {seeded = true, list = {}}}}
    ns.receive(dbB, runJson("Vigil", {"Morth", "Rumor", "Bone"}, dmPart, 10, start), "Vigil", "Vigil", roster)
    ns.receive(dbB, runJson("Rumor", {"Vigil", "Morth", "Bone"}, dmAll, 25, start + 5), "Rumor", "Vigil", roster)
    ns.receive(dbB, runJson("Morth", {"Vigil", "Rumor", "Bone"}, dmPart, 11, start + 2), "Morth", "Vigil", roster)
    check(#dbB.guildRuns == 1 and #dbB.guildRuns[1].bosses == 2, "Interleaved: only 2 bosses confirmed before 2nd full")
    ns.receive(dbB, runJson("Bone", {"Vigil", "Morth", "Rumor"}, dmAll, 24, start + 4), "Bone", "Vigil", roster)
    check(#dbB.guildRuns[1].bosses == #dmAll, "Interleaved: 2nd full confirms all bosses, got " .. #dbB.guildRuns[1].bosses)
    check(ns.masteryBook(dbB).Deadmines and ns.masteryBook(dbB).Deadmines.n == 1, "Interleaved: Mastery reaches 1")

    -- Case C: Waiting-to-confirmed with 2 bosses vs 3 non-final bosses must NOT confirm 3rd boss from 1 reporter alone
    local dbC = {pve = {mastery = {seeded = true, list = {}}}}
    ns.receive(dbC, runJson("Vigil", {"Morth", "Rumor"}, dmPart, 10, start), "Vigil", "Vigil", roster)
    ns.receive(dbC, runJson("Morth", {"Vigil", "Rumor"}, dmThree, 15, start + 2), "Morth", "Vigil", roster)
    check(#dbC.guildRuns == 1 and #dbC.guildRuns[1].bosses == 2,
        "3rd non-final boss reported by only 1 member must wait for 2nd reporter, got " .. #dbC.guildRuns[1].bosses)
    ns.receive(dbC, runJson("Rumor", {"Vigil", "Morth"}, dmThree, 16, start + 3), "Rumor", "Vigil", roster)
    check(#dbC.guildRuns[1].bosses == 3, "3rd non-final boss confirmed once 2nd member reports it")

    -- Case D: Old 0.285/0.286 confirmed guildRun (missing g.more) receives two extra-boss reports cleanly
    local dbOld = {
        guildRuns = {{
            place = "Deadmines", kind = "party", by = "Vigil", start = start, minutes = 10, deaths = 0,
            bosses = {dmAll[1], dmAll[2]}, with = {"Morth"}, seen = now - 500, reporters = {Vigil = true, Morth = true},
        }},
        pve = {mastery = {seeded = true, list = {}}},
    }
    ns.receive(dbOld, runJson("Rumor", {"Vigil", "Morth", "Bone"}, dmAll, 25, start + 5), "Rumor", "Vigil", roster)
    check(#dbOld.guildRuns[1].bosses == 2, "Old save: 1st full reporter waits")
    ns.receive(dbOld, runJson("Bone", {"Vigil", "Morth", "Rumor"}, dmAll, 25, start + 5), "Bone", "Vigil", roster)
    check(#dbOld.guildRuns[1].bosses == #dmAll, "Old save: 2nd full reporter confirms full clear")
end

runTest("check_hunt_result_for_away_member", check_hunt_result_for_away_member)
runTest("check_path_sent_after_officer_surname", check_path_sent_after_officer_surname)
runTest("check_signup_withdraw_reason", check_signup_withdraw_reason)
runTest("check_confirmed_run_extra_bosses", check_confirmed_run_extra_bosses)

io.write(string.format("\nchecks: %d passed, %d failed\n", passed, #failed))
os.exit(#failed == 0 and 0 or 1)
end)

if _total_failures > 0 then
    error("Records, seals and ranks audit: " .. _total_failures .. " section(s) failed")
end
print("Records, seals and ranks audit: all sections passed.")

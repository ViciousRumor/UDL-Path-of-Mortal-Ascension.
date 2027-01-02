-- Run with Lua 5.1 from the repository root.
-- Regression checks for Path proof/log/draft/Epic handling, First run bonus persistence,
-- Roster attunement filter, Guild runs header, Calendar invite/standby, Bone Games limits,
-- Bloodtide alert rate, and Run link isolation.
-- Synthetic guild data only.

local h = assert(io.open("tests/addon/panel.lua", "rb"))
local source = h:read("*a"):gsub("\r\n", "\n")
h:close()
local cut = assert(source:find("local vigil, morth, rumor = newClient", 1, true))

local clock = 1765400000
_G.__AUDIT_A4_CLOCK = clock
local head = source:sub(1, cut - 1)
head = head:gsub("local clock = 1765400000", "local function getClock() return _G.__AUDIT_A4_CLOCK end")
head = head:gsub("env%.date, env%.time = os%.date, function%(%) return clock end",
    "env.date = os.date\n    env.time = function(t) return t and os.time(t) or getClock() end\n    env.GetTime = getClock")
head = head:gsub("local guild = %b{}", function(block)
    return "_G.__AUDIT_A4_GUILD = " .. block:sub(15) .. "\nlocal guild = _G.__AUDIT_A4_GUILD"
end, 1)

local newClient = assert(loadstring(head .. "\nreturn newClient"))()

local function check(ok, msg)
    if not ok then error(tostring(msg or "check failed"), 2) end
end

local function setupClient(name)
    local c = newClient(name)
    local ns, pe, env = c.ns, c.ns.panelEnv, c.env
    for _, f in ipairs(ns.FEATURES or {}) do
        if f.key ~= "streamer" and f.key ~= "streamline" then
            ns.setFeature(pe.db.ui, f.key, true)
        end
    end
    ns.setFeature(pe.db.ui, "streamer", false)
    if ns.stream then ns.stream.on = false end
    pe.db.ui.undo = false
    env.SlashCmdList.UDLBLACKLEDGER()
    return c
end

local function openView(c, key)
    local G, pe = c.ns.panel, c.ns.panelEnv
    if not c.env.UDLBlackLedgerFrame:IsShown() then c.env.SlashCmdList.UDLBLACKLEDGER() end
    G.openView(key)
    pe.refresh()
    G.refreshedAt = _G.__AUDIT_A4_CLOCK
end

local function clickBtn(b)
    assert(b and b.scripts and b.scripts.OnClick, "button missing OnClick")
    b.scripts.OnClick(b)
end

local function makePlan(ns, char, rank, mentor, epicId, at, wantQuestFn)
    local rule = ns.PICK_RULES[rank]
    local target = ns.pathTarget(rank, true)
    local picks, pickSet, counts, leg = {}, {}, {0, 0, 0}, 0
    local function addPick(id)
        if pickSet[id] then return end
        local q = ns.catalog[id]
        local b = ns.branchOf(q.activity)
        pickSet[id] = true; picks[#picks + 1] = id; counts[b] = counts[b] + 1
        if q.activity == "Legacy" then leg = leg + 1 end
    end
    if wantQuestFn then
        for _, id in ipairs(ns.pickable(rank)) do
            if wantQuestFn(id, ns.catalog[id]) then addPick(id); break end
        end
    end
    for _, id in ipairs(ns.pickable(rank)) do
        local q = ns.catalog[id]
        if q.activity == "Legacy" and leg < rule.legacy then addPick(id) end
    end
    for _, id in ipairs(ns.pickable(rank)) do
        local q = ns.catalog[id]
        local b = ns.branchOf(q.activity)
        if #picks < rule.picks and counts[b] < rule.perBranch then addPick(id) end
    end
    for _, id in ipairs(ns.pickable(rank)) do
        if #picks < rule.picks then addPick(id) end
    end
    local electives, chosen, sum = {}, {}, 0
    for _ = 1, 20 do
        for _, id in ipairs(ns.questsFor(rank, "Elective")) do
            if sum < target.oath and not chosen[id] and ns.treeCanAdd(rank, id, chosen) then
                chosen[id] = true; electives[#electives + 1] = id; sum = sum + ns.catalog[id].favor
            end
        end
    end
    return ns.buildPlan({rank = rank, character = char, mentor = mentor, epic = epicId, picks = picks, electives = electives, now = at})
end

local function reloadClient(c)
    local pe = c.ns.panelEnv
    if c.ns.panel.typedSave then pcall(c.ns.panel.typedSave) end
    local saved = c.ns.exportTable and c.ns.exportTable(pe.db)
    local copy = saved and c.ns.importTable and c.ns.importTable(saved) or pe.db
    local c2 = setupClient(c.name)
    local pe2 = c2.ns.panelEnv
    for k in pairs(pe2.db) do pe2.db[k] = nil end
    for k, v in pairs(copy) do pe2.db[k] = v end
    c2.env.UDLBlackLedgerCharDB = pe2.db
    if c2.ns.panel.typedBack then pcall(c2.ns.panel.typedBack) end
    return c2
end

local cases = {}
local function case(name, fn)
    cases[#cases + 1] = {name = name, fn = fn}
end

-- 1. Epic Quest revision after reload keeps the existing trial questId without blocking or reverting.
case("epic_revision_keeps_existing_quest_after_reload", function()
    local now = _G.__AUDIT_A4_CLOCK
    local c = setupClient("Morth")
    local ns, pe = c.ns, c.ns.panelEnv
    local planNoProp = makePlan(ns, "Vigil", "Squire", "Morth", nil, now - 200)
    local decNoProp = ns.buildDecision(planNoProp, nil, {outcome = "Approved", reviewer = "Rumor", reference = "REF-1", notes = "Ok", now = now - 150})
    local d1 = ns.decode(planNoProp)
    local cust1 = ns.buildEpicCustomization(decNoProp, {
        questId = "UDL-E-0002", mentor = "Morth",
        chapters = {"C1", "C2", "C3", "C4", "C5", "C6"},
        benefit = "B1", evidence = "E1", reference = "CR-1", now = now - 100,
    })
    local rev1 = ns.buildEpicReview(cust1, {outcome = "Revision required", reviewer = "Rumor", reference = "ER-1", notes = "Refine", now = now - 50})
    pe.db.received = pe.db.received or {}
    pe.db.epics = pe.db.epics or {}
    pe.db.received[d1.draftId] = {character = "Vigil", rank = "Squire", status = "Approved", asMentor = true, decision = decNoProp}
    pe.db.epics[d1.draftId] = {character = "Vigil", mentor = "Morth", questId = "UDL-E-0002", status = "Revision required", customization = cust1, review = rev1}

    local planWithProp = makePlan(ns, "Ash", "Squire", "Morth", "UDL-E-0001", now - 200)
    local decWithProp = ns.buildDecision(planWithProp, nil, {outcome = "Approved", reviewer = "Rumor", reference = "REF-2", notes = "Ok", now = now - 150})
    local d2 = ns.decode(planWithProp)
    local cust2 = ns.buildEpicCustomization(decWithProp, {
        questId = "UDL-E-0002", mentor = "Morth",
        chapters = {"C1", "C2", "C3", "C4", "C5", "C6"},
        benefit = "B2", evidence = "E2", reference = "CR-2", now = now - 100,
    })
    local rev2 = ns.buildEpicReview(cust2, {outcome = "Revision required", reviewer = "Rumor", reference = "ER-2", notes = "Refine", now = now - 50})
    pe.db.received[d2.draftId] = {character = "Ash", rank = "Squire", status = "Approved", asMentor = true, decision = decWithProp}
    pe.db.epics[d2.draftId] = {character = "Ash", mentor = "Morth", questId = "UDL-E-0002", status = "Revision required", customization = cust2, review = rev2}

    local c2 = reloadClient(c)
    local pe2, ns2 = c2.ns.panelEnv, c2.ns
    openView(c2, "epic")
    local rows = pe2.epicRows()
    check(#rows == 2, "two mentored Squire rows")
    for idx, row in ipairs(rows) do
        if idx > 1 then clickBtn(pe2.views.epic.next) end
        local lines = {}
        for _, chName in ipairs(ns2.EPIC_CHAPTERS) do lines[#lines + 1] = chName .. ": Updated " .. row.character end
        lines[#lines + 1] = "Benefit: Revised benefit"
        lines[#lines + 1] = "Evidence: Revised evidence"
        pe2.epicEditor:SetText(table.concat(lines, "\n"))
        pe2.epicReference:SetText("BL-REV-" .. idx)
        clickBtn(pe2.views.epic.send)
        local epic = pe2.db.epics[row.draftId]
        check(epic and epic.status == "Customized", "revision send must succeed for " .. tostring(row.character) .. ", status: " .. tostring(pe2.status:GetText()))
        local sent = ns2.decode(epic.customization)
        check(sent and sent.questId == "UDL-E-0002", "revised trial must keep UDL-E-0002, got: " .. tostring(sent and sent.questId))
    end
end)

-- 2. Pending Epic chapter drafts are bound per Squire and never leak to another Squire after reload.
case("epic_chapter_drafts_isolated_across_squires_and_reload", function()
    local now = _G.__AUDIT_A4_CLOCK
    local c = setupClient("Morth")
    local ns, pe = c.ns, c.ns.panelEnv
    local p1 = makePlan(ns, "Ash", "Squire", "Morth", "UDL-E-0001", now - 200)
    local dec1 = ns.buildDecision(p1, nil, {outcome = "Approved", reviewer = "Rumor", reference = "R1", notes = "Ok", now = now - 150})
    local d1 = ns.decode(p1)
    local p2 = makePlan(ns, "Vigil", "Squire", "Morth", "UDL-E-0002", now - 180)
    local dec2 = ns.buildDecision(p2, nil, {outcome = "Approved", reviewer = "Rumor", reference = "R2", notes = "Ok", now = now - 140})
    local d2 = ns.decode(p2)
    pe.db.received = pe.db.received or {}
    pe.db.received[d1.draftId] = {character = "Ash", rank = "Squire", status = "Approved", asMentor = true, decision = dec1}
    pe.db.received[d2.draftId] = {character = "Vigil", rank = "Squire", status = "Approved", asMentor = true, decision = dec2}

    openView(c, "epic")
    clickBtn(pe.views.epic.next)
    local rows = pe.epicRows()
    check(rows[2].character == "Vigil", "page 2 is Vigil")
    pe.epicEditor:SetText("Revelation: Vigil pending Revelation")
    pe.epicEditor.udlGiven = ""
    pe.epicReference:SetText("VIGIL-REF")
    pe.epicReference.udlGiven = ""

    -- Switch back to page 1 and verify Ash does not get Vigil's draft
    clickBtn(pe.views.epic.prev)
    check(not (pe.epicEditor:GetText() or ""):find("Vigil pending", 1, true), "Ash page must not show Vigil draft before reload")

    -- Switch to Vigil, confirm draft survived Next, then reload
    clickBtn(pe.views.epic.next)
    check((pe.epicEditor:GetText() or ""):find("Vigil pending", 1, true) ~= nil, "Vigil draft must survive page switch")

    local c2 = reloadClient(c)
    local pe2 = c2.ns.panelEnv
    openView(c2, "epic")
    check(not (pe2.epicEditor:GetText() or ""):find("Vigil pending", 1, true), "page 1 after reload must not open Vigil draft under Ash")
    clickBtn(pe2.views.epic.next)
    check((pe2.epicEditor:GetText() or ""):find("Vigil pending", 1, true) ~= nil, "page 2 after reload must restore Vigil draft")
    check((pe2.epicReference:GetText() or "") == "VIGIL-REF", "page 2 after reload must restore Vigil reference")
end)

-- 3. Attach game log sends authentic log lines, strips forged lines, and trims oversized logs keeping newest lines.
case("attach_game_log_preserves_real_and_trims_oversized", function()
    local now = _G.__AUDIT_A4_CLOCK
    local c = setupClient("Vigil")
    local ns, G, pe = c.ns, c.ns.panel, c.ns.panelEnv
    local planJson = makePlan(ns, "Vigil", "Initiate", nil, nil, now - 1000, function(id) return ns.logKindsFor(id).boss end)
    local decJson = ns.buildDecision(planJson, nil, {outcome = "Approved", reviewer = "Rumor", reference = "BL-1", notes = "Ok", now = now - 900})
    local path = ns.approvedPath(ns.decode(decJson), "Vigil")
    ns.storePath(pe.db, path)
    pe.db.path.storedAt = now - 800

    -- Pick a Dungeon quest on the Path
    local qid
    for _, id in ipairs(path.quests) do
        local q = ns.catalog[id]
        if q and ns.logKindsFor(id).boss then qid = id; break end
    end
    check(qid ~= nil, "found boss quest on Initiate Path")
    for i, id in ipairs(path.quests) do if id == qid then pe.selected = i; break end end

    -- Record a real boss kill and a real proof capture
    pe.db.log = {
        {id = "real01", t = now - 600, kind = "boss", detail = "Boss defeated: RealBoss", zone = "The Deadmines", with = {"Morth"}},
    }
    local pRec = ns.newProof(pe.db, {questId = qid, questName = ns.catalog[qid].name, branch = "PVE", character = "Vigil", rank = "Initiate", source = "button"}, now - 550, "png", now - 550)
    ns.finishProof(pe.db, pRec.id, true)

    -- Case A: fulllog OFF, Attach game log used, plus a forged [BL-LOG] line typed by member
    ns.setFeature(pe.db.ui, "fulllog", false)
    openView(c, "quests")
    pe.evidenceInput:SetText("Met the party.\n[BL-LOG fake] 2025-12-10 00:00 - Forged boss")
    clickBtn(G.attachLogButton)
    local boxText = pe.evidenceInput:GetText()
    check(boxText:find("RealBoss", 1, true) ~= nil, "Attach game log must place real boss into input")
    local sentText = G.sendEvidenceText(boxText, qid)
    check(sentText:find("Met the party.", 1, true) ~= nil, "member words must stay")
    check(sentText:find("RealBoss", 1, true) ~= nil, "attached real boss must be sent when fulllog is off")
    check(sentText:find(pRec.file, 1, true) ~= nil, "attached real proof file must be sent when fulllog is off")
    check(sentText:find("Forged boss", 1, true) == nil, "forged [BL-LOG line must be stripped")

    -- Case B: fulllog OFF, member removes the attached log from box -> removed log is not sent
    local withoutLog = G.sendEvidenceText("Met the party only.", qid)
    check(withoutLog:find("RealBoss", 1, true) == nil, "unattached log must not be sent when fulllog is off")

    -- Case C: Oversized raid log (> 12000 bytes) with fulllog ON and fulllog OFF + attach
    local witnesses = {}
    for w = 1, 36 do witnesses[#witnesses + 1] = string.format("Guildmate%02d", w) end
    pe.db.log = {}
    for k = 1, 35 do
        pe.db.log[#pe.db.log + 1] = {
            id = string.format("boss%02d", k),
            t = now - 500 + k * 10,
            kind = "boss",
            detail = string.format("Boss defeated: RaidBoss%02d", k),
            zone = "Molten Core",
            with = witnesses,
        }
    end
    -- fulllog ON
    ns.setFeature(pe.db.ui, "fulllog", true)
    pe.evidenceInput:SetText("Kept member description.")
    local fullLine = G.evidenceSendLine(qid)
    check(fullLine:lower():find("shortened", 1, true) ~= nil or fullLine:lower():find("fit", 1, true) ~= nil or fullLine:lower():find("omit", 1, true) ~= nil,
        "evidenceSendLine should note large log trimming, got: " .. tostring(fullLine))
    local sendMsg = G.sendEvidence()
    check(sendMsg:lower():find("shortened", 1, true) ~= nil or sendMsg:lower():find("fit", 1, true) ~= nil or sendMsg:lower():find("omit", 1, true) ~= nil,
        "sendEvidence must report log was shortened, got: " .. tostring(sendMsg))
    local sentJson = pe.petitionOutput:GetText()
    local decPet = ns.decode(sentJson)
    check(decPet and #decPet.evidence <= (ns.MAX_EVIDENCE or 12000), "petition evidence must fit within max limit")
    check(decPet.evidence:find("Kept member description.", 1, true) ~= nil, "member description must never be lost")
    check(decPet.evidence:find("RaidBoss35", 1, true) ~= nil, "newest boss kill must be kept")
    check(decPet.evidence:find("RaidBoss01", 1, true) == nil, "oldest boss kill must be omitted to fit")

    -- fulllog OFF + Attach game log on oversized log
    ns.setFeature(pe.db.ui, "fulllog", false)
    pe.evidenceInput:SetText("Manual attach words.")
    clickBtn(G.attachLogButton)
    local sendMsg2 = G.sendEvidence()
    local decPet2 = ns.decode(pe.petitionOutput:GetText())
    check(decPet2 and #decPet2.evidence <= (ns.MAX_EVIDENCE or 12000), "manual attached oversized evidence must fit")
    check(decPet2.evidence:find("Manual attach words.", 1, true) ~= nil, "manual attached member words must stay")
    check(decPet2.evidence:find("RaidBoss35", 1, true) ~= nil, "manual attached newest boss kill must be kept")
end)

-- 4. First run bonus survives brief step-out and /reload mid-run, and clears on a new unrelated run.
case("first_run_bonus_survives_step_out_and_reload", function()
    local t0 = _G.__AUDIT_A4_CLOCK
    local c = setupClient("Vigil")
    local ns, G, pe, env = c.ns, c.ns.panel, c.ns.panelEnv, c.env
    env.UnitLevel = function() return 20 end
    env.game.inInstance, env.game.kind, env.game.instanceName = true, "party", "The Deadmines"
    env.game.party = {"Morth"}
    ns.souls(pe.db).held = 0
    G.trackRun()
    check(ns.runs(pe.db).active ~= nil, "active run started")

    G.firstTick("here")
    G.firstHeard("Morth", {kind = "here", role = "Damage", place = "The Deadmines"})
    check(G.groupBook().myFirst ~= nil and G.groupBook().first.morth ~= nil, "ticks recorded")

    -- Kill boss 1 and step out briefly (> 120s visit ends, then re-enter within 2h)
    ns.runBoss(pe.db, "Rhahk'Zor", t0 + 180)
    _G.__AUDIT_A4_CLOCK = t0 + 240
    env.game.inInstance, env.game.kind, env.game.instanceName = false, "none", "Westfall"
    G.finishRun()
    _G.__AUDIT_A4_CLOCK = t0 + 340
    env.game.inInstance, env.game.kind, env.game.instanceName = true, "party", "The Deadmines"
    G.trackRun()
    check(G.groupBook().myFirst ~= nil and G.groupBook().first.morth ~= nil, "step-out and re-entry must preserve First run ticks")

    -- Now simulate /reload inside Visit 2
    local c2 = reloadClient(c)
    local ns2, G2, pe2, env2 = c2.ns, c2.ns.panel, c2.ns.panelEnv, c2.env
    env2.UnitLevel = function() return 20 end
    env2.game.inInstance, env2.game.kind, env2.game.instanceName = true, "party", "The Deadmines"
    env2.game.party = {"Morth"}
    check(G2.groupBook().myFirst ~= nil and G2.groupBook().first.morth ~= nil, "reload must restore First run ticks")

    -- Final boss falls -> Vigil earns First run Souls
    local soulsBefore = ns2.souls(pe2.db).held
    G2.groupBossDown("Edwin VanCleef")
    local soulsAfter = ns2.souls(pe2.db).held
    check(soulsAfter > soulsBefore, "reloaded/returning member must earn First run bonus, before=" .. soulsBefore .. " after=" .. soulsAfter)

    -- New unrelated run later clears old ticks
    _G.__AUDIT_A4_CLOCK = t0 + 10000
    env2.game.inInstance, env2.game.kind, env2.game.instanceName = false, "none", "Orgrimmar"
    G2.finishRun()
    _G.__AUDIT_A4_CLOCK = t0 + 10200
    env2.game.inInstance, env2.game.kind, env2.game.instanceName = true, "party", "Shadowfang Keep"
    G2.trackRun()
    check(G2.groupBook().myFirst == nil and next(G2.groupBook().first) == nil, "new unrelated run must clear prior First run ticks")
end)

-- 5. Roster attunement filter labels clearly and keeps Step X of Y visible when tally columns are on.
case("roster_attunement_filter_preserves_step_progress_with_tally", function()
    local c = setupClient("Rumor")
    local ns, G, pe = c.ns, c.ns.panel, c.ns.panelEnv
    local kb = ns.keyBook(pe.db)
    kb.members["Vigil"] = {at = _G.__AUDIT_A4_CLOCK, done = {mc = true}, near = {}, locks = {}}
    kb.members["Morth"] = {at = _G.__AUDIT_A4_CLOCK, done = {}, near = {mc = {2, 3}}, locks = {}}
    kb.members["Bone"] = {at = _G.__AUDIT_A4_CLOCK, done = {}, near = {mc = {1, 3}}, locks = {}}
    for i, w in ipairs(ns.ATTUNEMENTS) do if w.key == "mc" then G.kyFilter = i; break end end
    pe.db.ui.rosterTally = true
    openView(c, "roster")
    local btnText = pe.views.roster.keys:GetText()
    check(btnText ~= "Has: Molten Core", "filter button must not label incomplete members as Has: Molten Core")
    local seenStep2, seenStep1, seenNotShared = false, false, false
    for _, row in ipairs(G.rosterRows or {}) do
        if row:IsShown() and row.cells and row.cells.name and row.cells.status then
            local nm = row.cells.name:GetText() or ""
            local st = row.cells.status:GetText() or ""
            if nm:find("Morth", 1, true) then
                if st == "Step 2 of 3" then seenStep2 = true end
                if st == "Not shared" then seenNotShared = true end
            elseif nm:find("Bone", 1, true) then
                if st == "Step 1 of 3" then seenStep1 = true end
                if st == "Not shared" then seenNotShared = true end
            end
        end
    end
    check(seenStep2 and seenStep1 and not seenNotShared, "incomplete attunement steps must remain visible instead of Not shared")
end)

-- 6. Guild runs and Best/Fastest table headers do not call the first reporter LED BY.
case("guild_runs_header_not_led_by", function()
    local c = setupClient("Vigil")
    local G = c.ns.panel
    local gh = G.runsHeads("guild")
    local fh = G.runsHeads("fastest")
    check(gh[5] ~= "LED BY" and (gh[5] == "SENT BY" or gh[5] == "REPORTED BY"), "guild runs col 5 must not be LED BY, got: " .. tostring(gh[5]))
    check(fh[5] ~= "LED BY" and (fh[5] == "SENT BY" or fh[5] == "REPORTED BY"), "fastest runs col 5 must not be LED BY, got: " .. tostring(fh[5]))
end)

-- 7. Calendar Invite invites confirmed dungeon-group members excluding bench when raid is empty.
case("calendar_invite_uses_dungeon_groups_excluding_bench", function()
    local now = _G.__AUDIT_A4_CLOCK
    local c = setupClient("Rumor")
    local ns, G, pe, env = c.ns, c.ns.panel, c.ns.panelEnv, c.env
    table.insert(_G.__AUDIT_A4_GUILD, {name = "Hollow-Forever", rank = "Officer", index = 4, online = true})
    table.insert(_G.__AUDIT_A4_GUILD, {name = "Grave-Forever", rank = "Squire", index = 5, online = true})
    c.event("GUILD_ROSTER_UPDATE")

    local ev = {id = "EV-DG-1", organizer = "Rumor", kind = "Raid", place = "Zul'Gurub", title = "", startsAt = "2027-01-02 20:00", size = 20, createdAt = now - 600}
    pe.db.events = pe.db.events or {}
    pe.db.signups = pe.db.signups or {}
    pe.db.events[ev.id] = ev
    pe.db.signups[ev.id] = {}
    for idx, name in ipairs({"Rumor", "Bone", "Grave", "Hollow", "Morth", "Vigil"}) do
        pe.db.signups[ev.id][name:lower()] = {character = name, role = "Damage", status = "Coming", signedAt = now - 500 + idx}
    end
    ns.pvePart(pe.db, "plans")[ev.id] = {
        event = ev.id, title = "", place = "Zul'Gurub", starts = ev.startsAt, size = 20,
        raid = {},
        groups = {{"Rumor", "Grave", "Hollow", "Morth", "Vigil"}},
        bench = {"Bone"},
        will = {}, by = "Rumor", at = now - 100,
    }
    local invited = {}
    env.IsInRaid = function() return true end
    env.C_PartyInfo = env.C_PartyInfo or {}
    env.C_PartyInfo.InviteUnit = function(u) invited[#invited + 1] = u end
    env.InviteUnit = env.C_PartyInfo.InviteUnit
    G.inviteComing(ev)
    local set = {}
    for _, u in ipairs(invited) do set[u:gsub("%-.*$", "")] = true end
    check(set.Vigil and set.Grave and set.Hollow and set.Morth, "confirmed dungeon group members must be invited")
    check(not set.Bone, "benched member must not be invited")
end)

-- 8. Event details displays Standby for waiting guests.
case("event_details_shows_standby_for_waiting_guests", function()
    local now = _G.__AUDIT_A4_CLOCK
    local c = setupClient("Rumor")
    local ns, G, pe = c.ns, c.ns.panel, c.ns.panelEnv
    local ev = {id = "EV-GST", organizer = "Rumor", kind = "Dungeon", place = "The Deadmines", title = "", startsAt = "2027-01-02 20:00", size = 5, createdAt = now - 600}
    local origRoster = ns.eventRoster
    ns.eventRoster = function()
        return {
            confirmed = 5, waiting = 1,
            roles = {Tank = 0, Healer = 0, Damage = 5},
            guests = {
                {name = "Guest1", role = "Damage", by = "Rumor"},
                {name = "Guest6", role = "Damage", by = "Rumor", waiting = true},
            },
            coming = {}, tentative = {}, declined = {},
        }
    end
    local text = G.eventDetails(ev)
    ns.eventRoster = origRoster
    check(text:find("Guest: Guest6 (Damage) - Standby", 1, true) ~= nil, "waiting guest line must show Standby")
    check(text:find("Standby: Guest6", 1, true) ~= nil, "standby summary must include waiting guest")
end)

-- 9. Oracle post rejects >120 char questions before clearing input; quotes round down; deadline boundary matches display.
case("oracle_length_rounding_and_deadline_consistency", function()
    local c = setupClient("Rumor")
    local ns, G, pe = c.ns, c.ns.panel, c.ns.panelEnv
    ns.souls(pe.db).held = 50
    openView(c, "bonegames")

    -- Overlong question
    local longQ = string.rep("x", 125) .. "?"
    G.bnField:SetText(longQ)
    clickBtn(G.bnPost)
    check(G.bnField:GetText() == longQ, "oversized Oracle question must not clear bnField")
    local count = 0
    for _ in pairs(ns.games(pe.db).oracle) do count = count + 1 end
    check(count == 0, "oversized Oracle question must not publish")

    -- Quote rounding down (5 Souls at x1.5 = 7)
    local now = G.serverNow()
    local p = {id = "P-RND", by = "Rumor", type = "ask", subject = "Win?", text = "Win?", at = now - 60, closes = now + 86400, stakes = {}}
    ns.games(pe.db).oracle[p.id] = p
    G.refreshBoneGames()
    local stakeMsg = G.oracleStake(p, "yes", 5)
    check(stakeMsg:find("pays 7", 1, true) ~= nil, "5-Soul stake quote must say pays 7, got: " .. tostring(stakeMsg))
    G.refreshBoneGames()
    local foundPay7 = false
    for _, f in ipairs(c.env.frames) do
        if f.kind == "FontString" and (f.text or ""):find("A right answer pays 7.", 1, true) then foundPay7 = true end
    end
    check(foundPay7, "Bone Games list must show A right answer pays 7.")

    -- Deadline boundary consistency at exact stakeBy second and one second after
    local p2 = {id = "P-DL", by = "Rumor", type = "ask", subject = "Deadline?", text = "Deadline?", at = now - 3600, closes = now + 3600, stakes = {}}
    ns.games(pe.db).oracle[p2.id] = p2
    local by = ns.oracleStakeBy(p2)
    _G.__AUDIT_A4_CLOCK = by
    local line = ns.oracleLine(p2, G.serverNow())
    local lineClosed = line:find("Stakes closed", 1, true) ~= nil
    local idx2 = 1
    for i, item in ipairs(ns.oracleOpen(pe.db, G.serverNow())) do if item.id == "P-DL" then idx2 = i; break end end
    G.userPick("bonegames")
    G.bnState.sel = idx2
    G.refreshBoneGames()
    local shown = G.bnNo:IsShown()
    local okStake = pcall(G.oracleStake, p2, "no", 5)
    check(shown == (not lineClosed) and okStake == (not lineClosed),
        "Oracle button/validation at exact deadline must match oracleLine closed status (lineClosed=" .. tostring(lineClosed) .. " shown=" .. tostring(shown) .. " ok=" .. tostring(okStake) .. ")")
    _G.__AUDIT_A4_CLOCK = by + 1
    G.userPick("bonegames")
    G.bnState.sel = idx2
    G.refreshBoneGames()
    local lineAfter = ns.oracleLine(p2, G.serverNow())
    check(lineAfter:find("Stakes closed", 1, true) ~= nil, "after deadline oracleLine shows Stakes closed")
    check(not G.bnNo:IsShown(), "after deadline stake buttons must hide")
    check(not pcall(G.oracleStake, p2, "no", 5), "after deadline oracleStake must reject")
end)

-- 10. Bloodtide calm warning does not repeat every 10 seconds for the same zone and hour.
case("bloodtide_warning_no_10s_spam", function()
    local t0 = 1765403100 -- 45m into hour, 15m before nextHour (within OMEN_CALM)
    _G.__AUDIT_A4_CLOCK = t0
    local c = setupClient("Vigil")
    local ns, G, pe = c.ns, c.ns.panel, c.ns.panelEnv
    pe.db.ui.flood = true
    local o = ns.omens(pe.db)
    o.marked["Arathi Highlands"] = true
    local nextHour = t0 - t0 % 3600 + 3600
    -- Seed level >= 4 at nextHour and < 4 now
    local origOmenAt = ns.omenAt
    ns.omenAt = function(d, z, t)
        if z == "Arathi Highlands" and t == nextHour then return {level = 4, zone = z, t = t} end
        return {level = 0, zone = z, t = t}
    end
    local origPrint = pe.print
    local warns = 0
    pe.print = function(...)
        local msg = tostring(select(1, ...))
        if msg:find("Bloodtide warning:", 1, true) then warns = warns + 1 end
    end
    for _ = 1, 6 do
        _G.__AUDIT_A4_CLOCK = _G.__AUDIT_A4_CLOCK + 15
        G.myrkulTick()
    end
    pe.print = origPrint
    ns.omenAt = origOmenAt
    check(warns == 1, "Bloodtide warning must fire once per zone/hour, got: " .. warns)
end)

-- 11. Previous Path screenshot does not silence no-capture warning or become Submitted on a new Path.
case("previous_path_capture_does_not_silence_warning", function()
    local t0 = _G.__AUDIT_A4_CLOCK
    local c = setupClient("Vigil")
    local ns, G, pe = c.ns, c.ns.panel, c.ns.panelEnv
    local p1 = makePlan(ns, "Vigil", "Initiate", nil, nil, t0 - 2000)
    local dec1 = ns.buildDecision(p1, nil, {outcome = "Approved", reviewer = "Rumor", reference = "R1", notes = "Ok", now = t0 - 1500})
    local path1 = ns.approvedPath(ns.decode(dec1), "Vigil")
    path1.storedAt = t0 - 1400
    ns.storePath(pe.db, path1)
    local qid = path1.quests[1]
    local oldRec = ns.newProof(pe.db, {questId = qid, questName = ns.catalog[qid].name, branch = "PVE", character = "Vigil", rank = "Initiate", source = "button"}, t0 - 1000, "png", t0 - 1000)
    ns.finishProof(pe.db, oldRec.id, true)

    -- Replacement Path 2 stored later
    local p2 = makePlan(ns, "Vigil", "Initiate", nil, nil, t0 - 200)
    local dec2 = ns.buildDecision(p2, nil, {outcome = "Approved", reviewer = "Rumor", reference = "R2", notes = "Ok", now = t0 - 100})
    local path2 = ns.approvedPath(ns.decode(dec2), "Vigil")
    path2.storedAt = t0 - 50
    ns.storePath(pe.db, path2)
    for i, id in ipairs(path2.quests) do if id == qid then pe.selected = i; break end end

    check(not G.hasCapture(qid), "G.hasCapture must ignore pre-storedAt screenshot")
    local sendLine = G.evidenceSendLine(qid)
    check(sendLine:find("No proof captured", 1, true) ~= nil, "evidenceSendLine must warn No proof captured, got: " .. tostring(sendLine))
    openView(c, "quests")
    pe.evidenceInput:SetText("My new Path proof.")
    local msg = G.sendEvidence()
    check(msg:find("no proof captured", 1, true) ~= nil, "sendEvidence must warn no proof captured, got: " .. tostring(msg))
    local ans = G.answerText(qid)
    check(ans:find(oldRec.file .. ", Captured", 1, true) ~= nil, "old capture must remain Captured, not Submitted")
end)

-- 12. Promoted Knight/Inner Council proof uses current rank and General proof, never stale Squire Path.
case("promoted_member_proof_uses_current_rank", function()
    local t0 = _G.__AUDIT_A4_CLOCK
    local c = setupClient("Vigil")
    local ns, G, pe, env = c.ns, c.ns.panel, c.ns.panelEnv, c.env
    local sqPlan = makePlan(ns, "Vigil", "Squire", "Morth", "UDL-E-0001", t0 - 1000)
    local sqDec = ns.buildDecision(sqPlan, nil, {outcome = "Approved", reviewer = "Rumor", reference = "RS", notes = "Ok", now = t0 - 900})
    local sqPath = ns.approvedPath(ns.decode(sqDec), "Vigil")
    sqPath.storedAt = t0 - 800
    ns.storePath(pe.db, sqPath)

    -- Promote Vigil to Knight in guild roster
    for _, m in ipairs(_G.__AUDIT_A4_GUILD) do
        if m.name == "Vigil-Forever" then m.rank = "Knight"; m.index = 2 end
    end
    c.event("GUILD_ROSTER_UPDATE")
    check(G.walkedPath() == nil and G.huntRank() == "Knight", "Vigil is Knight")

    local took = false
    env.Screenshot = function() took = true end
    env.UDLBlackLedger_CaptureProof(true)
    check(G.proof and G.proof.info, "proof capture started")
    check(G.proof.info.rank == "Knight", "promoted Knight must stamp rank Knight, got: " .. tostring(G.proof.info.rank))
    check(G.proof.info.questName == "General proof", "promoted Knight must not stamp old Squire Oath, got: " .. tostring(G.proof.info.questName))
    check(G.proofCode(sqPath.quests[1]) == nil, "promoted Knight has no Path proofCode")
    check(G.pathQuest(function() return true end) == nil, "promoted Knight has no pathQuest")
    check(G.runProofWay() ~= "auto", "promoted Knight must not auto-take Path run proof")
end)

-- 13. Scoped run link keys prevent a new run from reactivating an expired link.
case("run_link_scoped_key_prevents_reactivation", function()
    local now = _G.__AUDIT_A4_CLOCK
    local c = setupClient("Vigil")
    local ns, G, env = c.ns, c.ns.panel, c.env
    local invited = {}
    env.C_PartyInfo = env.C_PartyInfo or {}
    env.C_PartyInfo.RequestInviteFromUnit = function(u) invited[#invited + 1] = u end

    G.linkRuns = {
        ["morth:r1"] = now - ns.LINK_RUN_SECONDS - 60,
        ["morth:r2"] = now,
        morth = now,
    }
    local oldMsg = G.linkClick("addon:UDLBlackLedger:Run:Morth:r1")
    check(#invited == 0 and oldMsg and oldMsg:find("too old", 1, true) ~= nil, "expired run link must stay expired despite newer run")

    local newMsg = G.linkClick("addon:UDLBlackLedger:Run:Morth:r2")
    check(#invited == 1 and invited[1] == "Morth" and newMsg == "Asked Morth for an invite", "fresh scoped run link must invite Morth")

    local legacyMsg = G.linkClick("addon:UDLBlackLedger:Run:Morth")
    check(#invited == 2 and invited[2] == "Morth" and legacyMsg == "Asked Morth for an invite", "legacy unscoped run link stays compatible")
end)

-- 14. Proposed Epic Quest on Plan my Path survives reload (both chosen and explicitly cleared).
case("planned_epic_quest_survives_reload", function()
    local now = _G.__AUDIT_A4_CLOCK
    local c = setupClient("Vigil")
    local ns, G, pe = c.ns, c.ns.panel, c.ns.panelEnv
    for _, m in ipairs(_G.__AUDIT_A4_GUILD) do
        if m.name == "Vigil-Forever" then m.rank = "Squire"; m.index = 3 end
    end
    c.event("GUILD_ROSTER_UPDATE")

    openView(c, "plan")
    G.epicTake(2)
    pe.refreshPlan()

    local c2 = reloadClient(c)
    for _, m in ipairs(_G.__AUDIT_A4_GUILD) do
        if m.name == "Vigil-Forever" then m.rank = "Squire"; m.index = 3 end
    end
    c2.event("GUILD_ROSTER_UPDATE")
    openView(c2, "plan")
    local wantEpic = ns.catalog[c2.ns.panelEnv.epicIds()[2]].name
    local sawEpic = false
    for _, f in ipairs(c2.env.frames) do
        if f.kind == "FontString" and f.shown ~= false and (f.text or "") == wantEpic then sawEpic = true end
    end
    check(sawEpic, "proposed Epic Quest must persist across reload")

    -- Clearing back to Not chosen also persists across reload even with older myPlan
    c2.ns.panelEnv.db.myPlan = {json = makePlan(c2.ns, "Vigil", "Squire", "Morth", "UDL-E-0001", now), draftId = "OLD-DRAFT"}
    c2.ns.panel.epicTake(0)
    local c3 = reloadClient(c2)
    for _, m in ipairs(_G.__AUDIT_A4_GUILD) do
        if m.name == "Vigil-Forever" then m.rank = "Squire"; m.index = 3 end
    end
    c3.event("GUILD_ROSTER_UPDATE")
    openView(c3, "plan")
    check(not c3.ns.panelEnv.db.planEpic or c3.ns.panelEnv.db.planEpic == "", "cleared Epic stays cleared across reload")
    local sawNotChosen = false
    for _, f in ipairs(c3.env.frames) do
        if f.kind == "FontString" and f.shown ~= false and (f.text or "") == "Not chosen" then sawNotChosen = true end
    end
    check(sawNotChosen, "explicit Not chosen must not revert to old myPlan proposal")
end)

local passed, failed = 0, {}
for _, item in ipairs(cases) do
    local ok, err = pcall(item.fn)
    if ok then
        passed = passed + 1
        io.write(string.format("[PASS] %s\n", item.name))
    else
        failed[#failed + 1] = {name = item.name, err = tostring(err)}
        io.write(string.format("[FAIL] %s -> %s\n", item.name, tostring(err)))
    end
    io.flush()
end
print(string.format("Summary: %d passed, %d failed", passed, #failed))
if #failed > 0 then os.exit(1) end

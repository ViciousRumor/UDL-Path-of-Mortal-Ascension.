-- Run with Lua 5.1 from the repository root.
-- Regression checks for list selection, row clicks, pooled row buttons,
-- and draft isolation across Guild, Order, Path, and People screens.
-- Synthetic guild data only.

local h = assert(io.open("tests/addon/panel.lua", "rb"))
local source = h:read("*a"):gsub("\r\n", "\n")
h:close()
local cut = assert(source:find("local vigil, morth, rumor = newClient", 1, true))

local clock = 1765400000
_G.__AUDIT_LIST_CLOCK = clock
local head = source:sub(1, cut - 1)
head = head:gsub("local clock = 1765400000", "local function getClock() return _G.__AUDIT_LIST_CLOCK end")
head = head:gsub("env%.date, env%.time = os%.date, function%(%) return clock end",
    "env.date = os.date\n    env.time = function(t) return t and os.time(t) or getClock() end\n    env.GetTime = getClock")
head = head:gsub("local guild = %b{}", function(block)
    return "_G.__AUDIT_LIST_GUILD = " .. block:sub(15) .. "\nlocal guild = _G.__AUDIT_LIST_GUILD"
end, 1)

local newClient = assert(loadstring(head .. "\nreturn newClient"))()

local function check(ok, msg)
    if not ok then error(tostring(msg or "check failed"), 2) end
end

local function addMember(name, rank, index)
    table.insert(_G.__AUDIT_LIST_GUILD, {name = name .. "-Forever", rank = rank, index = index, online = true})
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
    if key == "calendar" then
        G.buildCalendarGrid()
        while #(G.calCells or {}) < 42 do G.calendarBatch() end
        pe.refresh()
    end
    G.refreshedAt = _G.__AUDIT_LIST_CLOCK
end

local function clickBtn(b)
    assert(b and b.scripts and b.scripts.OnClick, "button missing OnClick")
    b.scripts.OnClick(b)
end

local function typeText(box, text)
    box:SetText(text)
    box.udlGiven = ""
end

local function findBtn(c, text)
    for _, f in ipairs(c.env.frames) do
        if f.kind == "Button" and f.text == text then return f end
    end
end

local function deliver(c, from, json)
    local pe = c.ns.panelEnv
    c.ns.receive(pe.db, json, from .. "-Forever", c.name, pe.roster)
end

local function makePlan(ns, char, rank, mentor)
    local picks, perBranch, legacy = {}, {0, 0, 0}, 0
    local legacyNeed = rank == "Initiate" and 3 or 5
    local pool = ns.pickable(rank)
    local picked = {}
    local function take(want)
        for _, id in ipairs(pool) do
            local q = ns.catalog[id]
            if not picked[id] and #picks < 15 and want(q) then
                picked[id] = true
                picks[#picks + 1] = id
                local b = ns.branchOf(q.activity)
                perBranch[b] = perBranch[b] + 1
                if q.activity == "Legacy" then legacy = legacy + 1 end
            end
        end
    end
    take(function(q) return q.activity == "Legacy" and legacy < legacyNeed end)
    take(function(q) local b = ns.branchOf(q.activity) return perBranch[b] < 4 end)
    take(function() return true end)
    local electives, sum, added = {}, 0, {}
    local need = rank == "Initiate" and 200 or 275
    for _ = 1, 10 do
        for _, id in ipairs(ns.questsFor(rank, "Elective")) do
            if sum < need and not added[id] then
                added[id] = true
                if ns.treeValid(rank, added) then electives[#electives + 1] = id; sum = sum + ns.catalog[id].favor else added[id] = nil end
            end
        end
    end
    return ns.buildPlan({rank = rank, character = char, mentor = mentor, epic = rank == "Squire" and "UDL-E-0001" or nil, picks = picks, electives = electives})
end

local function makePetition(ns, planJson, questId, ev)
    local dec = ns.buildDecision(planJson, nil, {outcome = "Approved", reviewer = "Rumor", reference = "BL-REF"})
    local path = ns.approvedPath(ns.decode(dec), ns.decode(planJson).character)
    return ns.exportPetition(ns.petition(path, questId, ev or "Proof text"))
end

local cases = {}
local function case(name, fn)
    cases[#cases + 1] = {name = name, fn = fn}
end

addMember("Alder", "Recruit", 5)
addMember("Bramble", "Initiate", 4)
addMember("Cinder", "Squire", 3)
addMember("Aaron", "Squire", 3)

local rumor = setupClient("Rumor")
local hollow = setupClient("Hollow")
local morth = setupClient("Morth")
local vigil = setupClient("Vigil")
local bone = setupClient("Bone")

-- 1. Calendar: incoming earlier event keeps selection and day, unrefreshed Coming signs up for shown event, double-click Cancel cancels only one.
case("calendar_selection_and_cancel_guard", function()
    local ns, pe = vigil.ns, vigil.ns.panelEnv
    pe.db.events, pe.db.signups = {}, {}
    pe.db.ui.showCancelled = false
    _G.__AUDIT_LIST_CLOCK = _G.__AUDIT_LIST_CLOCK + 2
    local eLater = ns.buildEvent({organizer = "Rumor", kind = "Other", place = "Elwynn Forest", title = "Later Event", startsAt = "2026-12-18 20:00", size = 5, now = "2026-12-11 20:00"})
    local idLater = ns.decode(eLater).id
    deliver(vigil, "Rumor", eLater)
    openView(vigil, "calendar")
    pe.G.event = 1
    pe.refresh()

    local eEarly = ns.buildEvent({organizer = "Hollow", kind = "Other", place = "Durotar", title = "Earlier Event", startsAt = "2026-12-13 20:00", size = 5, now = "2026-12-11 20:00"})
    local idEarly = ns.decode(eEarly).id
    deliver(vigil, "Hollow", eEarly)
    pe.refresh()
    check(pe.G.calDay == "2026-12-18", "calendar day must stay on selected event after earlier event arrives: " .. tostring(pe.G.calDay))
    clickBtn(pe.views.calendar.decline)
    local laterMine = pe.db.signups[idLater] and pe.db.signups[idLater].vigil
    local earlyMine = pe.db.signups[idEarly] and pe.db.signups[idEarly].vigil
    check(laterMine and laterMine.status == "Declined" and earlyMine == nil, "decline must apply to selected later event")

    -- Unrefreshed earlier event arrival before Coming
    local rns, rpe = rumor.ns, rumor.ns.panelEnv
    rpe.db.events, rpe.db.signups = {}, {}
    rpe.db.ui.showCancelled = false
    _G.__AUDIT_LIST_CLOCK = _G.__AUDIT_LIST_CLOCK + 2
    local ev1 = rns.buildEvent({organizer = "Rumor", kind = "Raid", title = "Later Raid", startsAt = "2026-12-20 20:00", place = "Naxx", size = 20, notes = ""})
    local id1 = rns.decode(ev1).id
    deliver(rumor, "Rumor", ev1)
    openView(rumor, "calendar")
    rpe.G.event = 1
    rpe.refresh()
    local ev0 = rns.buildEvent({organizer = "Hollow", kind = "Battleground", title = "Earlier Raid", startsAt = "2026-12-12 20:00", place = "Hillsbrad", size = 20, notes = ""})
    local id0 = rns.decode(ev0).id
    deliver(rumor, "Hollow", ev0)
    clickBtn(rpe.views.calendar.coming)
    local s1 = rpe.db.signups[id1] and rpe.db.signups[id1].rumor
    local s0 = rpe.db.signups[id0] and rpe.db.signups[id0].rumor
    check(s1 and s1.status == "Coming" and s0 == nil, "coming must target displayed event even before redraw")

    -- Double-click Cancel event
    rpe.db.events = {}
    rpe.db.ui.showCancelled = false
    _G.__AUDIT_LIST_CLOCK = _G.__AUDIT_LIST_CLOCK + 2
    local c1 = rns.buildEvent({organizer = "Rumor", kind = "Other", place = "Elwynn Forest", title = "Ev1", startsAt = "2026-12-14 20:00", size = 5, now = "2026-12-11 20:00"})
    _G.__AUDIT_LIST_CLOCK = _G.__AUDIT_LIST_CLOCK + 2
    local c2 = rns.buildEvent({organizer = "Rumor", kind = "Other", place = "Durotar", title = "Ev2", startsAt = "2026-12-16 20:00", size = 5, now = "2026-12-11 20:00"})
    deliver(rumor, "Rumor", c1)
    deliver(rumor, "Rumor", c2)
    openView(rumor, "calendar")
    rpe.G.event = 1
    rpe.refresh()
    clickBtn(rpe.views.calendar.cancel)
    clickBtn(rpe.views.calendar.cancel)
    check(rpe.db.events[rns.decode(c1).id].cancelled == true and not rpe.db.events[rns.decode(c2).id].cancelled,
        "double-click cancel must cancel only the first event")
end)

-- 2. Bone Games: identical lines select independently, expiring prophecy never shifts stake, double-click Seal Yes settles only one.
case("bonegames_id_selection_and_guards", function()
    local ns, pe = rumor.ns, rumor.ns.panelEnv
    pe.db.games = nil
    pe.db.souls = {held = 40, total = 40, earned = 40}
    local t0 = _G.__AUDIT_LIST_CLOCK + 2
    _G.__AUDIT_LIST_CLOCK = t0
    local o1 = ns.buildGame("Hollow", "prophecy", {id = "o1", type = "ask", subject = "Prophecy 1?", closes = t0 + 20}, t0)
    local o2 = ns.buildGame("Hollow", "prophecy", {id = "o2", type = "ask", subject = "Prophecy 2?", closes = t0 + 200}, t0 + 1)
    local o3 = ns.buildGame("Hollow", "prophecy", {id = "o3", type = "ask", subject = "Prophecy 3?", closes = t0 + 300}, t0 + 2)
    deliver(rumor, "Hollow", o1)
    deliver(rumor, "Hollow", o2)
    deliver(rumor, "Hollow", o3)
    _G.__AUDIT_LIST_CLOCK = t0 + 15
    openView(rumor, "bonegames")
    pe.G.bnState.sel = 2
    pe.refresh()
    local seal1 = ns.buildGame("Hollow", "seal", {id = "o1", side = "yes"}, _G.__AUDIT_LIST_CLOCK)
    deliver(rumor, "Hollow", seal1)
    clickBtn(pe.G.bnYes)
    local oracle = ns.games(pe.db).oracle
    check(oracle["o3"].stakes["Rumor"] == nil, "stake must never land on shifted prophecy o3")
    check(oracle["o2"].stakes["Rumor"] and oracle["o2"].stakes["Rumor"].souls == 10, "stake must land on selected prophecy o2")

    -- Double-click Seal Yes
    pe.db.games = nil
    pe.G.clearPicks()
    _G.__AUDIT_LIST_CLOCK = t0
    local a1 = ns.buildGame("Hollow", "prophecy", {id = "a1", type = "ask", subject = "Ask One?", closes = t0 + 200}, t0)
    local a2 = ns.buildGame("Hollow", "prophecy", {id = "a2", type = "ask", subject = "Ask Two?", closes = t0 + 300}, t0 + 1)
    deliver(rumor, "Hollow", a1)
    deliver(rumor, "Hollow", a2)
    _G.__AUDIT_LIST_CLOCK = ns.oracleStakeBy(ns.games(pe.db).oracle["a2"]) + 10
    openView(rumor, "bonegames")
    pe.G.bnState.sel = 1
    pe.refresh()
    clickBtn(pe.G.bnSealYes)
    clickBtn(pe.G.bnSealYes)
    local o = ns.games(pe.db).oracle
    check(o["a1"].result == "yes" and o["a2"].result == nil, "double-click seal must settle only the first prophecy")

    -- Identical formatted lines select separate prophecies
    pe.db.games = nil
    _G.__AUDIT_LIST_CLOCK = t0
    local dup1 = ns.buildGame("Rumor", "prophecy", {id = "dup1", type = "ask", subject = "Will the raven sing?", closes = t0 + 200}, t0)
    local dup2 = ns.buildGame("Rumor", "prophecy", {id = "dup2", type = "ask", subject = "Will the raven sing?", closes = t0 + 200}, t0 + 1)
    deliver(rumor, "Rumor", dup1)
    deliver(rumor, "Rumor", dup2)
    openView(rumor, "bonegames")
    pe.G.bnState.sel = 2
    pe.refresh()
    local rows
    for _, r in ipairs(pe.G.bnDetails and {} or {}) do rows = r end
    local clickedFirst = false
    for _, f in ipairs(rumor.env.frames) do
        if f.kind == "Button" and f.textObj and f.textObj.text and f.textObj.text:find("Will the raven sing?", 1, true) and f.scripts and f.scripts.OnClick then
            f.scripts.OnClick(f)
            clickedFirst = true
            break
        end
    end
    if clickedFirst then
        local sel = pe.G.bnSelected()
        check(sel and sel.id == "dup1", "clicking first identical prophecy line must select dup1, got " .. tostring(sel and sel.id))
    end
end)

-- 3. Polls: identical titles open separate polls, new poll never shifts Close poll, double-click Close poll closes only one.
case("polls_id_and_close_guards", function()
    local ns, pe = rumor.ns, rumor.ns.panelEnv
    pe.db.polls = {}
    _G.__AUDIT_LIST_CLOCK = _G.__AUDIT_LIST_CLOCK + 2
    local pOld = ns.buildPoll({question = "When next?", options = "Friday, Saturday", by = "Rumor"})
    _G.__AUDIT_LIST_CLOCK = _G.__AUDIT_LIST_CLOCK + 1
    local pNew = ns.buildPoll({question = "When next?", options = "Monday, Tuesday", by = "Rumor"})
    _G.__AUDIT_LIST_CLOCK = _G.__AUDIT_LIST_CLOCK + 1
    local pTop = ns.buildPoll({question = "Which boss?", options = "One, Two", by = "Rumor"})
    deliver(rumor, "Rumor", pOld)
    deliver(rumor, "Rumor", pNew)
    deliver(rumor, "Rumor", pTop)
    local idOld, idNew, idTop = ns.decode(pOld).id, ns.decode(pNew).id, ns.decode(pTop).id
    openView(rumor, "polls")
    pe.G.pollIndex = 1
    pe.refresh()
    local page, link = pe.G.pollsModern(ns.polls(pe.db), ns.polls(pe.db)[1], true, pe._G.UDLBlackLedgerPollScroll)
    local list = ns.polls(pe.db)
    local segs = pe.richParse(page, false, link)
    local openedIds = {}
    for _, s in ipairs(segs) do
        if s.text:find("When next?", 1, true) then
            local fn = link(s.text, s)
            check(type(fn) == "function", "poll row link must resolve")
            fn()
            openedIds[#openedIds + 1] = ns.polls(pe.db)[pe.G.pollIndex].id
        end
    end
    check(#openedIds == 2 and openedIds[1] ~= openedIds[2], "two polls with same title and date must open distinct polls")

    -- New poll arriving before redraw must not shift Close poll onto it
    pe.db.polls = {}
    _G.__AUDIT_LIST_CLOCK = _G.__AUDIT_LIST_CLOCK + 2
    local p1 = ns.buildPoll({question = "Poll One?", options = "Yes, No", by = "Rumor"})
    _G.__AUDIT_LIST_CLOCK = _G.__AUDIT_LIST_CLOCK + 1
    local p2 = ns.buildPoll({question = "Poll Two?", options = "A, B", by = "Rumor"})
    deliver(rumor, "Rumor", p1)
    deliver(rumor, "Rumor", p2)
    local id1, id2 = ns.decode(p1).id, ns.decode(p2).id
    openView(rumor, "polls")
    pe.G.pollIndex = 1
    pe.refresh()
    local shownId = ns.polls(pe.db)[pe.G.pollIndex].id
    local otherId = shownId == id1 and id2 or id1
    _G.__AUDIT_LIST_CLOCK = _G.__AUDIT_LIST_CLOCK + 1
    local p3 = ns.buildPoll({question = "Poll Three?", options = "X, Y", by = "Rumor"})
    deliver(rumor, "Rumor", p3)
    local id3 = ns.decode(p3).id
    clickBtn(pe.views.polls.close)
    check(pe.db.polls[shownId].closed == true and not pe.db.polls[id3].closed, "close must close displayed poll, not newly arrived poll")

    -- Double-click Close poll must not close second poll
    clickBtn(pe.views.polls.close)
    check(not pe.db.polls[otherId].closed, "double-click close must not close second poll")
end)

-- 4. Ask: draft never moves on eviction, switching questions isolates drafts, last question falling off hides Answer it.
case("ask_draft_isolation_and_expiry", function()
    local ns, pe = vigil.ns, vigil.ns.panelEnv
    pe.db.questions = {}
    _G.__AUDIT_LIST_CLOCK = _G.__AUDIT_LIST_CLOCK + 2
    for i = 1, 50 do
        _G.__AUDIT_LIST_CLOCK = _G.__AUDIT_LIST_CLOCK + 1
        deliver(vigil, "Rumor", ns.buildQuestion("Rumor", "q-" .. i, "Question " .. i, _G.__AUDIT_LIST_CLOCK))
    end
    openView(vigil, "ask")
    pe.G.askSelected = "q-1"
    pe.refresh()
    typeText(pe.G.askBox, "Reply for q-1")
    -- Switch to q-50 and verify draft does not carry over
    for _, b in ipairs(pe.G.askRows) do
        if b:IsShown() and b.id == "q-50" then clickBtn(b); break end
    end
    check(pe.G.askSelected == "q-50" and pe.G.askBox:GetText() == "", "switching questions must not carry draft reply")
    for _, b in ipairs(pe.G.askRows) do
        if b:IsShown() and b.id == "q-1" then clickBtn(b); break end
    end
    check(pe.G.askSelected == "q-1" and pe.G.askBox:GetText() == "Reply for q-1", "switching back must restore saved draft")

    -- Question 51 bumps q-1 out
    _G.__AUDIT_LIST_CLOCK = _G.__AUDIT_LIST_CLOCK + 1
    deliver(vigil, "Rumor", ns.buildQuestion("Rumor", "q-51", "Question 51", _G.__AUDIT_LIST_CLOCK))
    pe.refresh()
    check(pe.G.askSelected == nil and not pe.G.answerIt:IsShown(), "evicted question must clear selection and hide Answer it")
    clickBtn(pe.G.answerIt)
    check(#pe.db.questions["q-51"].answers == 0, "Answer it must never attach evicted draft to q-51")

    -- Last question falling off 7-day list
    pe.db.questions = {}
    local oldAt = _G.__AUDIT_LIST_CLOCK - 8 * 86400
    pe.db.questions["q-old"] = {id = "q-old", from = "Rumor", text = "Old question", at = ns.timestamp(oldAt), seen = oldAt, answers = {}}
    pe.G.askSelected = "q-old"
    pe.refresh()
    check(pe.G.askSelected == nil and not pe.G.answerIt:IsShown(), "expired question off weekly list must clear selection and hide Answer it")
end)

-- 5. Mentor, Chronicles, Examine, Witness, Campaign, Activities, OrderExams, News, Reviews, Saga, Alts, and ls* row closures.
case("order_path_guild_lists_and_drafts", function()
    -- Mentor draft isolation and stale list
    local mns, mpe = morth.ns, morth.ns.panelEnv
    mpe.db.received = {}
    _G.__AUDIT_LIST_CLOCK = _G.__AUDIT_LIST_CLOCK + 2
    local pV = makePlan(mns, "Vigil", "Squire", "Morth")
    local dV = mns.decode(pV)
    deliver(morth, "Vigil", pV)
    local pC = makePlan(mns, "Cinder", "Squire", "Morth")
    local dC = mns.decode(pC)
    deliver(morth, "Cinder", pC)
    mpe.db.received[dC.draftId].receivedAt = 1
    mpe.db.received[dV.draftId].receivedAt = 100
    openView(morth, "mentor")
    morth.ns.panel.lsOpenPage("mentor", function() mpe.mentorIndex = 2 end)
    check(mpe.mentorHeading:GetText():find("Vigil", 1, true) ~= nil, "mentor should open Vigil")
    typeText(mpe.mentorNote, "Note meant for Vigil")
    -- Switch to Cinder via Previous (entries sort alphabetically: Cinder=1, Vigil=2)
    local prevMentor = mpe.G.findChildButton(mpe.views.mentor, "Previous")
    clickBtn(prevMentor)
    check(mpe.mentorNote:GetText() == "", "switching Squires must not carry mentorNote onto another Squire")
    local nextMentor = mpe.G.findChildButton(mpe.views.mentor, "Next")
    clickBtn(nextMentor)
    check(mpe.mentorNote:GetText() == "Note meant for Vigil", "returning to Vigil must restore mentorNote draft")

    -- Shift Vigil by inserting Aaron before Vigil while unrefreshed
    local pA = makePlan(mns, "Aaron", "Squire", "Morth")
    local dA = mns.decode(pA)
    deliver(morth, "Aaron", pA)
    mpe.db.received[dA.draftId].receivedAt = 50
    clickBtn(mpe.views.mentor.send)
    clickBtn(mpe.views.mentor.consent)
    check(mpe.db.received[dV.draftId].myNote ~= nil and mpe.db.received[dV.draftId].consentSent == true, "Vigil must receive note and consent")
    check(mpe.db.received[dA.draftId].myNote == nil and mpe.db.received[dA.draftId].consentSent == nil, "Aaron must not receive Vigil's note")

    -- Chronicles: comment & share stale list + draft isolation
    local rns, rpe = rumor.ns, rumor.ns.panelEnv
    rpe.db.chronicles, rpe.db.seals = {}, {}
    rns.panel.lsBackToList()
    local w = rns.chronicleWeek()
    deliver(rumor, "Vigil", rns.buildChronicle({character = "Vigil", rank = "Squire", week = w, text = "Vigil report"}))
    openView(rumor, "chronicles")
    rns.panel.lsOpenPage("chronicles", function() rpe.chronicleIndex = 1 end)
    rpe.commentEditor:SetText("Comment for Vigil")
    deliver(rumor, "Cinder", rns.buildChronicle({character = "Cinder", rank = "Squire", week = w, text = "Cinder report"}))
    rpe.refresh()
    clickBtn(rpe.views.chronicles.comment)
    local vigilComments = rpe.db.chronicles[rns.chronicleKey("Vigil", w)].comments or {}
    local cinderComments = rpe.db.chronicles[rns.chronicleKey("Cinder", w)].comments or {}
    check(next(vigilComments) ~= nil and next(cinderComments) == nil, "comment must stay on Vigil after Cinder arrives")
    clickBtn(rpe.views.chronicles.share)
    local sharedSubj
    for _, e in pairs(rpe.db.seals) do
        local rec = rns.decode(e.json)
        if rec.schema == "udl.chronicle-share" then sharedSubj = e.subject end
    end
    check(sharedSubj == "Vigil", "share feedback must stay on Vigil, got " .. tostring(sharedSubj))

    -- Examine double-click
    mns.panel.lsBackToList()
    mpe.db.examinations = {}
    local pet1 = makePetition(mns, pV, dV.mandatoryQuestIds[1], "Vigil proof")
    local pet2 = makePetition(mns, pC, dC.mandatoryQuestIds[1], "Cinder proof")
    mpe.db.examinations["e1"] = {json = pet1, character = "Vigil", rank = "Squire", questId = dV.mandatoryQuestIds[1]}
    mpe.db.examinations["e2"] = {json = pet2, character = "Cinder", rank = "Squire", questId = dC.mandatoryQuestIds[1]}
    openView(morth, "examine")
    mns.panel.lsOpenPage("examine", function() mpe.examIndex = 1 end)
    mpe.UDLBlackLedgerExamReference:SetText("BL-EX-1")
    mpe.UDLBlackLedgerExamNotes:SetText("Vigil ok")
    clickBtn(mpe.views.examine.recommendation)
    local sendExamBtn = mpe.G.findChildButton(mpe.views.examine, "Send examination")
    clickBtn(sendExamBtn)
    mpe.UDLBlackLedgerExamReference:SetText("BL-EX-2")
    mpe.UDLBlackLedgerExamNotes:SetText("Second note")
    clickBtn(sendExamBtn)
    check(mpe.db.examinations["e1"].sent == true and not mpe.db.examinations["e2"].sent, "double-click Send examination must send only e1")

    -- Witness & Campaign stale shifts
    mns.panel.lsBackToList()
    mpe.db.campaignDeeds = {}
    local op = mns.advanceOperation(mns.buildOperation({campaign = mns.CAMPAIGNS[1], start = "2026-12-12", ["end"] = "2026-12-20", leader = "Morth", objectives = "Obj1", reviewer = "Rumor", reference = "BL-REF"}), {reviewer = "Rumor", reference = "BL-REF"})
    local qid = mns.campaignQuests(mns.CAMPAIGNS[1], "Squire")[1]
    local a1 = mns.buildAssignment(op, {character = "Vigil", rank = "Squire", questId = qid, reviewer = "Rumor", reference = "BL-REF"})
    mpe.db.campaignDeeds["k2-vigil"] = {character = "Vigil", rank = "Squire", questId = qid, campaign = mns.CAMPAIGNS[1], leader = "Morth", assignment = a1, petition = mns.buildCampaignPetition(a1, {evidence = "Vigil ev"})}
    openView(morth, "witness")
    mns.panel.lsOpenPage("witness", function() mpe.witnessIndex = 1 end)
    mpe.UDLBlackLedgerWitnessNotes:SetText("Saw Vigil")
    mpe.UDLBlackLedgerWitnessReference:SetText("BL-WIT")
    local a2 = mns.buildAssignment(op, {character = "Cinder", rank = "Squire", questId = qid, reviewer = "Rumor", reference = "BL-REF"})
    mpe.db.campaignDeeds["k1-cinder"] = {character = "Cinder", rank = "Squire", questId = qid, campaign = mns.CAMPAIGNS[1], leader = "Morth", assignment = a2, petition = mns.buildCampaignPetition(a2, {evidence = "Cinder ev"})}
    mpe.refresh()
    clickBtn(mpe.G.findChildButton(mpe.views.witness, "Send testimony"))
    check(mpe.db.campaignDeeds["k2-vigil"].testimony ~= nil and mpe.db.campaignDeeds["k1-cinder"].testimony == nil, "witness must testify on Vigil")

    local vns, vpe = vigil.ns, vigil.ns.panelEnv
    vpe.db.campaignDeeds = {}
    local q1 = vns.campaignQuests(vns.CAMPAIGNS[1], "Squire")[1]
    local q2 = vns.campaignQuests(vns.CAMPAIGNS[1], "Squire")[2]
    vpe.db.campaignDeeds["k2-q1"] = {character = "Vigil", rank = "Squire", questId = q1, campaign = vns.CAMPAIGNS[1], leader = "Morth", assignment = vns.buildAssignment(op, {character = "Vigil", rank = "Squire", questId = q1, reviewer = "Rumor", reference = "BL-REF"})}
    openView(vigil, "campaign")
    vpe.myCampaignIndex = 1
    vpe.refresh()
    vpe.UDLBlackLedgerCampaignEvidence:SetText("Ev q1")
    vpe.db.campaignDeeds["k1-q2"] = {character = "Vigil", rank = "Squire", questId = q2, campaign = vns.CAMPAIGNS[1], leader = "Morth", assignment = vns.buildAssignment(op, {character = "Vigil", rank = "Squire", questId = q2, reviewer = "Rumor", reference = "BL-REF"})}
    vpe.refresh()
    clickBtn(vpe.G.findChildButton(vpe.views.campaign, "Send campaign evidence"))
    check(vpe.db.campaignDeeds["k2-q1"].petition ~= nil and vpe.db.campaignDeeds["k1-q2"].petition == nil, "campaign evidence must go to k2-q1")

    -- Order exams stale list
    rns.panel.lsBackToList()
    rpe.db.petitions, rpe.db.seals = {}, {}
    local exV = rns.buildExamination(pet1, {knight = "Morth", recommendation = rns.RECOMMENDATIONS[1], reference = "BL-EX-V", observations = "ok", checks = {original = true, objectives = true, duplicate = true}})
    local kV = rns.petitionKey(rns.decode(pet1))
    rpe.db.petitions[kV] = {json = pet1, character = "Vigil", rank = "Squire", questId = dV.mandatoryQuestIds[1], examinations = {Morth = exV}, receivedAt = 200}
    openView(rumor, "orderexams")
    rns.panel.lsOpenPage("orderexams", function() rpe.G.orderState.orderexams.index = 1 end)
    local petA = makePetition(rns, pA, dA.mandatoryQuestIds[1], "Aaron proof")
    local exA = rns.buildExamination(petA, {knight = "Morth", recommendation = rns.RECOMMENDATIONS[1], reference = "BL-EX-A", observations = "ok", checks = {original = true, objectives = true, duplicate = true}})
    local kA = rns.petitionKey(rns.decode(petA))
    rpe.db.petitions[kA] = {json = petA, character = "Aaron", rank = "Squire", questId = dA.mandatoryQuestIds[1], examinations = {Morth = exA}, receivedAt = 100}
    rpe.refresh()
    clickBtn(rpe.G.findChildButton(rpe.views.orderexams, "Propose exam review"))
    local revTarget
    for _, e in pairs(rpe.db.seals) do
        local r = rns.decode(e.json)
        if r.schema == "udl.order-review" then revTarget = r.member end
    end
    check(revTarget == "Vigil", "orderexams propose must stay on Vigil, got " .. tostring(revTarget))

    -- Activities & MyActivities stale lists
    mns.panel.lsBackToList()
    mpe.db.activities = {}
    _G.__AUDIT_LIST_CLOCK = _G.__AUDIT_LIST_CLOCK + 2
    local act1 = mns.buildRecruitActivity({recruit = "Bone", knight = "Morth", title = "Act1", objectives = "Obj1", today = "2026-12-11"})
    local rep1 = mns.buildRecruitReport(act1, "Bone", "Done 1")
    mns.receiveRecruit(mpe.db, act1, mns.decode(act1), "Morth", "Morth", mpe.roster)
    mns.receiveRecruit(mpe.db, rep1, mns.decode(rep1), "Bone", "Morth", mpe.roster)
    local idAct1 = mns.decode(act1).id
    openView(morth, "activities")
    mns.panel.lsOpenPage("activities", function() mpe.G.activity = 1 end)
    _G.__AUDIT_LIST_CLOCK = _G.__AUDIT_LIST_CLOCK + 5
    local act2 = mns.buildRecruitActivity({recruit = "Alder", knight = "Morth", title = "Act2", objectives = "Obj2", today = "2026-12-11"})
    local rep2 = mns.buildRecruitReport(act2, "Alder", "Done 2")
    mns.receiveRecruit(mpe.db, act2, mns.decode(act2), "Morth", "Morth", mpe.roster)
    mns.receiveRecruit(mpe.db, rep2, mns.decode(rep2), "Alder", "Morth", mpe.roster)
    local idAct2 = mns.decode(act2).id
    mpe.refresh()
    clickBtn(mpe.views.activities.ack)
    check(mpe.db.activities[idAct1].ack ~= nil and mpe.db.activities[idAct2].ack == nil, "acknowledge must stay on act1")

    local bns, bpe = bone.ns, bone.ns.panelEnv
    bpe.db.activities = {}
    _G.__AUDIT_LIST_CLOCK = _G.__AUDIT_LIST_CLOCK + 2
    local ba1 = bns.buildRecruitActivity({recruit = "Bone", knight = "Morth", title = "BoneAct1", objectives = "Obj1", today = "2026-12-11"})
    bns.receiveRecruit(bpe.db, ba1, bns.decode(ba1), "Morth", "Bone", bpe.roster)
    local bid1 = bns.decode(ba1).id
    openView(bone, "myactivities")
    bpe.G.myActivity = 1
    bpe.refresh()
    bpe.UDLBlackLedgerActivityReport:SetText("Report 1")
    _G.__AUDIT_LIST_CLOCK = _G.__AUDIT_LIST_CLOCK + 5
    local ba2 = bns.buildRecruitActivity({recruit = "Bone", knight = "Morth", title = "BoneAct2", objectives = "Obj2", today = "2026-12-11"})
    bns.receiveRecruit(bpe.db, ba2, bns.decode(ba2), "Morth", "Bone", bpe.roster)
    local bid2 = bns.decode(ba2).id
    bpe.refresh()
    clickBtn(bpe.G.findChildButton(bpe.views.myactivities, "Send report"))
    check(bpe.db.activities[bid1].report ~= nil and bpe.db.activities[bid2].report == nil, "send report must stay on bid1")

    -- News stale welcome & announce
    vpe.db.news = {{kind = "joined", subject = "Bone", text = "Bone joined the guild", at = _G.__AUDIT_LIST_CLOCK}}
    vigil.env.chat = {}
    openView(vigil, "news")
    vpe.G.newsIndex = 1
    vpe.refresh()
    table.insert(vpe.db.news, 1, {kind = "joined", subject = "Alder", text = "Alder joined the guild", at = _G.__AUDIT_LIST_CLOCK + 1})
    clickBtn(vpe.views.news.welcome)
    local said = vigil.env.chat[#vigil.env.chat] and vigil.env.chat[#vigil.env.chat].text or ""
    check(said:find("Bone", 1, true) ~= nil and not said:find("Alder", 1, true), "welcome must greet Bone, not Alder: " .. said)

    rpe.db.news = {}
    rumor.env.chat = {}
    _G.__AUDIT_LIST_CLOCK = _G.__AUDIT_LIST_CLOCK + 2
    rns.addNews(rpe.db, {key = "n1", kind = "notice", text = "Old Notice", at = rns.timestamp(_G.__AUDIT_LIST_CLOCK), subject = "Rumor"})
    openView(rumor, "news")
    rpe.G.newsIndex = 1
    rpe.refresh()
    _G.__AUDIT_LIST_CLOCK = _G.__AUDIT_LIST_CLOCK + 2
    deliver(rumor, "Hollow", rns.buildNews({key = "n2", kind = "notice", text = "New Notice", subject = "Hollow"}, "Hollow", _G.__AUDIT_LIST_CLOCK))
    rpe.refresh()
    clickBtn(rpe.views.news.announce)
    local ann = rumor.env.chat[#rumor.env.chat] and rumor.env.chat[#rumor.env.chat].text or ""
    check(ann:find("Old Notice", 1, true) ~= nil, "announce must announce Old Notice, got " .. ann)

    -- Reviews stale answer
    mpe.db.reviews = nil
    _G.__AUDIT_LIST_CLOCK = _G.__AUDIT_LIST_CLOCK + 2
    local ask1 = mns.buildReviewAsk("Vigil", "Morth", {enemy = "Foe1", class = "Warrior", zone = "Hillsbrad", at = _G.__AUDIT_LIST_CLOCK}, "Why 1?", _G.__AUDIT_LIST_CLOCK + 10)
    deliver(morth, "Vigil", ask1)
    local aid1 = mns.decode(ask1).id
    mpe.G.rv.answering = true
    mpe.G.rv.ask = 1
    openView(morth, "reviews")
    mpe.G.rvAnswer:SetText("Answer for Vigil")
    local ask2 = mns.buildReviewAsk("Hollow", "Morth", {enemy = "Foe2", class = "Rogue", zone = "Arathi", at = _G.__AUDIT_LIST_CLOCK}, "Why 2?", _G.__AUDIT_LIST_CLOCK + 1)
    deliver(morth, "Hollow", ask2)
    local aid2 = mns.decode(ask2).id
    mpe.refresh()
    clickBtn(mpe.G.findChildButton(mpe.views.reviews, "Answer"))
    local inbox = mns.reviews(mpe.db).inbox
    check(inbox[aid1].answered == true and inbox[aid2].answered == nil, "review answer must go to Vigil")

    -- Saga stale pin
    vpe.db.scribe = nil
    local ts = _G.__AUDIT_LIST_CLOCK + 2
    _G.__AUDIT_LIST_CLOCK = ts
    vns.sagaAdd(vpe.db, "sg-1", ts, "First line", {"Vigil"})
    openView(vigil, "saga")
    vpe.G.sg.sel = 1
    vpe.refresh()
    vns.sagaAdd(vpe.db, "sg-2", ts - 10, "Earlier line", {"Morth"})
    clickBtn(vpe.G.sgPin)
    local pins = vns.saga(vpe.db).pins
    check(pins[1] and pins[1].id == "sg-1", "saga pin must pin sg-1, got " .. tostring(pins[1] and pins[1].id))

    -- Settings Alts double-click Confirm & Refuse
    rpe.db.myAlts, rpe.db.refusedAlts = {}, {}
    deliver(rumor, "Bone", rns.buildHello("Bone", "0.289.0", "Rumor", {}))
    deliver(rumor, "Alder", rns.buildHello("Alder", "0.289.0", "Rumor", {}))
    openView(rumor, "settings")
    rpe.G.settingsGoto("Characters")
    rpe.refresh()
    clickBtn(rpe.G.confirmAltButton)
    clickBtn(rpe.G.confirmAltButton)
    check(rpe.db.myAlts["alder"] == "Alder" and rpe.db.myAlts["bone"] == nil, "double-click Confirm alt must confirm only the first claim")

    local hns, hpe = hollow.ns, hollow.ns.panelEnv
    hpe.db.myAlts, hpe.db.refusedAlts = {}, {}
    deliver(hollow, "Bone", hns.buildHello("Bone", "0.289.0", "Hollow", {}))
    deliver(hollow, "Alder", hns.buildHello("Alder", "0.289.0", "Hollow", {}))
    openView(hollow, "settings")
    hpe.G.settingsGoto("Characters")
    hpe.refresh()
    clickBtn(hpe.G.refuseAltButton)
    clickBtn(hpe.G.refuseAltButton)
    check(hpe.db.refusedAlts["alder"] == true and hpe.db.refusedAlts["bone"] == nil, "double-click Refuse alt must refuse only the first claim")

    -- List-screen (ls*) row closures & pooled row buttons
    mns.panel.lsBackToList()
    mpe.db.received = {}
    local pvMen = makePlan(mns, "Vigil", "Squire", "Morth")
    local paMen = makePlan(mns, "Aaron", "Squire", "Morth")
    deliver(morth, "Vigil", pvMen)
    deliver(morth, "Aaron", paMen)
    local specMen = mpe.G.lsMentor("mentor")
    -- Aaron sorts first ("Aaron" < "Vigil"), Vigil is row 2; delete Aaron so Vigil shifts to row 1 while specMen.rows[2] was Vigil
    mpe.db.received[mns.decode(paMen).draftId] = nil
    specMen.rows[2].acts[1][2]()
    check(mpe.mentorHeading:GetText():find("Vigil", 1, true) ~= nil, "lsMentor row closure must resolve Vigil by key after list shift")

    -- Pooled lsRow action button double-click (Withdraw proposal on lsSeals)
    rns.panel.lsBackToList()
    rpe.db.seals = {}
    local s1Json = rns.buildAdmission({character = "Alder", reviewer = "Rumor", reference = "rA"})
    local s2Json = rns.buildAdmission({character = "Pine", reviewer = "Rumor", reference = "rP"})
    local sk1 = rns.fingerprint(rns.minify(s1Json))
    local sk2 = rns.fingerprint(rns.minify(s2Json))
    rns.seal(rpe.db, s1Json, {}, "Rumor", rpe.roster)
    rns.seal(rpe.db, s2Json, {}, "Rumor", rpe.roster)
    openView(rumor, "seals")
    local pane = rpe.views.seals.lsPane
    local row1Btn = pane.rows[1].acts[1]
    clickBtn(row1Btn)
    clickBtn(row1Btn)
    local withdrawnCount = (rpe.db.seals[sk1].withdrawn and 1 or 0) + (rpe.db.seals[sk2].withdrawn and 1 or 0)
    check(withdrawnCount == 1, "double-clicking pooled lsRow button must withdraw only 1 seal, got " .. tostring(withdrawnCount))
end)

local passed = 0
for _, c in ipairs(cases) do
    local ok, err = pcall(c.fn)
    if ok then
        passed = passed + 1
        io.write("[PASS] " .. c.name .. "\n")
    else
        io.write("[FAIL] " .. c.name .. ": " .. tostring(err) .. "\n")
        os.exit(1)
    end
end
io.write(("audit-0290-list-guild passed (%d cases).\n"):format(passed))
